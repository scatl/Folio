import 'package:dio/dio.dart';
import 'package:folio/api/api_path.dart';
import 'package:folio/api/entity/models.dart';
import 'package:folio/http/api_client.dart';
import 'package:folio/util/app_log.dart';
import 'package:shared_preferences/shared_preferences.dart';

const playbackQualityKey = 'folio.player.quality';
const playbackSubtitleKey = 'folio.player.subtitleLang';

/// 空字符串表示沿用文件名匹配；`off` 表示开播时关闭字幕。
const subtitlePrefMatch = '';
const subtitlePrefOff = 'off';

const playbackQualities = [
  'original',
  'auto',
  '2160p-20',
  '1080p-8',
  '720p-4',
  '480p-1.5',
];

Future<String> readPlaybackQuality() async {
  final prefs = await SharedPreferences.getInstance();
  final raw = prefs.getString(playbackQualityKey);
  if (raw != null && playbackQualities.contains(raw)) return raw;
  return 'default';
}

Future<void> writePlaybackQuality(String quality) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(playbackQualityKey, quality);
}

Future<String> readSubtitlePreference() async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getString(playbackSubtitleKey) ?? subtitlePrefMatch;
}

Future<void> writeSubtitlePreference(String value) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(playbackSubtitleKey, value);
}

class ResolvedPlayback {
  const ResolvedPlayback({
    required this.url,
    required this.headers,
    required this.hls,
    required this.originMs,
    required this.sessionId,
    required this.durationMs,
    this.sourceHeight,
  });

  final String url;
  final Map<String, String> headers;
  final bool hls;
  final int originMs;
  final String? sessionId;
  final int? durationMs;
  final int? sourceHeight;
}

/// 选址 + Cookie，再向服务器要直出或 HLS。
Future<ResolvedPlayback> resolvePlaybackMedia(
  ApiClient api,
  int fileId, {
  int startMs = 0,
  String? quality,
}) async {
  final base = await resolvePlaybackBase(api);
  final cookie = await _sessionCookie(api);
  final headers = {
    if (cookie.isNotEmpty) 'Cookie': cookie,
  };
  final chosenQuality = quality ?? await readPlaybackQuality();
  final opened = await api.post(
    ApiPath.playback.sessions(fileId),
    data: {
      'quality': chosenQuality == 'default' ? null : chosenQuality,
      'network': _network(base),
      'startMs': startMs,
      'audioIndex': 0,
      'maxAudioChannels': 8,
      'hdr': true,
      'directContainers': ['mp4', 'm4v', 'mkv', 'webm', 'mov', 'avi', 'ts', 'm2ts'],
      'videoCodecs': ['h264', 'hevc', 'av1', 'vp9', 'mpeg4'],
      'audioCodecs': ['aac', 'mp3', 'opus', 'ac3', 'eac3', 'dts', 'truehd', 'flac', 'vorbis'],
    },
    parser: (data) => data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{},
  );
  final relative = opened['url']?.toString() ?? '';
  final delivery = opened['delivery']?.toString() ?? 'direct';
  final hls = delivery == 'hls';
  final origin = (opened['startMs'] as num?)?.toInt() ?? 0;
  return ResolvedPlayback(
    url: relative.startsWith('http')
        ? relative
        : ApiClient.resolveUrl(ServerConnection.parse(base), relative),
    headers: headers,
    hls: hls,
    originMs: hls ? origin : 0,
    sessionId: opened['sessionId']?.toString(),
    durationMs: (opened['durationMs'] as num?)?.toInt(),
    sourceHeight: (opened['sourceHeight'] as num?)?.toInt(),
  );
}

Future<ResolvedPlayback> seekPlaybackMedia(
  ApiClient api,
  String sessionId,
  int positionMs,
  Map<String, String> headers,
) async {
  final base = await resolvePlaybackBase(api);
  final opened = await api.post(
    ApiPath.playback.sessionSeek(sessionId),
    data: {'positionMs': positionMs},
    parser: (data) => data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{},
  );
  final relative = opened['url']?.toString() ?? '';
  final origin = (opened['startMs'] as num?)?.toInt() ?? positionMs;
  return ResolvedPlayback(
    url: relative.startsWith('http')
        ? relative
        : ApiClient.resolveUrl(ServerConnection.parse(base), relative),
    headers: headers,
    hls: true,
    originMs: origin,
    sessionId: sessionId,
    durationMs: (opened['durationMs'] as num?)?.toInt(),
    sourceHeight: (opened['sourceHeight'] as num?)?.toInt(),
  );
}

List<String> offeredPlaybackQualities(int? height) {
  const tiers = <(String, int)>[
    ('2160p-20', 2160),
    ('1080p-8', 1080),
    ('720p-4', 720),
    ('480p-1.5', 480),
  ];
  return [
    'original',
    'auto',
    for (final tier in tiers)
      if (height == null || height <= 0 || tier.$2 <= height) tier.$1,
  ];
}

String _network(String base) {
  final host = Uri.tryParse(base)?.host ?? '';
  if (host == 'localhost' || host == '127.0.0.1' || host == '::1' || host.endsWith('.local')) {
    return 'local';
  }
  if (host.startsWith('10.') || host.startsWith('192.168.') || RegExp(r'^172\.(1[6-9]|2\d|3[0-1])\.').hasMatch(host)) {
    return 'local';
  }
  return 'remote';
}

Future<String> resolvePlaybackBase(ApiClient api) async {
  final current = api.baseUrl;
  if (current == null || current.isEmpty) {
    throw const ApiFailure(message: 'common.noServerUrl');
  }
  ServerConnections connections;
  try {
    connections = await api.get(ApiPath.server.connections, parser: jsonParser(ServerConnections.fromJson));
  } catch (error) {
    final detail = error is ApiFailure ? appLogApiFailure(error) : '$error';
    appLog('play', 'connections fail, use current=$current $detail');
    return current;
  }
  final locals = connections.local.map((item) => item.url.trim()).where((url) => url.isNotEmpty).toList();
  appLog(
    'play',
    'probe start current=$current serverId=${connections.serverId} remote=${connections.remoteUrl ?? ''} locals=${locals.join(' ')}',
  );
  final matched = await _firstIdentity(locals, connections.serverId);
  final chosen = matched ?? current;
  appLog('play', 'probe chosen base=$chosen via=${matched == null ? 'current' : 'local'}');
  return chosen;
}

Future<String?> _firstIdentity(List<String> urls, String serverId) async {
  if (urls.isEmpty || serverId.isEmpty) return null;
  final pending = <Future<String?>>[];
  for (final url in urls) {
    pending.add(_probe(url, serverId));
  }
  final results = await Future.wait(pending);
  for (final url in results) {
    if (url != null) return url;
  }
  return null;
}

Future<String?> _probe(String base, String serverId) async {
  final dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(milliseconds: 800),
      receiveTimeout: const Duration(milliseconds: 800),
      responseType: ResponseType.json,
    ),
  );
  try {
    final response = await dio.get<dynamic>(ApiClient.resolveUrl(ServerConnection.parse(base), ApiPath.server.identity));
    final body = response.data;
    if (body is! Map) {
      appLog('play', 'probe $base invalid body');
      return null;
    }
    final data = body['data'];
    final got = data is Map ? data['serverId']?.toString() : null;
    if (got == serverId) {
      appLog('play', 'probe $base match');
      return base;
    }
    appLog('play', 'probe $base mismatch got=${got ?? ''}');
    return null;
  } catch (error) {
    appLog('play', 'probe $base fail $error');
    return null;
  } finally {
    dio.close(force: true);
  }
}

Future<String> _sessionCookie(ApiClient api) async {
  final base = api.baseUrl;
  if (base == null || base.isEmpty) return '';
  final cookies = await api.jar.loadForRequest(Uri.parse(base));
  return cookies.map((cookie) => '${cookie.name}=${cookie.value}').join('; ');
}

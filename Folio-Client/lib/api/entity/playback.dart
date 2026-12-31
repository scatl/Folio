import 'package:folio/api/entity/json_decode.dart';

class NowPlayingItem {
  const NowPlayingItem({
    required this.id,
    required this.username,
    required this.fileId,
    this.workId,
    required this.title,
    required this.subtitle,
    this.posterUrl,
    this.adult,
    required this.delivery,
    required this.action,
    required this.quality,
    this.bitrateBps,
    required this.positionMs,
    this.durationMs,
    required this.paused,
    required this.startedAt,
    this.deviceName,
  });

  final String id;
  final String username;
  final int fileId;
  final int? workId;
  final String title;
  final String subtitle;
  final String? posterUrl;
  final bool? adult;
  final String delivery;
  final String action;
  final String quality;
  final int? bitrateBps;
  final int positionMs;
  final int? durationMs;
  final bool paused;
  final String startedAt;
  final String? deviceName;

  factory NowPlayingItem.fromJson(Map<String, dynamic> json) {
    return NowPlayingItem(
      id: json['id']?.toString() ?? '',
      username: json['username']?.toString() ?? '',
      fileId: asInt(json['fileId']),
      workId: asIntOrNull(json['workId']),
      title: json['title']?.toString() ?? '',
      subtitle: json['subtitle']?.toString() ?? '',
      posterUrl: json['posterUrl']?.toString(),
      adult: asBoolOrNull(json['adult']),
      delivery: json['delivery']?.toString() ?? '',
      action: json['action']?.toString() ?? '',
      quality: json['quality']?.toString() ?? '',
      bitrateBps: asIntOrNull(json['bitrateBps']),
      positionMs: asIntOrNull(json['positionMs']) ?? 0,
      durationMs: asIntOrNull(json['durationMs']),
      paused: asBool(json['paused']),
      startedAt: json['startedAt']?.toString() ?? '',
      deviceName: json['deviceName']?.toString(),
    );
  }
}

class PlaybackHeartbeat {
  const PlaybackHeartbeat({required this.active, this.reason});

  final bool active;
  final String? reason;

  factory PlaybackHeartbeat.fromJson(Map<String, dynamic> json) {
    return PlaybackHeartbeat(
      active: asBool(json['active']),
      reason: json['reason']?.toString(),
    );
  }
}

class PlaybackProgress {
  const PlaybackProgress({
    required this.libraryFileId,
    this.workId,
    this.episodeId,
    this.fileName,
    required this.positionMs,
    this.durationMs,
    required this.completed,
    this.resumePositionMs,
    required this.updatedAt,
    this.seasonNumber,
    this.episodeNumber,
    this.episodeTitle,
  });

  final int libraryFileId;
  final int? workId;
  final int? episodeId;
  final String? fileName;
  final int positionMs;
  final int? durationMs;
  final bool completed;
  final int? resumePositionMs;
  final String updatedAt;
  final int? seasonNumber;
  final int? episodeNumber;
  final String? episodeTitle;

  String get episodeLabel {
    final s = seasonNumber;
    final e = episodeNumber;
    if (s == null || e == null) return '';
    return 'S${s}E$e';
  }

  factory PlaybackProgress.fromJson(Map<String, dynamic> json) {
    return PlaybackProgress(
      libraryFileId: asInt(json['libraryFileId']),
      workId: asIntOrNull(json['workId']),
      episodeId: asIntOrNull(json['episodeId']),
      fileName: json['fileName']?.toString(),
      positionMs: asInt(json['positionMs']),
      durationMs: asIntOrNull(json['durationMs']),
      completed: asBool(json['completed']),
      resumePositionMs: asIntOrNull(json['resumePositionMs']),
      updatedAt: json['updatedAt']?.toString() ?? '',
      seasonNumber: asIntOrNull(json['seasonNumber']),
      episodeNumber: asIntOrNull(json['episodeNumber']),
      episodeTitle: json['episodeTitle']?.toString(),
    );
  }
}

class ContinueWatchItem {
  const ContinueWatchItem({
    required this.workId,
    required this.workTitle,
    required this.kind,
    this.posterUrl,
    required this.libraryFileId,
    this.fileName,
    required this.positionMs,
    this.durationMs,
    required this.completed,
    this.resumePositionMs,
    required this.progressRatio,
    this.seasonNumber,
    this.episodeNumber,
    this.episodeTitle,
    required this.subtitle,
    this.adult,
  });

  final int workId;
  final String workTitle;
  final String kind;
  final String? posterUrl;
  final int libraryFileId;
  final String? fileName;
  final int positionMs;
  final int? durationMs;
  final bool completed;
  final int? resumePositionMs;
  final double progressRatio;
  final int? seasonNumber;
  final int? episodeNumber;
  final String? episodeTitle;
  final String subtitle;
  final bool? adult;

  factory ContinueWatchItem.fromJson(Map<String, dynamic> json) {
    return ContinueWatchItem(
      workId: asInt(json['workId']),
      workTitle: json['workTitle']?.toString() ?? '',
      kind: json['kind']?.toString() ?? '',
      posterUrl: json['posterUrl']?.toString(),
      libraryFileId: asInt(json['libraryFileId']),
      fileName: json['fileName']?.toString(),
      positionMs: asInt(json['positionMs']),
      durationMs: asIntOrNull(json['durationMs']),
      completed: asBool(json['completed']),
      resumePositionMs: asIntOrNull(json['resumePositionMs']),
      progressRatio: asDouble(json['progressRatio']) ?? 0,
      seasonNumber: asIntOrNull(json['seasonNumber']),
      episodeNumber: asIntOrNull(json['episodeNumber']),
      episodeTitle: json['episodeTitle']?.toString(),
      subtitle: json['subtitle']?.toString() ?? '',
      adult: asBoolOrNull(json['adult']),
    );
  }
}

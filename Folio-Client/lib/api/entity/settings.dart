import 'package:folio/api/entity/json_decode.dart';

class AppSettings {
  const AppSettings({
    required this.tmdbApiKeyConfigured,
    required this.tmdbBaseUrl,
    required this.tmdbLanguage,
    required this.tmdbLanguageEditable,
    required this.tmdbRequestsPerSecond,
    required this.omdbApiKeyConfigured,
    required this.omdbBaseUrl,
    required this.omdbRequestsPerSecond,
    required this.tvdbEnabled,
    required this.tvdbApiKeyConfigured,
    required this.tvdbPinConfigured,
    required this.tvdbBaseUrl,
    required this.tvdbRequestsPerSecond,
    required this.opensubtitlesApiKeyConfigured,
    required this.httpTimeoutSeconds,
    required this.matchAutoThreshold,
    required this.workerDelayMs,
    required this.workerMaxAttempts,
    required this.workerConcurrency,
    required this.scanIntervalMinutes,
    required this.watchEnabled,
    required this.playbackIgnoreBelowSeconds,
    required this.playbackCompleteRemainingSeconds,
    required this.transcodeHw,
    required this.transcodeMaxVideo,
    required this.transcodeVideoEnabled,
    required this.remoteQuality,
  });

  final bool tmdbApiKeyConfigured;
  final String tmdbBaseUrl;
  final String? tmdbLanguage;
  final bool tmdbLanguageEditable;
  final double tmdbRequestsPerSecond;
  final bool omdbApiKeyConfigured;
  final String omdbBaseUrl;
  final double omdbRequestsPerSecond;
  final bool tvdbEnabled;
  final bool tvdbApiKeyConfigured;
  final bool tvdbPinConfigured;
  final String tvdbBaseUrl;
  final double tvdbRequestsPerSecond;
  final bool opensubtitlesApiKeyConfigured;
  final int httpTimeoutSeconds;
  final double matchAutoThreshold;
  final int workerDelayMs;
  final int workerMaxAttempts;
  final int workerConcurrency;
  final int scanIntervalMinutes;
  final bool watchEnabled;
  final int playbackIgnoreBelowSeconds;
  final int playbackCompleteRemainingSeconds;
  final String transcodeHw;
  final int transcodeMaxVideo;
  final bool transcodeVideoEnabled;
  final String remoteQuality;

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    return AppSettings(
      tmdbApiKeyConfigured: asBool(json['tmdbApiKeyConfigured']),
      tmdbBaseUrl: json['tmdbBaseUrl']?.toString() ?? '',
      tmdbLanguage: json['tmdbLanguage']?.toString(),
      tmdbLanguageEditable: asBool(json['tmdbLanguageEditable']),
      tmdbRequestsPerSecond: asDouble(json['tmdbRequestsPerSecond']) ?? 30,
      omdbApiKeyConfigured: asBool(json['omdbApiKeyConfigured']),
      omdbBaseUrl: json['omdbBaseUrl']?.toString() ?? '',
      omdbRequestsPerSecond: asDouble(json['omdbRequestsPerSecond']) ?? 30,
      tvdbEnabled: asBool(json['tvdbEnabled']),
      tvdbApiKeyConfigured: asBool(json['tvdbApiKeyConfigured']),
      tvdbPinConfigured: asBool(json['tvdbPinConfigured']),
      tvdbBaseUrl: json['tvdbBaseUrl']?.toString() ?? '',
      tvdbRequestsPerSecond: asDouble(json['tvdbRequestsPerSecond']) ?? 30,
      opensubtitlesApiKeyConfigured: asBool(json['opensubtitlesApiKeyConfigured']),
      httpTimeoutSeconds: asInt(json['httpTimeoutSeconds']),
      matchAutoThreshold: asDouble(json['matchAutoThreshold']) ?? 0.72,
      workerDelayMs: asInt(json['workerDelayMs']),
      workerMaxAttempts: asInt(json['workerMaxAttempts']),
      workerConcurrency: asInt(json['workerConcurrency']),
      scanIntervalMinutes: asInt(json['scanIntervalMinutes']),
      watchEnabled: asBool(json['watchEnabled']),
      playbackIgnoreBelowSeconds:
          asIntOrNull(json['playbackIgnoreBelowSeconds']) ?? 10,
      playbackCompleteRemainingSeconds:
          asIntOrNull(json['playbackCompleteRemainingSeconds']) ?? 30,
      transcodeHw: json['transcodeHw']?.toString() ?? 'auto',
      transcodeMaxVideo: asIntOrNull(json['transcodeMaxVideo']) ?? 1,
      transcodeVideoEnabled: json['transcodeVideoEnabled'] == null
          ? true
          : asBool(json['transcodeVideoEnabled']),
      remoteQuality: json['remoteQuality']?.toString() ?? 'auto',
    );
  }
}

class TmdbImageSizes {
  const TmdbImageSizes({
    required this.source,
    required this.poster,
    required this.backdrop,
    required this.still,
    required this.profile,
    required this.logo,
  });

  final String source;
  final List<String> poster;
  final List<String> backdrop;
  final List<String> still;
  final List<String> profile;
  final List<String> logo;

  List<String> forKind(String kind) => switch (kind) {
    'poster' => poster,
    'backdrop' => backdrop,
    'still' => still,
    'profile' => profile,
    'logo' => logo,
    _ => const [],
  };

  factory TmdbImageSizes.fromJson(Map<String, dynamic> json) {
    return TmdbImageSizes(
      source: json['source']?.toString() ?? 'fallback',
      poster: jsonStringList(json['poster']),
      backdrop: jsonStringList(json['backdrop']),
      still: jsonStringList(json['still']),
      profile: jsonStringList(json['profile']),
      logo: jsonStringList(json['logo']),
    );
  }
}

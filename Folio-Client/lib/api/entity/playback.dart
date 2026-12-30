import 'package:folio/api/entity/json_decode.dart';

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

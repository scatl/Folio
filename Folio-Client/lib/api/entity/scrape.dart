import 'package:folio/api/entity/json_decode.dart';

class ScrapeJobStats {
  const ScrapeJobStats({required this.active});

  final int active;

  factory ScrapeJobStats.fromJson(Map<String, dynamic> json) {
    return ScrapeJobStats(active: asInt(json['active']));
  }
}

class ScrapeJobRow {
  const ScrapeJobRow({
    required this.id,
    required this.status,
    required this.attempts,
    required this.maxAttempts,
    required this.progress,
    required this.lastError,
    required this.fileId,
    required this.fileName,
    required this.locator,
    required this.matchStatus,
    required this.parsedTitle,
    required this.parsedYear,
    required this.parsedSeason,
    required this.parsedEpisode,
    required this.confidence,
    required this.message,
    required this.workId,
    required this.mediaLibraryId,
    required this.mediaLibraryName,
    this.seriesFolder,
  });

  final int id;
  final String status;
  final int attempts;
  final int maxAttempts;
  final String? progress;
  final String? lastError;
  final int fileId;
  final String fileName;
  final String locator;
  final String matchStatus;
  final String? parsedTitle;
  final int? parsedYear;
  final int? parsedSeason;
  final int? parsedEpisode;
  final double? confidence;
  final String? message;
  final int? workId;
  final int? mediaLibraryId;
  final String? mediaLibraryName;
  final String? seriesFolder;

  bool get canManualMatch =>
      matchStatus == 'needs_review' ||
      matchStatus == 'failed' ||
      matchStatus == 'matched';

  bool get canDelete => status != 'running';

  bool get canRetry => status == 'failed' || matchStatus == 'failed';

  bool get isLive => status == 'queued' || status == 'running';

  factory ScrapeJobRow.fromJson(Map<String, dynamic> json) {
    return ScrapeJobRow(
      id: asInt(json['id']),
      status: json['status']?.toString() ?? '',
      attempts: asInt(json['attempts']),
      maxAttempts: asInt(json['maxAttempts']),
      progress: json['progress']?.toString(),
      lastError: json['lastError']?.toString(),
      fileId: asInt(json['fileId']),
      fileName: json['fileName']?.toString() ?? '',
      locator: json['locator']?.toString() ?? '',
      matchStatus: json['matchStatus']?.toString() ?? '',
      parsedTitle: json['parsedTitle']?.toString(),
      parsedYear: asIntOrNull(json['parsedYear']),
      parsedSeason: asIntOrNull(json['parsedSeason']),
      parsedEpisode: asIntOrNull(json['parsedEpisode']),
      confidence: asDouble(json['confidence']),
      message: json['message']?.toString(),
      workId: asIntOrNull(json['workId']),
      mediaLibraryId: asIntOrNull(json['mediaLibraryId']),
      mediaLibraryName: json['mediaLibraryName']?.toString(),
      seriesFolder: json['seriesFolder']?.toString(),
    );
  }
}

class MatchCandidate {
  const MatchCandidate({
    required this.provider,
    required this.kind,
    required this.externalId,
    required this.title,
    required this.originalTitle,
    required this.year,
    required this.overview,
    required this.posterUrl,
    required this.score,
  });

  final String provider;
  final String kind;
  final String externalId;
  final String? title;
  final String? originalTitle;
  final int? year;
  final String? overview;
  final String? posterUrl;
  final double score;

  factory MatchCandidate.fromJson(Map<String, dynamic> json) {
    return MatchCandidate(
      provider: json['provider']?.toString() ?? '',
      kind: json['kind']?.toString() ?? 'movie',
      externalId: json['externalId']?.toString() ?? '',
      title: json['title']?.toString(),
      originalTitle: json['originalTitle']?.toString(),
      year: asIntOrNull(json['year']),
      overview: json['overview']?.toString(),
      posterUrl: json['posterUrl']?.toString(),
      score: asDouble(json['score']) ?? 0,
    );
  }
}

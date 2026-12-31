import 'package:folio/api/entity/json_decode.dart';

enum OfflineStatus { queued, downloading, paused, completed, failed }

OfflineStatus offlineStatusFrom(String? raw) {
  return switch (raw) {
    'downloading' => OfflineStatus.downloading,
    'paused' => OfflineStatus.paused,
    'completed' => OfflineStatus.completed,
    'failed' => OfflineStatus.failed,
    _ => OfflineStatus.queued,
  };
}

class OfflineSubtitle {
  const OfflineSubtitle({required this.name, required this.file});

  final String name;
  final String file;

  Map<String, dynamic> toJson() => {'name': name, 'file': file};

  factory OfflineSubtitle.fromJson(Map<String, dynamic> json) {
    return OfflineSubtitle(
      name: json['name']?.toString() ?? '',
      file: json['file']?.toString() ?? '',
    );
  }
}

class OfflineItem {
  const OfflineItem({
    required this.fileId,
    required this.workId,
    required this.kind,
    required this.title,
    this.workTitle,
    this.subtitle,
    required this.fileName,
    required this.videoFile,
    this.sizeBytes,
    this.downloadedBytes = 0,
    required this.status,
    this.posterUrl,
    this.posterFile,
    this.subtitles = const [],
    this.error,
    this.seasonNumber,
    this.episodeNumber,
    this.durationMs,
    required this.createdAt,
    required this.updatedAt,
  });

  final int fileId;
  final int workId;
  final String kind;
  final String title;
  final String? workTitle;
  final String? subtitle;
  final String fileName;
  final String videoFile;
  final int? sizeBytes;
  final int downloadedBytes;
  final OfflineStatus status;
  final String? posterUrl;
  final String? posterFile;
  final List<OfflineSubtitle> subtitles;
  final String? error;
  final int? seasonNumber;
  final int? episodeNumber;
  final int? durationMs;
  final String createdAt;
  final String updatedAt;

  bool get isComplete => status == OfflineStatus.completed;

  double get ratio {
    final total = sizeBytes;
    if (total == null || total <= 0) return 0;
    return (downloadedBytes / total).clamp(0.0, 1.0);
  }

  OfflineItem copyWith({
    String? title,
    String? workTitle,
    String? subtitle,
    String? fileName,
    String? videoFile,
    int? sizeBytes,
    int? downloadedBytes,
    OfflineStatus? status,
    String? posterUrl,
    String? posterFile,
    List<OfflineSubtitle>? subtitles,
    Object? error = _keep,
    int? durationMs,
    String? updatedAt,
  }) {
    return OfflineItem(
      fileId: fileId,
      workId: workId,
      kind: kind,
      title: title ?? this.title,
      workTitle: workTitle ?? this.workTitle,
      subtitle: subtitle ?? this.subtitle,
      fileName: fileName ?? this.fileName,
      videoFile: videoFile ?? this.videoFile,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      downloadedBytes: downloadedBytes ?? this.downloadedBytes,
      status: status ?? this.status,
      posterUrl: posterUrl ?? this.posterUrl,
      posterFile: posterFile ?? this.posterFile,
      subtitles: subtitles ?? this.subtitles,
      error: error == _keep ? this.error : error as String?,
      seasonNumber: seasonNumber,
      episodeNumber: episodeNumber,
      durationMs: durationMs ?? this.durationMs,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'fileId': fileId,
        'workId': workId,
        'kind': kind,
        'title': title,
        'workTitle': workTitle,
        'subtitle': subtitle,
        'fileName': fileName,
        'videoFile': videoFile,
        'sizeBytes': sizeBytes,
        'downloadedBytes': downloadedBytes,
        'status': status.name,
        'posterUrl': posterUrl,
        'posterFile': posterFile,
        'subtitles': subtitles.map((item) => item.toJson()).toList(),
        'error': error,
        'seasonNumber': seasonNumber,
        'episodeNumber': episodeNumber,
        'durationMs': durationMs,
        'createdAt': createdAt,
        'updatedAt': updatedAt,
      };

  factory OfflineItem.fromJson(Map<String, dynamic> json) {
    return OfflineItem(
      fileId: asInt(json['fileId']),
      workId: asIntOrNull(json['workId']) ?? 0,
      kind: json['kind']?.toString() ?? 'movie',
      title: json['title']?.toString() ?? '',
      workTitle: json['workTitle']?.toString(),
      subtitle: json['subtitle']?.toString(),
      fileName: json['fileName']?.toString() ?? '',
      videoFile: json['videoFile']?.toString() ?? json['fileName']?.toString() ?? 'video',
      sizeBytes: asIntOrNull(json['sizeBytes']),
      downloadedBytes: asIntOrNull(json['downloadedBytes']) ?? 0,
      status: offlineStatusFrom(json['status']?.toString()),
      posterUrl: json['posterUrl']?.toString(),
      posterFile: json['posterFile']?.toString(),
      subtitles: jsonMaps(json['subtitles']).map(OfflineSubtitle.fromJson).toList(),
      error: json['error']?.toString(),
      seasonNumber: asIntOrNull(json['seasonNumber']),
      episodeNumber: asIntOrNull(json['episodeNumber']),
      durationMs: asIntOrNull(json['durationMs']),
      createdAt: json['createdAt']?.toString() ?? '',
      updatedAt: json['updatedAt']?.toString() ?? '',
    );
  }
}

const _keep = Object();

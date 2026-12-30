import 'package:folio/api/entity/json_decode.dart';

class PlaylistSummary {
  const PlaylistSummary({
    required this.id,
    required this.name,
    required this.itemCount,
    this.posterUrl,
    this.contains = false,
  });

  final int id;
  final String name;
  final int itemCount;
  final String? posterUrl;
  final bool contains;

  factory PlaylistSummary.fromJson(Map<String, dynamic> json) {
    return PlaylistSummary(
      id: asInt(json['id']),
      name: json['name']?.toString() ?? '',
      itemCount: asInt(json['itemCount']),
      posterUrl: json['posterUrl']?.toString(),
      contains: asBool(json['contains']),
    );
  }
}

class PlaylistItem {
  const PlaylistItem({
    required this.workId,
    required this.workTitle,
    required this.kind,
    this.year,
    this.posterUrl,
    required this.subtitle,
    this.playFileId,
    this.playFileName,
    this.seasonNumber,
    this.episodeNumber,
    this.episodeTitle,
  });

  final int workId;
  final String workTitle;
  final String kind;
  final int? year;
  final String? posterUrl;
  final String subtitle;
  final int? playFileId;
  final String? playFileName;
  final int? seasonNumber;
  final int? episodeNumber;
  final String? episodeTitle;

  factory PlaylistItem.fromJson(Map<String, dynamic> json) {
    return PlaylistItem(
      workId: asInt(json['workId']),
      workTitle: json['workTitle']?.toString() ?? '',
      kind: json['kind']?.toString() ?? '',
      year: asIntOrNull(json['year']),
      posterUrl: json['posterUrl']?.toString(),
      subtitle: json['subtitle']?.toString() ?? '',
      playFileId: asIntOrNull(json['playFileId']),
      playFileName: json['playFileName']?.toString(),
      seasonNumber: asIntOrNull(json['seasonNumber']),
      episodeNumber: asIntOrNull(json['episodeNumber']),
      episodeTitle: json['episodeTitle']?.toString(),
    );
  }
}

class PlaylistDetail {
  const PlaylistDetail({
    required this.id,
    required this.name,
    required this.items,
  });

  final int id;
  final String name;
  final List<PlaylistItem> items;

  factory PlaylistDetail.fromJson(Map<String, dynamic> json) {
    final raw = json['items'];
    return PlaylistDetail(
      id: asInt(json['id']),
      name: json['name']?.toString() ?? '',
      items: raw is List
          ? raw
                .whereType<Map>()
                .map(
                  (item) =>
                      PlaylistItem.fromJson(Map<String, dynamic>.from(item)),
                )
                .toList()
          : const [],
    );
  }
}

class PlaylistQueueEntry {
  const PlaylistQueueEntry({
    required this.workId,
    required this.workTitle,
    required this.kind,
    this.posterUrl,
    required this.fileId,
    required this.fileName,
    this.seasonNumber,
    this.episodeNumber,
    this.episodeTitle,
    required this.label,
  });

  final int workId;
  final String workTitle;
  final String kind;
  final String? posterUrl;
  final int fileId;
  final String fileName;
  final int? seasonNumber;
  final int? episodeNumber;
  final String? episodeTitle;
  final String label;

  factory PlaylistQueueEntry.fromJson(Map<String, dynamic> json) {
    return PlaylistQueueEntry(
      workId: asInt(json['workId']),
      workTitle: json['workTitle']?.toString() ?? '',
      kind: json['kind']?.toString() ?? '',
      posterUrl: json['posterUrl']?.toString(),
      fileId: asInt(json['fileId']),
      fileName: json['fileName']?.toString() ?? 'video',
      seasonNumber: asIntOrNull(json['seasonNumber']),
      episodeNumber: asIntOrNull(json['episodeNumber']),
      episodeTitle: json['episodeTitle']?.toString(),
      label: json['label']?.toString() ?? '',
    );
  }
}

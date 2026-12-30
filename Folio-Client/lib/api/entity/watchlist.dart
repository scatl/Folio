import 'package:folio/api/entity/json_decode.dart';

class WatchlistItem {
  const WatchlistItem({
    required this.workId,
    required this.workTitle,
    required this.kind,
    this.year,
    this.posterUrl,
    required this.subtitle,
    this.adult,
  });

  final int workId;
  final String workTitle;
  final String kind;
  final int? year;
  final String? posterUrl;
  final String subtitle;
  final bool? adult;

  factory WatchlistItem.fromJson(Map<String, dynamic> json) {
    return WatchlistItem(
      workId: asInt(json['workId']),
      workTitle: json['workTitle']?.toString() ?? '',
      kind: json['kind']?.toString() ?? '',
      year: asIntOrNull(json['year']),
      posterUrl: json['posterUrl']?.toString(),
      subtitle: json['subtitle']?.toString() ?? '',
      adult: asBoolOrNull(json['adult']),
    );
  }
}

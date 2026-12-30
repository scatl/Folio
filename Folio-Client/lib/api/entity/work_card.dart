import 'package:folio/api/entity/json_decode.dart';
import 'package:folio/i18n/folio_i18n.dart';

class WorkCard {
  const WorkCard({
    required this.id,
    required this.kind,
    required this.originalTitle,
    required this.title,
    required this.year,
    required this.posterUrl,
    required this.rating,
    required this.genres,
    required this.popularity,
    this.watchState,
    this.adult,
  });

  final int id;
  final String kind;
  final String originalTitle;
  final String title;
  final int? year;
  final String? posterUrl;
  final double? rating;
  final List<String> genres;
  final double? popularity;
  final String? watchState;
  final bool? adult;

  WorkCard copyWith({String? watchState}) => WorkCard(
    id: id,
    kind: kind,
    originalTitle: originalTitle,
    title: title,
    year: year,
    posterUrl: posterUrl,
    rating: rating,
    genres: genres,
    popularity: popularity,
    watchState: watchState ?? this.watchState,
    adult: adult,
  );

  String get kindLabel => kind == 'series'
      ? folioTranslate('common.series')
      : folioTranslate('common.movie');

  factory WorkCard.fromJson(Map<String, dynamic> json) {
    final genres = json['genres'];
    return WorkCard(
      id: asInt(json['id']),
      kind: json['kind']?.toString() ?? 'movie',
      originalTitle: json['originalTitle']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      year: asIntOrNull(json['year']),
      posterUrl: json['posterUrl']?.toString(),
      rating: asDouble(json['rating']),
      genres: genres is List
          ? genres.map((item) => item.toString()).toList()
          : const [],
      popularity: asDouble(json['popularity']),
      watchState: json['watchState']?.toString(),
      adult: asBoolOrNull(json['adult']),
    );
  }
}

class PageResult<T> {
  const PageResult({
    required this.items,
    required this.page,
    required this.size,
    required this.total,
    required this.totalPages,
  });

  final List<T> items;
  final int page;
  final int size;
  final int total;
  final int totalPages;

  factory PageResult.fromJson(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic>) decode,
  ) {
    final raw = json['items'];
    return PageResult(
      items: raw is List
          ? raw
                .whereType<Map>()
                .map((item) => decode(Map<String, dynamic>.from(item)))
                .toList()
          : const [],
      page: asInt(json['page']),
      size: asInt(json['size']),
      total: asInt(json['total']),
      totalPages: asInt(json['totalPages']),
    );
  }
}

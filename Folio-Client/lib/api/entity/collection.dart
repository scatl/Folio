import 'package:folio/api/entity/json_decode.dart';

class CollectionCard {
  const CollectionCard({
    required this.id,
    required this.name,
    required this.posterUrl,
    required this.count,
  });

  final String id;
  final String name;
  final String? posterUrl;
  final int count;

  factory CollectionCard.fromJson(Map<String, dynamic> json) {
    return CollectionCard(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      posterUrl: json['posterUrl']?.toString(),
      count: asInt(json['count']),
    );
  }
}

class CollectionPart {
  const CollectionPart({
    required this.tmdbId,
    required this.title,
    required this.originalTitle,
    required this.overview,
    required this.year,
    required this.releaseDate,
    required this.posterUrl,
    required this.backdropUrl,
    required this.workId,
    required this.hasLocalMedia,
    required this.rating,
    required this.voteCount,
    required this.genres,
    required this.originalLanguage,
    this.adult,
  });

  final String tmdbId;
  final String title;
  final String? originalTitle;
  final String? overview;
  final int? year;
  final String? releaseDate;
  final String? posterUrl;
  final String? backdropUrl;
  final int? workId;
  final bool hasLocalMedia;
  final double? rating;
  final int? voteCount;
  final List<String> genres;
  final String? originalLanguage;
  final bool? adult;

  bool get inLibrary => hasLocalMedia;

  factory CollectionPart.fromJson(Map<String, dynamic> json) {
    return CollectionPart(
      tmdbId: json['tmdbId']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      originalTitle: json['originalTitle']?.toString(),
      overview: json['overview']?.toString(),
      year: asIntOrNull(json['year']),
      releaseDate: json['releaseDate']?.toString(),
      posterUrl: json['posterUrl']?.toString(),
      backdropUrl: json['backdropUrl']?.toString(),
      workId: asIntOrNull(json['workId']),
      hasLocalMedia: json['hasLocalMedia'] == true,
      rating: asDouble(json['rating']),
      voteCount: asIntOrNull(json['voteCount']),
      genres: jsonStringList(json['genres']),
      originalLanguage: json['originalLanguage']?.toString(),
      adult: asBoolOrNull(json['adult']),
    );
  }
}

class CollectionDetail {
  const CollectionDetail({
    required this.id,
    required this.name,
    required this.overview,
    required this.posterUrl,
    required this.backdropUrl,
    required this.parts,
    required this.localCount,
  });

  final String id;
  final String name;
  final String? overview;
  final String? posterUrl;
  final String? backdropUrl;
  final List<CollectionPart> parts;
  final int localCount;

  factory CollectionDetail.fromJson(Map<String, dynamic> json) {
    return CollectionDetail(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      overview: json['overview']?.toString(),
      posterUrl: json['posterUrl']?.toString(),
      backdropUrl: json['backdropUrl']?.toString(),
      parts: jsonMaps(json['parts']).map(CollectionPart.fromJson).toList(),
      localCount: asInt(json['localCount']),
    );
  }
}

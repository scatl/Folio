import 'package:folio/api/entity/json_decode.dart';

class PersonWorkCredit {
  const PersonWorkCredit({
    required this.mediaType,
    required this.tmdbId,
    required this.title,
    required this.originalTitle,
    required this.year,
    required this.releaseDate,
    required this.posterUrl,
    required this.character,
    required this.job,
    required this.department,
    required this.workId,
    required this.hasLocalMedia,
    this.adult,
  });

  final String mediaType;
  final String tmdbId;
  final String title;
  final String? originalTitle;
  final int? year;
  final String? releaseDate;
  final String? posterUrl;
  final String? character;
  final String? job;
  final String? department;
  final int? workId;
  final bool hasLocalMedia;
  final bool? adult;

  bool get inLibrary => hasLocalMedia;

  String get role {
    final characterName = character?.trim();
    if (characterName != null && characterName.isNotEmpty) return characterName;
    final jobName = job?.trim();
    if (jobName != null && jobName.isNotEmpty) return jobName;
    return department?.trim() ?? '';
  }

  factory PersonWorkCredit.fromJson(Map<String, dynamic> json) {
    return PersonWorkCredit(
      mediaType: json['mediaType']?.toString() ?? 'movie',
      tmdbId: json['tmdbId']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      originalTitle: json['originalTitle']?.toString(),
      year: asIntOrNull(json['year']),
      releaseDate: json['releaseDate']?.toString(),
      posterUrl: json['posterUrl']?.toString(),
      character: json['character']?.toString(),
      job: json['job']?.toString(),
      department: json['department']?.toString(),
      workId: asIntOrNull(json['workId']),
      hasLocalMedia: json['hasLocalMedia'] == true,
      adult: asBoolOrNull(json['adult']),
    );
  }
}

class PersonDetail {
  const PersonDetail({
    required this.provider,
    required this.externalId,
    required this.name,
    required this.biography,
    required this.birthday,
    required this.deathday,
    required this.placeOfBirth,
    required this.profileUrl,
    required this.knownForDepartment,
    required this.alsoKnownAs,
    required this.credits,
    required this.localCount,
    required this.detailFetchedAt,
  });

  final String provider;
  final String externalId;
  final String name;
  final String? biography;
  final String? birthday;
  final String? deathday;
  final String? placeOfBirth;
  final String? profileUrl;
  final String? knownForDepartment;
  final List<String> alsoKnownAs;
  final List<PersonWorkCredit> credits;
  final int localCount;
  final String? detailFetchedAt;

  bool get canRefresh => provider.trim().toLowerCase() == 'tmdb';

  factory PersonDetail.fromJson(Map<String, dynamic> json) {
    final aka = json['alsoKnownAs'];
    return PersonDetail(
      provider: json['provider']?.toString() ?? '',
      externalId: json['externalId']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      biography: json['biography']?.toString(),
      birthday: json['birthday']?.toString(),
      deathday: json['deathday']?.toString(),
      placeOfBirth: json['placeOfBirth']?.toString(),
      profileUrl: json['profileUrl']?.toString(),
      knownForDepartment: json['knownForDepartment']?.toString(),
      alsoKnownAs: aka is List
          ? aka
                .map((item) => item?.toString().trim() ?? '')
                .where((item) => item.isNotEmpty)
                .toList()
          : const [],
      credits: jsonMaps(json['credits'])
          .map(PersonWorkCredit.fromJson)
          .toList(),
      localCount: asInt(json['localCount']),
      detailFetchedAt: json['detailFetchedAt']?.toString(),
    );
  }
}

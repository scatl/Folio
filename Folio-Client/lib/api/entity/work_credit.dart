import 'package:folio/api/entity/json_decode.dart';
import 'package:folio/i18n/folio_i18n.dart';

class WorkCredit {
  const WorkCredit({
    required this.provider,
    required this.externalId,
    required this.name,
    required this.profileUrl,
    required this.department,
    required this.job,
    required this.character,
    required this.order,
    this.episodeCount,
  });

  final String provider;
  final String externalId;
  final String name;
  final String? profileUrl;
  final String? department;
  final String? job;
  final String? character;
  final int order;
  final int? episodeCount;

  bool get isCast =>
      (character != null && character!.isNotEmpty) ||
      department == 'Acting' ||
      department == 'cast' ||
      job == 'Actor' ||
      job == 'actor' ||
      job == 'guest_star';

  String get subtitle {
    final role = isCast
        ? (character?.isNotEmpty == true
              ? character!
              : (job == 'guest_star'
                    ? folioTranslate('meta.role.guest')
                    : folioTranslate('meta.role.actor')))
        : (job ?? department ?? folioTranslate('meta.role.crew'));
    final count = episodeCount;
    if (count == null) return role;
    return folioTranslate('meta.role.episodes', {'role': role, 'n': count});
  }

  factory WorkCredit.fromJson(Map<String, dynamic> json) {
    return WorkCredit(
      provider: json['provider']?.toString() ?? '',
      externalId: json['externalId']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      profileUrl: json['profileUrl']?.toString(),
      department: json['department']?.toString(),
      job: json['job']?.toString(),
      character: json['character']?.toString(),
      order: asIntOrNull(json['order']) ?? 0,
      episodeCount: asIntOrNull(json['episodeCount']),
    );
  }
}

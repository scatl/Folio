import 'package:folio/api/entity/json_decode.dart';
import 'package:folio/api/entity/provider.dart';
import 'package:folio/i18n/folio_i18n.dart';

class WorkTranslation {
  const WorkTranslation({
    required this.locale,
    required this.title,
    required this.overview,
    required this.tagline,
  });

  final String locale;
  final String title;
  final String? overview;
  final String? tagline;

  factory WorkTranslation.fromJson(Map<String, dynamic> json) {
    return WorkTranslation(
      locale: json['locale']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      overview: json['overview']?.toString(),
      tagline: json['tagline']?.toString(),
    );
  }
}

class WorkFact {
  const WorkFact(this.label, this.value, {this.href});

  final String label;
  final String value;
  final String? href;
}

class WorkExternalId {
  const WorkExternalId({required this.provider, required this.externalId});

  final String provider;
  final String externalId;

  String get title => providerTitle(provider);

  String? get logoAsset => providerLogoAsset(provider);

  String? urlFor(String kind) {
    if (externalId.startsWith('http://') || externalId.startsWith('https://'))
      return externalId;
    switch (provider) {
      case 'tmdb':
        if (kind == 'episode')
          return 'https://www.themoviedb.org/tv/episode/$externalId';
        return kind == 'series'
            ? 'https://www.themoviedb.org/tv/$externalId'
            : 'https://www.themoviedb.org/movie/$externalId';
      case 'imdb':
        return 'https://www.imdb.com/title/$externalId';
      case 'tvdb':
        return kind == 'episode'
            ? 'https://www.thetvdb.com/?tab=episode&id=$externalId'
            : 'https://www.thetvdb.com/?tab=series&id=$externalId';
      case 'wikidata':
        return 'https://www.wikidata.org/wiki/$externalId';
      case 'facebook':
        return 'https://www.facebook.com/$externalId';
      case 'instagram':
        return 'https://www.instagram.com/$externalId';
      case 'twitter':
        return 'https://twitter.com/$externalId';
      default:
        return null;
    }
  }

  factory WorkExternalId.fromJson(Map<String, dynamic> json) {
    return WorkExternalId(
      provider: json['provider']?.toString() ?? '',
      externalId: json['externalId']?.toString() ?? '',
    );
  }
}

class WorkArtwork {
  const WorkArtwork({required this.kind, required this.remoteUrl, this.locale});

  final String kind;
  final String remoteUrl;
  final String? locale;

  factory WorkArtwork.fromJson(Map<String, dynamic> json) {
    return WorkArtwork(
      kind: json['kind']?.toString() ?? '',
      remoteUrl: json['remoteUrl']?.toString() ?? '',
      locale: json['locale']?.toString(),
    );
  }
}

class WorkKeyword {
  const WorkKeyword({required this.name});

  final String name;

  factory WorkKeyword.fromJson(Map<String, dynamic> json) {
    return WorkKeyword(name: json['name']?.toString() ?? '');
  }
}

class WorkCompany {
  const WorkCompany({
    required this.externalId,
    required this.name,
    required this.originCountry,
    required this.logoUrl,
    required this.role,
  });

  final String externalId;
  final String name;
  final String? originCountry;
  final String? logoUrl;
  final String role;

  String get roleLabel {
    switch (role) {
      case 'production':
        return folioTranslate('meta.company.production');
      case 'network':
        return folioTranslate('meta.company.network');
      case 'distributor':
        return folioTranslate('meta.company.distributor');
      default:
        return role;
    }
  }

  String? get href {
    final id = externalId.trim();
    if (id.isEmpty) return null;
    if (id.startsWith('http://') || id.startsWith('https://')) return id;
    return 'https://www.themoviedb.org/company/$id';
  }

  factory WorkCompany.fromJson(Map<String, dynamic> json) {
    return WorkCompany(
      externalId: json['externalId']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      originCountry: json['originCountry']?.toString(),
      logoUrl: json['logoUrl']?.toString(),
      role: json['role']?.toString() ?? '',
    );
  }
}

class WorkCountry {
  const WorkCountry({
    required this.code,
    required this.name,
    required this.kind,
  });

  final String code;
  final String? name;
  final String kind;

  String get label => name?.trim().isNotEmpty == true ? name!.trim() : code;

  String get kindLabel {
    switch (kind.trim()) {
      case 'production':
        return folioTranslate('meta.country.production');
      case 'origin':
        return folioTranslate('meta.country.origin');
      default:
        return kind.trim();
    }
  }

  factory WorkCountry.fromJson(Map<String, dynamic> json) {
    return WorkCountry(
      code: json['code']?.toString() ?? '',
      name: json['name']?.toString(),
      kind: json['kind']?.toString() ?? '',
    );
  }
}

class WorkLanguage {
  const WorkLanguage({required this.code, required this.name});

  final String code;
  final String? name;

  String get label => name?.trim().isNotEmpty == true ? name!.trim() : code;

  factory WorkLanguage.fromJson(Map<String, dynamic> json) {
    return WorkLanguage(
      code: json['code']?.toString() ?? '',
      name: json['name']?.toString(),
    );
  }
}

class WorkVideo {
  const WorkVideo({
    required this.site,
    required this.type,
    required this.name,
    required this.key,
    required this.language,
    required this.official,
  });

  final String? site;
  final String? type;
  final String? name;
  final String? key;
  final String? language;
  final bool? official;

  String get heading {
    final title = name?.trim();
    if (title != null && title.isNotEmpty) return title;
    final kind = type?.trim();
    if (kind != null && kind.isNotEmpty) return kind;
    return folioTranslate('common.video');
  }

  String get meta {
    final parts = [
      if (site != null && site!.trim().isNotEmpty) site!.trim() else '—',
      if (type != null && type!.trim().isNotEmpty) type!.trim(),
      if (language != null && language!.trim().isNotEmpty) language!.trim(),
      if (official != null)
        (official!
            ? folioTranslate('common.official')
            : folioTranslate('common.unofficial')),
    ];
    return parts.join(' · ');
  }

  String? get url {
    final id = key?.trim();
    if (id == null || id.isEmpty) return null;
    final host = (site ?? '').toLowerCase();
    if (host.contains('youtube')) return 'https://www.youtube.com/watch?v=$id';
    if (host.contains('vimeo')) return 'https://vimeo.com/$id';
    return null;
  }

  String? get thumbnailUrl {
    final id = key?.trim();
    if (id == null || id.isEmpty) return null;
    final host = (site ?? '').toLowerCase();
    if (host.contains('youtube'))
      return 'https://img.youtube.com/vi/$id/hqdefault.jpg';
    return null;
  }

  factory WorkVideo.fromJson(Map<String, dynamic> json) {
    return WorkVideo(
      site: json['site']?.toString(),
      type: json['type']?.toString(),
      name: json['name']?.toString(),
      key: json['key']?.toString(),
      language: json['language']?.toString(),
      official: asBoolOrNull(json['official']),
    );
  }
}

class WorkPerson {
  const WorkPerson({
    required this.provider,
    required this.externalId,
    required this.name,
    required this.profileUrl,
    required this.images,
  });

  final String provider;
  final String externalId;
  final String name;
  final String? profileUrl;
  final List<WorkArtwork> images;

  String get subtitle => '${provider.toUpperCase()} · $externalId';

  String? get imageUrl {
    final profile = profileUrl?.trim();
    if (profile != null && profile.isNotEmpty) return profile;
    for (final image in images) {
      if (image.kind == 'poster' || image.kind == 'still') {
        if (image.remoteUrl.isNotEmpty) return image.remoteUrl;
      }
    }
    for (final image in images) {
      if (image.remoteUrl.isNotEmpty) return image.remoteUrl;
    }
    return null;
  }

  factory WorkPerson.fromJson(Map<String, dynamic> json) {
    return WorkPerson(
      provider: json['provider']?.toString() ?? '',
      externalId: json['externalId']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      profileUrl: json['profileUrl']?.toString(),
      images: jsonMaps(json['images'])
          .map(WorkArtwork.fromJson)
          .where((item) => item.remoteUrl.isNotEmpty)
          .toList(),
    );
  }
}

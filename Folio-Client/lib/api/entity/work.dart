import 'package:folio/api/entity/content_rating.dart';
import 'package:folio/api/entity/json_decode.dart';
import 'package:folio/api/entity/library_file.dart';
import 'package:folio/api/entity/work_credit.dart';
import 'package:folio/api/entity/work_meta.dart';
import 'package:folio/api/entity/work_rating.dart';
import 'package:folio/i18n/folio_i18n.dart';
import 'package:folio/util/scrape_language.dart';

class SeasonCard {
  const SeasonCard({
    required this.seasonNumber,
    required this.name,
    required this.localEpisodeCount,
    required this.episodeCount,
    required this.airDate,
    required this.posterUrl,
  });

  final int seasonNumber;
  final String? name;
  final int localEpisodeCount;
  final int? episodeCount;
  final String? airDate;
  final String? posterUrl;

  String get heading {
    final base = folioTranslate('common.seasonN', {'n': seasonNumber});
    final label = name?.trim();
    if (label == null ||
        label.isEmpty ||
        label == base ||
        RegExp(r'^season\s*\d+$', caseSensitive: false).hasMatch(label)) {
      return base;
    }
    return '$base $label';
  }

  factory SeasonCard.fromJson(Map<String, dynamic> json) {
    final direct = json['posterUrl']?.toString()?.trim();
    String? poster = (direct != null && direct.isNotEmpty) ? direct : null;
    if (poster == null) {
      final arts = jsonMaps(json['artworks']);
      String? still;
      String? any;
      for (final art in arts) {
        final url = art['remoteUrl']?.toString();
        if (url == null || url.isEmpty) continue;
        final kind = art['kind']?.toString();
        any ??= url;
        if (kind == 'poster') {
          poster = url;
          break;
        }
        if (kind == 'still' && still == null) still = url;
      }
      poster ??= still ?? any;
    }
    return SeasonCard(
      seasonNumber: asInt(json['seasonNumber']),
      name: json['name']?.toString(),
      localEpisodeCount: asIntOrNull(json['localEpisodeCount']) ?? 0,
      episodeCount: asIntOrNull(json['episodeCount']),
      airDate: json['airDate']?.toString(),
      posterUrl: poster,
    );
  }
}

class WorkDetail {
  const WorkDetail({
    required this.id,
    required this.kind,
    required this.originalTitle,
    required this.originalLanguage,
    required this.year,
    required this.premiereDate,
    required this.runtimeMinutes,
    required this.status,
    required this.homepage,
    required this.popularity,
    required this.budget,
    required this.revenue,
    required this.adult,
    required this.showType,
    required this.inProduction,
    required this.lastAirDate,
    required this.numberOfSeasons,
    required this.numberOfEpisodes,
    required this.collectionExternalId,
    required this.collectionName,
    required this.awards,
    required this.sourceProvider,
    required this.translations,
    required this.externalIds,
    required this.ratings,
    required this.artworks,
    required this.genres,
    required this.credits,
    required this.people,
    required this.companies,
    required this.countries,
    required this.spokenLanguages,
    required this.keywords,
    required this.videos,
    required this.seasons,
    required this.files,
    required this.posterUrl,
    required this.backdropUrl,
    required this.contentRatings,
  });

  final int id;
  final String kind;
  final String originalTitle;
  final String? originalLanguage;
  final int? year;
  final String? premiereDate;
  final int? runtimeMinutes;
  final String? status;
  final String? homepage;
  final double? popularity;
  final int? budget;
  final int? revenue;
  final bool? adult;
  final String? showType;
  final bool? inProduction;
  final String? lastAirDate;
  final int? numberOfSeasons;
  final int? numberOfEpisodes;
  final String? collectionExternalId;
  final String? collectionName;
  final String? awards;
  final String? sourceProvider;
  final List<WorkTranslation> translations;
  final List<WorkExternalId> externalIds;
  final List<WorkRating> ratings;
  final List<WorkArtwork> artworks;
  final List<String> genres;
  final List<WorkCredit> credits;
  final List<WorkPerson> people;
  final List<WorkCompany> companies;
  final List<WorkCountry> countries;
  final List<WorkLanguage> spokenLanguages;
  final List<WorkKeyword> keywords;
  final List<WorkVideo> videos;
  final List<SeasonCard> seasons;
  final List<LibraryFileBrief> files;
  final String? posterUrl;
  final String? backdropUrl;
  final List<ContentRating> contentRatings;

  bool get isSeries => kind == 'series';

  String get displayTitle {
    for (final item in translations) {
      if (matchesScrapeLocale(item.locale) && item.title.trim().isNotEmpty)
        return item.title.trim();
    }
    return originalTitle;
  }

  String? get overview {
    for (final item in translations) {
      final text = item.overview?.trim();
      if (matchesScrapeLocale(item.locale) && text != null && text.isNotEmpty)
        return text;
    }
    return null;
  }

  String? get tagline {
    for (final item in translations) {
      final text = item.tagline?.trim();
      if (matchesScrapeLocale(item.locale) && text != null && text.isNotEmpty)
        return text;
    }
    return null;
  }

  List<WorkRating> get sortedRatings {
    int rank(String provider) {
      switch (provider) {
        case 'imdb':
          return 0;
        case 'rottentomatoes':
          return 1;
        case 'rt_audience':
          return 2;
        case 'metacritic':
          return 3;
        case 'tmdb':
          return 4;
        default:
          return 5;
      }
    }

    final rows = [...ratings];
    rows.sort((a, b) => rank(a.provider).compareTo(rank(b.provider)));
    return rows;
  }

  List<WorkCredit> get cast {
    final rows = credits.where((item) => item.isCast).toList();
    rows.sort((a, b) => a.order.compareTo(b.order));
    return rows;
  }

  List<WorkCredit> get crew {
    final rows = credits.where((item) => !item.isCast).toList();
    rows.sort((a, b) => a.order.compareTo(b.order));
    return rows;
  }

  List<({String kind, List<WorkArtwork> items})> get artworksByKind {
    final grouped = <String, List<WorkArtwork>>{};
    for (final art in artworks) {
      if (art.remoteUrl.isEmpty) continue;
      grouped.putIfAbsent(art.kind, () => []).add(art);
    }
    return [
      for (final entry in grouped.entries)
        (kind: entry.key, items: entry.value),
    ];
  }

  List<WorkFact> get facts {
    final rows = <WorkFact>[];
    void push(String label, String? value, {String? href}) {
      final text = value?.trim();
      if (text == null || text.isEmpty) return;
      rows.add(WorkFact(label, text, href: href));
    }

    String? flag(bool? value) {
      if (value == null) return null;
      return value ? folioTranslate('meta.yes') : folioTranslate('meta.no');
    }

    String? namedLanguage(String? code) {
      final raw = code?.trim();
      if (raw == null || raw.isEmpty) return null;
      for (final item in spokenLanguages) {
        if (item.code.trim().toLowerCase() != raw.toLowerCase()) continue;
        final name = item.name?.trim();
        if (name != null &&
            name.isNotEmpty &&
            name.toLowerCase() != raw.toLowerCase()) {
          return '$name（$raw）';
        }
      }
      return raw;
    }

    String? money(int? value) {
      if (value == null) return null;
      final digits = value.abs().toString();
      final grouped = StringBuffer();
      for (var i = 0; i < digits.length; i++) {
        if (i > 0 && (digits.length - i) % 3 == 0) grouped.write(',');
        grouped.write(digits[i]);
      }
      return '${value < 0 ? '-' : ''}US\$$grouped';
    }

    push('ID', '$id');
    push(
      folioTranslate('work.fact.kind'),
      kind == 'series'
          ? folioTranslate('common.series')
          : folioTranslate('common.movie'),
    );
    push(
      folioTranslate('work.fact.source'),
      sourceProvider?.trim().isNotEmpty == true
          ? sourceProvider!.toUpperCase()
          : null,
    );
    push(folioTranslate('work.fact.originalTitle'), originalTitle);
    push(
      folioTranslate('work.fact.originalLanguage'),
      namedLanguage(originalLanguage),
    );
    push(folioTranslate('work.fact.year'), year?.toString());
    push(folioTranslate('work.fact.premiere'), premiereDate);
    push(folioTranslate('work.fact.lastAir'), lastAirDate);
    push(
      folioTranslate('work.fact.runtime'),
      runtimeMinutes == null
          ? null
          : folioTranslate('work.fact.runtimeValue', {'n': runtimeMinutes}),
    );
    push(folioTranslate('work.fact.status'), folioLocalizeMessage(status));
    push(folioTranslate('work.fact.showType'), folioLocalizeMessage(showType));
    push(folioTranslate('work.fact.inProduction'), flag(inProduction));
    push(folioTranslate('work.fact.adult'), flag(adult));
    final seasonEpisode = [
      if (numberOfSeasons != null)
        folioTranslate('work.fact.seasonCount', {'n': numberOfSeasons}),
      if (numberOfEpisodes != null)
        folioTranslate('work.fact.episodeCount', {'n': numberOfEpisodes}),
    ].join();
    push(
      folioTranslate('work.fact.seasonsEps'),
      seasonEpisode.isEmpty ? null : seasonEpisode,
    );
    push(
      folioTranslate('work.fact.popularity'),
      popularity?.toStringAsFixed(3),
    );
    push(folioTranslate('work.fact.budget'), money(budget));
    push(folioTranslate('work.fact.revenue'), money(revenue));
    push(folioTranslate('work.fact.collection'), collectionName);
    push(folioTranslate('work.fact.collectionId'), collectionExternalId);
    push(folioTranslate('work.fact.awards'), awards);
    final site = homepage?.trim();
    push(folioTranslate('work.fact.website'), site, href: site);
    return rows;
  }

  factory WorkDetail.fromJson(Map<String, dynamic> json) {
    final arts = jsonMaps(json['artworks']);
    String? firstArt(String kind) {
      for (final art in arts) {
        if (art['kind'] != kind) continue;
        final url = art['remoteUrl']?.toString()?.trim();
        if (url != null && url.isNotEmpty) return url;
      }
      return null;
    }

    String? fieldOrFirst(String key, String kind) {
      final direct = json[key]?.toString()?.trim();
      if (direct != null && direct.isNotEmpty) return direct;
      return firstArt(kind);
    }

    return WorkDetail(
      id: asInt(json['id']),
      kind: json['kind']?.toString() ?? 'movie',
      originalTitle: json['originalTitle']?.toString() ?? '',
      originalLanguage: json['originalLanguage']?.toString(),
      year: asIntOrNull(json['year']),
      premiereDate: json['premiereDate']?.toString(),
      runtimeMinutes: asIntOrNull(json['runtimeMinutes']),
      status: json['status']?.toString(),
      homepage: json['homepage']?.toString(),
      popularity: asDouble(json['popularity']),
      budget: asIntOrNull(json['budget']),
      revenue: asIntOrNull(json['revenue']),
      adult: asBoolOrNull(json['adult']),
      showType: json['showType']?.toString(),
      inProduction: asBoolOrNull(json['inProduction']),
      lastAirDate: json['lastAirDate']?.toString(),
      numberOfSeasons: asIntOrNull(json['numberOfSeasons']),
      numberOfEpisodes: asIntOrNull(json['numberOfEpisodes']),
      collectionExternalId: json['collectionExternalId']?.toString(),
      collectionName: json['collectionName']?.toString(),
      awards: json['awards']?.toString(),
      sourceProvider: json['sourceProvider']?.toString(),
      translations: jsonMaps(json['translations'])
          .map(WorkTranslation.fromJson)
          .toList(),
      externalIds: jsonMaps(json['externalIds'])
          .map(WorkExternalId.fromJson)
          .where((item) => item.externalId.isNotEmpty)
          .toList(),
      ratings: jsonMaps(json['ratings']).map(WorkRating.fromJson).toList(),
      artworks: arts
          .map(WorkArtwork.fromJson)
          .where((item) => item.remoteUrl.isNotEmpty)
          .toList(),
      genres: jsonMaps(json['genres'])
          .map((item) => item['name']?.toString() ?? '')
          .where((name) => name.isNotEmpty)
          .toList(),
      credits: jsonMaps(json['credits']).map(WorkCredit.fromJson).toList(),
      people: jsonMaps(json['people'])
          .map(WorkPerson.fromJson)
          .where((item) => item.name.isNotEmpty)
          .toList(),
      companies: jsonMaps(json['companies'])
          .map(WorkCompany.fromJson)
          .where((item) => item.name.isNotEmpty)
          .toList(),
      countries: jsonMaps(json['countries'])
          .map(WorkCountry.fromJson)
          .where(
            (item) => item.code.isNotEmpty || (item.name?.isNotEmpty ?? false),
          )
          .toList(),
      spokenLanguages: jsonMaps(json['spokenLanguages'])
          .map(WorkLanguage.fromJson)
          .where(
            (item) => item.code.isNotEmpty || (item.name?.isNotEmpty ?? false),
          )
          .toList(),
      keywords: jsonMaps(json['keywords'])
          .map(WorkKeyword.fromJson)
          .where((item) => item.name.isNotEmpty)
          .toList(),
      videos: jsonMaps(json['videos']).map(WorkVideo.fromJson).toList(),
      seasons: jsonMaps(json['seasons']).map(SeasonCard.fromJson).toList(),
      files: jsonMaps(json['libraryFiles'])
          .map(LibraryFileBrief.fromJson)
          .toList(),
      posterUrl: fieldOrFirst('posterUrl', 'poster'),
      backdropUrl: fieldOrFirst('backdropUrl', 'backdrop'),
      contentRatings: jsonMaps(json['contentRatings'])
          .map(ContentRating.fromJson)
          .where(
            (item) => item.countryCode.isNotEmpty && item.rating.isNotEmpty,
          )
          .toList(),
    );
  }
}

class EpisodeRow {
  const EpisodeRow({
    required this.id,
    required this.number,
    required this.absoluteNumber,
    required this.title,
    required this.overview,
    required this.airDate,
    required this.runtimeMinutes,
    required this.voteAverage,
    required this.voteCount,
    required this.stillUrl,
    required this.artworks,
    required this.files,
  });

  final int id;
  final int number;
  final int? absoluteNumber;
  final String? title;
  final String? overview;
  final String? airDate;
  final int? runtimeMinutes;
  final double? voteAverage;
  final int? voteCount;
  final String? stillUrl;
  final List<WorkArtwork> artworks;
  final List<LibraryFileBrief> files;

  String get heading {
    final name = title?.trim();
    if (name == null || name.isEmpty)
      return folioTranslate('common.episodeN', {'n': number});
    return '$number. $name';
  }

  List<({String kind, List<WorkArtwork> items})> get artworksByKind {
    final grouped = <String, List<WorkArtwork>>{};
    for (final art in artworks) {
      if (art.remoteUrl.isEmpty) continue;
      grouped.putIfAbsent(art.kind, () => []).add(art);
    }
    return [
      for (final entry in grouped.entries)
        (kind: entry.key, items: entry.value),
    ];
  }

  factory EpisodeRow.fromJson(Map<String, dynamic> json) {
    final arts = jsonMaps(json['artworks'])
        .map(WorkArtwork.fromJson)
        .where((item) => item.remoteUrl.isNotEmpty)
        .toList();
    final direct = json['stillUrl']?.toString()?.trim();
    String? still = (direct != null && direct.isNotEmpty) ? direct : null;
    if (still == null) {
      for (final art in arts) {
        if (art.kind == 'still') {
          still = art.remoteUrl;
          break;
        }
      }
      still ??= arts
          .where((art) => art.kind == 'poster')
          .map((art) => art.remoteUrl)
          .firstOrNull;
      still ??= arts.isEmpty ? null : arts.first.remoteUrl;
    }
    return EpisodeRow(
      id: asInt(json['id']),
      number: asInt(json['episodeNumber']),
      absoluteNumber: asIntOrNull(json['absoluteNumber']),
      title: json['title']?.toString(),
      overview: json['overview']?.toString(),
      airDate: json['airDate']?.toString(),
      runtimeMinutes: asIntOrNull(json['runtimeMinutes']),
      voteAverage: asDouble(json['voteAverage']),
      voteCount: asIntOrNull(json['voteCount']),
      stillUrl: still,
      artworks: arts,
      files: jsonMaps(json['files']).map(LibraryFileBrief.fromJson).toList(),
    );
  }
}

class EpisodeDetail {
  const EpisodeDetail({
    required this.workId,
    required this.workTitle,
    required this.seasonNumber,
    required this.seasonName,
    required this.episode,
    required this.productionCode,
    required this.credits,
    required this.externalIds,
    required this.videos,
  });

  final int workId;
  final String workTitle;
  final int seasonNumber;
  final String? seasonName;
  final EpisodeRow episode;
  final String? productionCode;
  final List<WorkCredit> credits;
  final List<WorkExternalId> externalIds;
  final List<WorkVideo> videos;

  List<WorkCredit> get cast {
    final rows = credits.where((item) => item.isCast).toList();
    rows.sort((a, b) => a.order.compareTo(b.order));
    return rows;
  }

  List<WorkCredit> get crew {
    final rows = credits.where((item) => !item.isCast).toList();
    rows.sort((a, b) => a.order.compareTo(b.order));
    return rows;
  }

  String get seasonHeading {
    final base = folioTranslate('common.seasonN', {'n': seasonNumber});
    final name = seasonName?.trim();
    if (name == null ||
        name.isEmpty ||
        name == base ||
        RegExp(r'^season\s*\d+$', caseSensitive: false).hasMatch(name)) {
      return base;
    }
    return '$base $name';
  }

  factory EpisodeDetail.fromJson(Map<String, dynamic> json) {
    final zh = json['workTitle']?.toString().trim();
    return EpisodeDetail(
      workId: asInt(json['workId']),
      workTitle: (zh != null && zh.isNotEmpty)
          ? zh
          : (json['originalTitle']?.toString() ?? ''),
      seasonNumber: asInt(json['seasonNumber']),
      seasonName: json['seasonName']?.toString(),
      episode: EpisodeRow.fromJson(
        Map<String, dynamic>.from(json['episode'] as Map),
      ),
      productionCode: json['productionCode']?.toString(),
      credits: jsonMaps(json['credits'])
          .map(WorkCredit.fromJson)
          .where((item) => item.name.isNotEmpty)
          .toList(),
      externalIds: jsonMaps(json['externalIds'])
          .map(WorkExternalId.fromJson)
          .where((item) => item.externalId.isNotEmpty)
          .toList(),
      videos: jsonMaps(json['videos']).map(WorkVideo.fromJson).toList(),
    );
  }
}

class SeasonDetail {
  const SeasonDetail({
    required this.workTitle,
    required this.originalTitle,
    required this.seasonNumber,
    required this.name,
    required this.overview,
    required this.posterUrl,
    required this.localEpisodeCount,
    required this.episodeCount,
    required this.airDate,
    required this.episodes,
    required this.seriesTmdbId,
    required this.credits,
    required this.externalIds,
    required this.videos,
    required this.posters,
  });

  final String workTitle;
  final String originalTitle;
  final int seasonNumber;
  final String? name;
  final String? overview;
  final String? posterUrl;
  final int localEpisodeCount;
  final int? episodeCount;
  final String? airDate;
  final List<EpisodeRow> episodes;
  final String? seriesTmdbId;
  final List<WorkCredit> credits;
  final List<WorkExternalId> externalIds;
  final List<WorkVideo> videos;
  final List<WorkArtwork> posters;

  String get heading => SeasonCard(
    seasonNumber: seasonNumber,
    name: name,
    localEpisodeCount: localEpisodeCount,
    episodeCount: episodeCount,
    airDate: airDate,
    posterUrl: posterUrl,
  ).heading;

  String? get backdropUrl {
    for (final episode in episodes) {
      final still = episode.stillUrl?.trim();
      if (still != null && still.isNotEmpty) return still;
    }
    return posterUrl;
  }

  bool get backdropIsStill =>
      episodes.any((episode) => episode.stillUrl?.trim().isNotEmpty == true);

  String? get airedSpan {
    final dates = [
      for (final episode in episodes)
        if (episode.airDate?.trim().isNotEmpty == true) episode.airDate!.trim(),
    ]..sort();
    if (dates.isEmpty) {
      final single = airDate?.trim();
      return single == null || single.isEmpty ? null : single;
    }
    if (dates.first == dates.last) return dates.first;
    return '${dates.first} – ${dates.last}';
  }

  String? get runtimeLabel {
    final minutes = episodes.fold<int>(
      0,
      (sum, episode) => sum + (episode.runtimeMinutes ?? 0),
    );
    if (minutes <= 0) return null;
    final hours = minutes ~/ 60;
    final rest = minutes % 60;
    if (hours <= 0) return folioTranslate('common.minutesOnly', {'m': rest});
    if (rest == 0) return folioTranslate('common.hoursOnly', {'h': hours});
    return folioTranslate('common.hoursMinutes', {'n': hours, 'm': rest});
  }

  String? get averageScore {
    final scores = [
      for (final episode in episodes)
        if (episode.voteAverage != null && episode.voteAverage! > 0)
          episode.voteAverage!,
    ];
    if (scores.isEmpty) return null;
    final average = scores.reduce((sum, score) => sum + score) / scores.length;
    return average.toStringAsFixed(1);
  }

  List<WorkCredit> get cast {
    final rows = credits.where((item) => item.isCast).toList();
    rows.sort((a, b) => a.order.compareTo(b.order));
    return rows;
  }

  List<WorkCredit> get crew {
    final rows = credits.where((item) => !item.isCast).toList();
    rows.sort((a, b) => a.order.compareTo(b.order));
    return rows;
  }

  factory SeasonDetail.fromJson(Map<String, dynamic> json) {
    final season = Map<String, dynamic>.from(json['season'] as Map);
    final card = SeasonCard.fromJson(season);
    final zh = json['workTitle']?.toString();
    final original = json['originalTitle']?.toString() ?? '';
    final arts = jsonMaps(season['artworks'])
        .map(WorkArtwork.fromJson)
        .where((item) => item.remoteUrl.isNotEmpty)
        .toList();
    return SeasonDetail(
      workTitle: (zh != null && zh.isNotEmpty) ? zh : original,
      originalTitle: original,
      seasonNumber: card.seasonNumber,
      name: card.name,
      overview: season['overview']?.toString(),
      posterUrl: card.posterUrl,
      localEpisodeCount: card.localEpisodeCount,
      episodeCount: card.episodeCount,
      airDate: card.airDate,
      episodes: jsonMaps(season['episodes']).map(EpisodeRow.fromJson).toList(),
      seriesTmdbId: json['seriesTmdbId']?.toString(),
      credits: jsonMaps(json['credits'])
          .map(WorkCredit.fromJson)
          .where((item) => item.name.isNotEmpty)
          .toList(),
      externalIds: jsonMaps(json['externalIds'])
          .map(WorkExternalId.fromJson)
          .where((item) => item.externalId.isNotEmpty)
          .toList(),
      videos: jsonMaps(json['videos']).map(WorkVideo.fromJson).toList(),
      posters: [
        for (final art in arts)
          if (art.kind == 'poster') art,
      ],
    );
  }
}

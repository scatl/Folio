import 'package:folio/i18n/folio_i18n.dart';

String providerTitle(String provider) {
  switch (provider) {
    case 'tmdb':
      return 'TMDB';
    case 'tvdb':
      return 'TVDB';
    case 'imdb':
      return 'IMDb';
    case 'rottentomatoes':
      return folioTranslate('meta.rating.rottenTomatoes');
    case 'rt_audience':
      return folioTranslate('meta.rating.audience');
    case 'metacritic':
      return 'Metacritic';
    case 'wikidata':
      return 'Wikidata';
    case 'facebook':
      return 'Facebook';
    case 'instagram':
      return 'Instagram';
    case 'twitter':
      return 'X';
    case 'tvrage':
      return 'TVRage';
    case 'freebase':
      return 'Freebase';
    default:
      return provider.toUpperCase();
  }
}

String? providerLogoAsset(String provider) {
  switch (provider) {
    case 'imdb':
      return 'assets/providers/imdb.svg';
    case 'tmdb':
      return 'assets/providers/tmdb.svg';
    case 'tvdb':
      return 'assets/providers/tvdb.png';
    case 'rottentomatoes':
      return 'assets/providers/rt.svg';
    case 'rt_audience':
      return 'assets/providers/rt-audience.svg';
    case 'metacritic':
      return 'assets/providers/metacritic.svg';
    case 'wikidata':
      return 'assets/providers/wikidata.svg';
    case 'facebook':
      return 'assets/providers/facebook.svg';
    case 'instagram':
      return 'assets/providers/instagram.svg';
    case 'twitter':
      return 'assets/providers/twitter.svg';
    case 'freebase':
      return 'assets/providers/freebase.svg';
    default:
      return null;
  }
}

String artworkKindLabel(String kind) {
  switch (kind) {
    case 'poster':
      return folioTranslate('meta.media.poster');
    case 'backdrop':
      return folioTranslate('meta.media.backdrop');
    case 'still':
      return folioTranslate('meta.media.still');
    case 'logo':
      return 'Logo';
    case 'collection_poster':
      return folioTranslate('meta.media.seriesPoster');
    case 'collection_backdrop':
      return folioTranslate('meta.media.seriesBackdrop');
    default:
      return kind;
  }
}

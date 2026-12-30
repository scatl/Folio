import 'package:folio/api/entity/json_decode.dart';
import 'package:folio/api/entity/provider.dart';
import 'package:folio/i18n/folio_i18n.dart';

class WorkRating {
  const WorkRating({
    required this.provider,
    required this.value,
    required this.votes,
    required this.scale,
  });

  final String provider;
  final double value;
  final int? votes;
  final double scale;

  String get label {
    switch (provider) {
      case 'imdb':
        return 'IMDb';
      case 'tmdb':
        return 'TMDB';
      case 'tvdb':
        return 'TVDB';
      case 'rottentomatoes':
        return folioTranslate('meta.rating.rottenTomatoes');
      case 'rt_audience':
        return folioTranslate('meta.rating.audience');
      case 'metacritic':
        return 'MC';
      default:
        return provider.toUpperCase();
    }
  }

  String get text {
    if (provider == 'rottentomatoes' ||
        provider == 'rt_audience' ||
        scale == 100) {
      return '${value.round()}';
    }
    return value.toStringAsFixed(1);
  }

  String get display =>
      provider == 'rottentomatoes' || provider == 'rt_audience'
      ? '$text%'
      : text;

  String? get kindLabel {
    if (provider == 'rottentomatoes')
      return folioTranslate('meta.rating.critics');
    if (provider == 'rt_audience')
      return folioTranslate('meta.rating.audience');
    return null;
  }

  String get votesLabel {
    final count = votes;
    if (count == null) return '';
    final digits = count.toString();
    final grouped = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) grouped.write(',');
      grouped.write(digits[i]);
    }
    return folioTranslate('meta.rating.votes', {'n': grouped});
  }

  String? get logoAsset => providerLogoAsset(provider);

  factory WorkRating.fromJson(Map<String, dynamic> json) {
    return WorkRating(
      provider: json['provider']?.toString() ?? '',
      value: asDouble(json['value']) ?? 0,
      votes: asIntOrNull(json['votes']),
      scale: asDouble(json['scale']) ?? 10,
    );
  }
}

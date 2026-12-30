import 'package:folio/i18n/folio_i18n.dart';

class ContentRating {
  const ContentRating({required this.countryCode, required this.rating});

  final String countryCode;
  final String rating;

  factory ContentRating.fromJson(Map<String, dynamic> json) {
    return ContentRating(
      countryCode: json['countryCode']?.toString() ?? '',
      rating: json['rating']?.toString() ?? '',
    );
  }
}

const _contentRatingOrder = [
  'CN',
  'HK',
  'TW',
  'MO',
  'US',
  'GB',
  'JP',
  'KR',
  'DE',
  'FR',
  'CA',
  'AU',
];

const _contentRatingCountryCodes = {
  'CN',
  'HK',
  'TW',
  'MO',
  'US',
  'GB',
  'JP',
  'KR',
  'DE',
  'FR',
  'CA',
  'AU',
  'RU',
  'IN',
  'BR',
  'IT',
  'ES',
  'NL',
  'SE',
  'NO',
  'DK',
  'FI',
  'PL',
  'NZ',
  'SG',
  'TH',
  'MX',
  'AR',
  'IE',
  'CH',
  'AT',
  'BE',
  'PT',
  'CZ',
  'GR',
  'HU',
  'MY',
  'RO',
  'TR',
  'PH',
  'ID',
  'ZA',
  'IL',
  'UA',
  'CL',
  'CO',
  'SK',
  'HR',
  'BG',
  'IS',
  'LU',
};

String _regionKey(String code) {
  final key = code.trim().toUpperCase().replaceAll(RegExp(r'[\s._-]'), '');
  switch (key) {
    case 'HK':
    case 'HKG':
    case 'HONGKONG':
      return 'HK';
    case 'MO':
    case 'MAC':
    case 'MACAO':
    case 'MACAU':
      return 'MO';
    case 'TW':
    case 'TWN':
    case 'TAIWAN':
      return 'TW';
    default:
      return key;
  }
}

int _contentRatingRank(String code) {
  final index = _contentRatingOrder.indexOf(_regionKey(code));
  return index < 0 ? _contentRatingOrder.length : index;
}

List<ContentRating> sortedContentRatings(List<ContentRating> rows) {
  final copy = [
    for (final row in rows)
      if (row.countryCode.trim().isNotEmpty && row.rating.trim().isNotEmpty)
        row,
  ];
  copy.sort((a, b) {
    final rank = _contentRatingRank(a.countryCode)
        .compareTo(_contentRatingRank(b.countryCode));
    if (rank != 0) return rank;
    return a.countryCode.toUpperCase().compareTo(b.countryCode.toUpperCase());
  });
  return copy;
}

String contentRatingCountry(String code) {
  final key = _regionKey(code);
  if (_contentRatingCountryCodes.contains(key) || key.length == 2) {
    final translated = folioTranslate('geo.$key');
    if (translated != 'geo.$key') return translated;
  }
  return key;
}

String contentRatingFlagCode(String code) {
  switch (_regionKey(code)) {
    case 'HK':
    case 'MO':
    case 'TW':
      return 'cn';
  }
  final key = code.trim().toLowerCase();
  return key.length == 2 ? key : '';
}

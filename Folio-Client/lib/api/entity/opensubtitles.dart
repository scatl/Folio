import 'package:folio/api/entity/json_decode.dart';

class OpenSubtitlesSearchHit {
  const OpenSubtitlesSearchHit({
    required this.fileId,
    this.language,
    this.title,
    this.releaseName,
    required this.downloadCount,
    required this.hearingImpaired,
    this.fileName,
  });

  final int fileId;
  final String? language;
  final String? title;
  final String? releaseName;
  final int downloadCount;
  final bool hearingImpaired;
  final String? fileName;

  String get displayTitle {
    final release = releaseName?.trim();
    if (release != null && release.isNotEmpty) return release;
    final name = title?.trim();
    if (name != null && name.isNotEmpty) return name;
    final file = fileName?.trim();
    if (file != null && file.isNotEmpty) return file;
    return '$fileId';
  }

  factory OpenSubtitlesSearchHit.fromJson(Map<String, dynamic> json) {
    return OpenSubtitlesSearchHit(
      fileId: asInt(json['fileId']),
      language: json['language']?.toString(),
      title: json['title']?.toString(),
      releaseName: json['releaseName']?.toString(),
      downloadCount: asIntOrNull(json['downloadCount']) ?? 0,
      hearingImpaired: asBool(json['hearingImpaired']),
      fileName: json['fileName']?.toString(),
    );
  }
}

class OpenSubtitlesSearch {
  const OpenSubtitlesSearch({required this.language, required this.items});

  final String language;
  final List<OpenSubtitlesSearchHit> items;

  factory OpenSubtitlesSearch.fromJson(Map<String, dynamic> json) {
    return OpenSubtitlesSearch(
      language: json['language']?.toString() ?? '',
      items: (json['items'] as List? ?? const [])
          .whereType<Map>()
          .map((item) => OpenSubtitlesSearchHit.fromJson(Map<String, dynamic>.from(item)))
          .toList(),
    );
  }
}

class OpenSubtitlesDownload {
  const OpenSubtitlesDownload({required this.loginRequired, this.name});

  final bool loginRequired;
  final String? name;

  factory OpenSubtitlesDownload.fromJson(Map<String, dynamic> json) {
    return OpenSubtitlesDownload(
      loginRequired: asBool(json['loginRequired']),
      name: json['name']?.toString(),
    );
  }
}

class OpenSubtitlesSession {
  const OpenSubtitlesSession({required this.loggedIn, this.username});

  final bool loggedIn;
  final String? username;

  factory OpenSubtitlesSession.fromJson(Map<String, dynamic> json) {
    return OpenSubtitlesSession(
      loggedIn: asBool(json['loggedIn']),
      username: json['username']?.toString(),
    );
  }
}

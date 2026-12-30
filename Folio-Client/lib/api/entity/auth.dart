import 'package:folio/api/entity/json_decode.dart';

class ServerIdentity {
  const ServerIdentity({required this.serverId});

  final String serverId;

  factory ServerIdentity.fromJson(Map<String, dynamic> json) {
    return ServerIdentity(serverId: json['serverId']?.toString() ?? '');
  }
}

class LocalEndpoint {
  const LocalEndpoint({
    required this.name,
    required this.address,
    required this.url,
  });

  final String name;
  final String address;
  final String url;

  factory LocalEndpoint.fromJson(Map<String, dynamic> json) {
    return LocalEndpoint(
      name: json['name']?.toString() ?? '',
      address: json['address']?.toString() ?? '',
      url: json['url']?.toString() ?? '',
    );
  }
}

class ServerConnections {
  const ServerConnections({
    required this.serverId,
    required this.local,
    required this.remoteUrl,
  });

  final String serverId;
  final List<LocalEndpoint> local;
  final String? remoteUrl;

  factory ServerConnections.fromJson(Map<String, dynamic> json) {
    return ServerConnections(
      serverId: json['serverId']?.toString() ?? '',
      local: jsonMaps(json['local']).map(LocalEndpoint.fromJson).toList(),
      remoteUrl: json['remoteUrl']?.toString(),
    );
  }
}

class LibraryPermission {
  const LibraryPermission({required this.libraryId, required this.access});

  final int libraryId;
  final String access;

  bool get canWrite => access == 'WRITE';

  factory LibraryPermission.fromJson(Map<String, dynamic> json) {
    return LibraryPermission(
      libraryId: asInt(json['libraryId']),
      access: json['access']?.toString() ?? 'READ',
    );
  }

  Map<String, dynamic> toJson() => {'libraryId': libraryId, 'access': access};
}

class UserImageSizes {
  const UserImageSizes({
    required this.poster,
    required this.backdrop,
    required this.still,
    required this.profile,
    required this.logo,
  });

  final String poster;
  final String backdrop;
  final String still;
  final String profile;
  final String logo;

  factory UserImageSizes.fromJson(Map<String, dynamic> json) {
    return UserImageSizes(
      poster: json['poster']?.toString() ?? 'original',
      backdrop: json['backdrop']?.toString() ?? 'original',
      still: json['still']?.toString() ?? 'original',
      profile: json['profile']?.toString() ?? 'original',
      logo: json['logo']?.toString() ?? 'original',
    );
  }

  Map<String, dynamic> toJson() => {
    'poster': poster,
    'backdrop': backdrop,
    'still': still,
    'profile': profile,
    'logo': logo,
  };
}

class AuthUser {
  const AuthUser({
    required this.id,
    required this.username,
    required this.role,
    required this.disabled,
    this.libraries = const [],
    this.scrapeLanguage,
    this.uiLocale,
    this.adultContent = 'blur',
  });

  final int id;
  final String username;
  final String role;
  final bool disabled;
  final List<LibraryPermission> libraries;
  final String? scrapeLanguage;
  final String? uiLocale;
  final String adultContent;

  bool get isAdmin => role == 'ADMIN';

  bool get hasWriteLibrary => isAdmin || libraries.any((item) => item.canWrite);

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    final librariesRaw = json['libraries'];
    return AuthUser(
      id: asInt(json['id']),
      username: json['username']?.toString() ?? '',
      role: json['role']?.toString() ?? 'USER',
      disabled: asBool(json['disabled']),
      scrapeLanguage: json['scrapeLanguage']?.toString(),
      uiLocale: json['uiLocale']?.toString(),
      adultContent: _normalizeAdultContent(json['adultContent']?.toString()),
      libraries: librariesRaw is List
          ? librariesRaw
                .whereType<Map>()
                .map(
                  (item) => LibraryPermission.fromJson(
                    Map<String, dynamic>.from(item),
                  ),
                )
                .toList()
          : const [],
    );
  }
}

String _normalizeAdultContent(String? raw) {
  final value = raw?.trim().toLowerCase() ?? '';
  if (value == 'blur' || value == 'hide' || value == 'show') return value;
  return 'blur';
}

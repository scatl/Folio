import 'package:folio/api/entity/json_decode.dart';

const libraryIcons = <String>{
  'movie',
  'series',
  'folder',
  'star',
  'disc',
  'play',
};

String normalizeLibraryIcon(String? raw) {
  final value = raw?.trim().toLowerCase() ?? '';
  return libraryIcons.contains(value) ? value : 'movie';
}

class MediaLibrary {
  const MediaLibrary({
    required this.id,
    required this.name,
    required this.rootPaths,
    required this.workCount,
    this.icon = 'movie',
    this.hasMovies = false,
    this.hasSeries = false,
    this.access = 'READ',
  });

  final int id;
  final String name;
  final String icon;
  final List<String> rootPaths;
  final int? workCount;
  final bool hasMovies;
  final bool hasSeries;
  final String access;

  bool get canWrite => access == 'WRITE';

  bool get isSeriesIcon => icon == 'series';

  bool get isMixed => hasMovies && hasSeries;

  factory MediaLibrary.fromJson(Map<String, dynamic> json) {
    final rootsRaw = json['rootPaths'];
    final roots = rootsRaw is List
        ? rootsRaw
              .map((item) => item?.toString() ?? '')
              .where((item) => item.isNotEmpty)
              .toList()
        : <String>[
            if ((json['rootPath']?.toString() ?? '').isNotEmpty)
              json['rootPath'].toString(),
          ];
    return MediaLibrary(
      id: asInt(json['id']),
      name: json['name']?.toString() ?? '',
      icon: normalizeLibraryIcon(json['icon']?.toString()),
      rootPaths: roots,
      workCount: asIntOrNull(json['workCount']),
      hasMovies: json['hasMovies'] == true,
      hasSeries: json['hasSeries'] == true,
      access: json['access']?.toString() ?? 'READ',
    );
  }

  MediaLibrary withWorkCount(int count) => MediaLibrary(
    id: id,
    name: name,
    icon: icon,
    rootPaths: rootPaths,
    workCount: count,
    hasMovies: hasMovies,
    hasSeries: hasSeries,
    access: access,
  );

  MediaLibrary copyWith({
    String? name,
    String? icon,
    List<String>? rootPaths,
    int? workCount,
    bool? hasMovies,
    bool? hasSeries,
    String? access,
  }) => MediaLibrary(
    id: id,
    name: name ?? this.name,
    icon: icon ?? this.icon,
    rootPaths: rootPaths ?? this.rootPaths,
    workCount: workCount ?? this.workCount,
    hasMovies: hasMovies ?? this.hasMovies,
    hasSeries: hasSeries ?? this.hasSeries,
    access: access ?? this.access,
  );
}

class BrowseEntry {
  const BrowseEntry({required this.name, required this.path});

  final String name;
  final String path;

  factory BrowseEntry.fromJson(Map<String, dynamic> json) {
    return BrowseEntry(
      name: json['name']?.toString() ?? '',
      path: json['path']?.toString() ?? '',
    );
  }
}

class BrowseResult {
  const BrowseResult({
    required this.path,
    required this.parent,
    required this.directories,
  });

  final String path;
  final String? parent;
  final List<BrowseEntry> directories;

  factory BrowseResult.fromJson(Map<String, dynamic> json) {
    final dirs = json['directories'];
    return BrowseResult(
      path: json['path']?.toString() ?? '',
      parent: json['parent']?.toString(),
      directories: dirs is List
          ? dirs
                .whereType<Map>()
                .map(
                  (item) =>
                      BrowseEntry.fromJson(Map<String, dynamic>.from(item)),
                )
                .toList()
          : const [],
    );
  }
}

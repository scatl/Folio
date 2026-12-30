import 'package:folio/api/entity/json_decode.dart';
import 'package:folio/api/entity/library.dart';
import 'package:folio/api/entity/playback.dart';
import 'package:folio/api/entity/playlist.dart';
import 'package:folio/api/entity/watchlist.dart';
import 'package:folio/api/entity/work_card.dart';

class HomeSetup {
  const HomeSetup({required this.tmdbConfigured});

  final bool tmdbConfigured;

  factory HomeSetup.fromJson(Map<String, dynamic> json) {
    return HomeSetup(tmdbConfigured: asBool(json['tmdbConfigured']));
  }
}

class HomeView {
  const HomeView({
    required this.libraries,
    required this.recent,
    required this.continueWatching,
    required this.watchlist,
    required this.playlists,
    required this.setup,
  });

  final List<MediaLibrary>? libraries;
  final PageResult<WorkCard>? recent;
  final List<ContinueWatchItem>? continueWatching;
  final List<WatchlistItem>? watchlist;
  final List<PlaylistSummary>? playlists;
  final HomeSetup? setup;

  factory HomeView.fromJson(Map<String, dynamic> json) {
    final librariesRaw = json['libraries'];
    final recentRaw = json['recent'];
    final continueRaw = json['continueWatching'];
    final watchRaw = json['watchlist'];
    final playlistRaw = json['playlists'];
    final setupRaw = json['setup'];
    return HomeView(
      libraries: librariesRaw is List
          ? librariesRaw
                .whereType<Map>()
                .map(
                  (item) =>
                      MediaLibrary.fromJson(Map<String, dynamic>.from(item)),
                )
                .toList()
          : null,
      recent: recentRaw is Map
          ? PageResult.fromJson(
              Map<String, dynamic>.from(recentRaw),
              WorkCard.fromJson,
            )
          : null,
      continueWatching: continueRaw is List
          ? continueRaw
                .whereType<Map>()
                .map(
                  (item) => ContinueWatchItem.fromJson(
                    Map<String, dynamic>.from(item),
                  ),
                )
                .toList()
          : null,
      watchlist: watchRaw is List
          ? watchRaw
                .whereType<Map>()
                .map(
                  (item) =>
                      WatchlistItem.fromJson(Map<String, dynamic>.from(item)),
                )
                .toList()
          : null,
      playlists: playlistRaw is List
          ? playlistRaw
                .whereType<Map>()
                .map(
                  (item) =>
                      PlaylistSummary.fromJson(Map<String, dynamic>.from(item)),
                )
                .toList()
          : null,
      setup: setupRaw is Map
          ? HomeSetup.fromJson(Map<String, dynamic>.from(setupRaw))
          : null,
    );
  }
}

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:folio/api/api_path.dart';
import 'package:folio/api/entity/models.dart';
import 'package:folio/i18n/folio_i18n.dart';
import 'package:folio/play/play_continue.dart';
import 'package:folio/play/play_library.dart';
import 'package:folio/router/router_path.dart';
import 'package:folio/http/api_client.dart';
import 'package:folio/session/session_view_model.dart';
import 'package:folio/theme/folio_theme.dart';
import 'package:folio/tv/tv_focus.dart';
import 'package:folio/tv/tv_mode.dart';
import 'package:folio/tv/tv_settings_pane.dart';
import 'package:folio/wall/browse_filter.dart';
import 'package:folio/wall/wall_page_ui_state.dart';
import 'package:folio/wall/wall_page_view_model.dart';
import 'package:folio/widget/folio_widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class TvHomePage extends ConsumerStatefulWidget {
  const TvHomePage({super.key});

  @override
  ConsumerState<TvHomePage> createState() => _TvHomePageState();
}

class _TvHomePageState extends ConsumerState<TvHomePage> {
  int? _libraryId;
  var _searching = false;
  var _settings = false;
  List<FacetOption> _genres = const [];
  String? _collectionId;
  List<WorkCard> _collectionWorks = const [];
  var _collectionLoading = false;
  int? _playlistId;
  PlaylistDetail? _playlist;
  var _playlistLoading = false;
  String? _playlistError;
  late final TextEditingController _search;
  late final ScrollController _searchScroll;
  late final ScrollController _libraryScroll;

  @override
  void initState() {
    super.initState();
    _search = TextEditingController();
    _searchScroll = ScrollController()..addListener(_onSearchScroll);
    _libraryScroll = ScrollController()..addListener(_onLibraryScroll);
  }

  @override
  void dispose() {
    _libraryScroll.dispose();
    _searchScroll.dispose();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(folioI18nProvider);
    final ui = ref.watch(wallPageProvider);
    final inset = tvOverscan(context);
    return FolioBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Padding(
          padding: inset,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _rail(ui),
              const SizedBox(width: 12),
              Expanded(
                child: _settings
                    ? const TvSettingsPane()
                    : _searching
                        ? _searchBody(ui)
                        : _playlistId != null
                            ? _playlistBody()
                            : _libraryId == null
                                ? _homeBody(ui)
                                : _libraryBody(ui),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _rail(WallPageUiState ui) {
    return SizedBox(
      width: 60,
      child: Column(
        children: [
          TvNavButton(
            label: folioT(context, 'tv.home'),
            icon: Icons.home_rounded,
            selected: !_searching && !_settings && _libraryId == null && _playlistId == null,
            autofocus: ui.continueWatching.isEmpty && ui.recent.isEmpty,
            onPressed: _goHome,
            onLongPress: () => toggleForceTvUi(context, ref),
          ),
          const SizedBox(height: 10),
          TvNavButton(
            label: folioT(context, 'tv.search'),
            icon: Icons.search_rounded,
            selected: _searching && !_settings,
            onPressed: _openSearch,
          ),
          const SizedBox(height: 10),
          Expanded(
            child: ListView.separated(
              itemCount: ui.libraries.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final library = ui.libraries[index];
                return TvNavButton(
                  label: library.name,
                  icon: library.isSeriesIcon ? Icons.tv_rounded : Icons.movie_rounded,
                  selected: !_searching && !_settings && _libraryId == library.id,
                  onPressed: () => _openLibrary(library.id),
                );
              },
            ),
          ),
          const SizedBox(height: 10),
          TvNavButton(
            label: folioT(context, 'settings.title'),
            icon: Icons.tune_rounded,
            selected: _settings,
            onPressed: _openSettings,
          ),
          const SizedBox(height: 10),
          TvNavButton(
            label: folioT(context, 'tv.signOut'),
            icon: Icons.logout_rounded,
            selected: false,
            onPressed: () => ref.read(sessionProvider.notifier).signOut(),
          ),
        ],
      ),
    );
  }

  Widget _homeBody(WallPageUiState ui) {
    if (ui.loading && ui.continueWatching.isEmpty && ui.recent.isEmpty) {
      return const Center(child: FolioLoading());
    }
    if (ui.error != null && ui.continueWatching.isEmpty && ui.recent.isEmpty) {
      return _message(ui.error!);
    }
    if (ui.continueWatching.isEmpty && ui.recent.isEmpty && ui.watchlist.isEmpty && ui.playlists.isEmpty) {
      return _message(folioT(context, 'tv.emptyHome'));
    }
    return CustomScrollView(
      clipBehavior: Clip.none,
      slivers: [
        if (ui.continueWatching.isNotEmpty)
          SliverToBoxAdapter(
            child: _row(
              title: folioT(context, 'wall.continueWatching'),
              child: SizedBox(
                height: 258,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  clipBehavior: Clip.none,
                  padding: const EdgeInsets.fromLTRB(4, 10, 4, 10),
                  itemCount: ui.continueWatching.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (context, index) {
                    final item = ui.continueWatching[index];
                    return TvFocus(
                      autofocus: index == 0,
                      onPressed: () => playContinueItem(context, ref, item),
                      child: _ContinueCard(item: item),
                    );
                  },
                ),
              ),
            ),
          ),
        if (ui.playlists.isNotEmpty)
          SliverToBoxAdapter(
            child: _row(
              title: folioT(context, 'playlist.title'),
              child: SizedBox(
                height: 220,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  clipBehavior: Clip.none,
                  padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
                  itemCount: ui.playlists.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (context, index) {
                    final item = ui.playlists[index];
                    return TvFocus(
                      onPressed: () => _openPlaylist(item.id),
                      child: _PlaylistCard(item: item),
                    );
                  },
                ),
              ),
            ),
          ),
        if (ui.recent.isNotEmpty) ...[
          SliverToBoxAdapter(child: _sectionTitle(folioT(context, 'wall.recent'))),
          _workGrid(ui.recent, autofocus: ui.continueWatching.isEmpty),
        ],
        if (ui.watchlist.isNotEmpty) ...[
          SliverToBoxAdapter(child: _sectionTitle(folioT(context, 'wall.wantToWatch'))),
          _watchlistGrid(ui.watchlist),
        ],
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    );
  }

  Widget _libraryBody(WallPageUiState ui) {
    if (ui.loading && ui.items.isEmpty && ui.collections.isEmpty) {
      return const Center(child: FolioLoading());
    }
    if (ui.error != null && ui.items.isEmpty && ui.collections.isEmpty) return _message(ui.error!);
    final empty = ui.items.isEmpty
        ? _message(folioT(context, ui.browse.active ? 'wall.emptyFilter' : 'tv.emptyLibrary'))
        : null;
    final showingCollection = _collectionId != null;
    final collectionEmpty = showingCollection && !_collectionLoading && _collectionWorks.isEmpty
        ? _message(folioT(context, 'work.collectionEmpty'))
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (ui.collections.isNotEmpty) ...[
          _collectionRail(ui),
          const SizedBox(height: 12),
        ],
        if (!showingCollection) ...[
          _libraryFilters(ui),
          const SizedBox(height: 12),
        ],
        Expanded(
          child: showingCollection
              ? (_collectionLoading
                  ? const Center(child: FolioLoading())
                  : collectionEmpty ??
                      GridView.builder(
                        clipBehavior: Clip.none,
                        padding: const EdgeInsets.fromLTRB(4, 8, 4, 24),
                        gridDelegate: _posterGridDelegate,
                        itemCount: _collectionWorks.length,
                        itemBuilder: (context, index) => _workTile(_collectionWorks[index], autofocus: index == 0),
                      ))
              : empty ??
              GridView.builder(
                controller: _libraryScroll,
                clipBehavior: Clip.none,
                padding: const EdgeInsets.fromLTRB(4, 8, 4, 24),
                gridDelegate: _posterGridDelegate,
                itemCount: ui.items.length + (ui.loadingMore ? 1 : 0),
                itemBuilder: (context, index) {
                  if (index >= ui.items.length) return const Center(child: FolioLoading());
                  return _workTile(ui.items[index], autofocus: index == 0);
                },
              ),
        ),
      ],
    );
  }

  Widget _collectionRail(WallPageUiState ui) {
    return SizedBox(
      height: 168,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
        itemCount: ui.collections.length + 1,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          if (index == 0) {
            return _CollectionCard(
              title: folioT(context, 'common.all'),
              posterUrl: null,
              count: ui.total,
              selected: _collectionId == null,
              onPressed: _clearCollection,
            );
          }
          final card = ui.collections[index - 1];
          return _CollectionCard(
            title: card.name,
            posterUrl: card.posterUrl,
            count: card.count,
            selected: _collectionId == card.id,
            onPressed: () => _openCollection(card),
          );
        },
      ),
    );
  }

  Widget _libraryFilters(WallPageUiState ui) {
    final browse = ui.browse;
    final sorts = <(String, String)>[
      ('popularity', folioT(context, 'wall.popularity')),
      ('year', folioT(context, 'common.year')),
      ('rating', folioT(context, 'common.rating')),
      ('added', folioT(context, 'wall.addedAt')),
    ];
    final watches = <(String?, String)>[
      (null, folioT(context, 'common.all')),
      ('unwatched', folioT(context, 'wall.unwatched')),
      ('watching', folioT(context, 'wall.watching')),
      ('watched', folioT(context, 'wall.watched')),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final (id, label) in sorts)
                _FilterChip(
                  label: label,
                  selected: browse.sort == id,
                  onPressed: () => ref.read(wallPageProvider.notifier).applyBrowse(browse.copyWith(sort: id)),
                ),
              for (final (id, label) in watches)
                _FilterChip(
                  label: label,
                  selected: browse.watch == id,
                  onPressed: () => ref.read(wallPageProvider.notifier).applyBrowse(browse.copyWith(watch: id)),
                ),
            ],
          ),
        ),
        if (_genres.isNotEmpty) ...[
          const SizedBox(height: 8),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final genre in _genres)
                  _FilterChip(
                    label: folioLocalize(context, genre.label),
                    selected: browse.genreIds.contains(genre.id),
                    onPressed: () {
                      final next = browse.genreIds.contains(genre.id) ? const <String>[] : [genre.id];
                      ref.read(wallPageProvider.notifier).applyBrowse(browse.copyWith(genreIds: next));
                    },
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  static const _posterGridDelegate = SliverGridDelegateWithMaxCrossAxisExtent(
    maxCrossAxisExtent: 176,
    childAspectRatio: 2 / 3,
    crossAxisSpacing: 16,
    mainAxisSpacing: 18,
  );

  Widget _workGrid(List<WorkCard> works, {required bool autofocus}) {
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 20),
      sliver: SliverGrid(
        gridDelegate: _posterGridDelegate,
        delegate: SliverChildBuilderDelegate(
          (context, index) => _workTile(works[index], autofocus: autofocus && index == 0),
          childCount: works.length,
        ),
      ),
    );
  }

  Widget _watchlistGrid(List<WatchlistItem> items) {
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 20),
      sliver: SliverGrid(
        gridDelegate: _posterGridDelegate,
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final item = items[index];
            return TvFocus(
              onPressed: () => context.push(RouterPath.work(item.workId)),
              child: _TvPosterFace(
                url: item.posterUrl,
                title: item.workTitle,
                adult: item.adult,
                caption: item.subtitle,
              ),
            );
          },
          childCount: items.length,
        ),
      ),
    );
  }

  Widget _workTile(WorkCard work, {required bool autofocus}) {
    return TvFocus(
      autofocus: autofocus,
      onPressed: () => context.push(RouterPath.work(work.id)),
      child: _WorkPoster(work: work),
    );
  }

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(title, style: const TextStyle(color: FolioColors.inkMuted, fontSize: 15, fontWeight: FontWeight.w600)),
    );
  }

  Widget _row({required String title, required Widget child}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(title),
          child,
        ],
      ),
    );
  }

  Widget _message(String text) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Text(text, textAlign: TextAlign.center, style: const TextStyle(color: FolioColors.inkMuted, height: 1.5, fontSize: 16)),
      ),
    );
  }

  void _goHome() {
    if (!_searching && !_settings && _libraryId == null && _playlistId == null) return;
    _search.clear();
    setState(() {
      _libraryId = null;
      _searching = false;
      _settings = false;
      _playlistId = null;
      _playlist = null;
      _playlistError = null;
      _collectionId = null;
      _collectionWorks = const [];
    });
    ref.read(wallPageProvider.notifier).goHome();
  }

  void _openSearch() {
    if (_searching && !_settings && _playlistId == null) return;
    setState(() {
      _libraryId = null;
      _searching = true;
      _settings = false;
      _playlistId = null;
      _playlist = null;
      _collectionId = null;
      _collectionWorks = const [];
    });
    ref.read(wallPageProvider.notifier).openGlobalSearch();
  }

  void _openSettings() {
    if (_settings) return;
    setState(() {
      _settings = true;
      _searching = false;
    });
  }

  void _openLibrary(int id) {
    _search.clear();
    setState(() {
      _libraryId = id;
      _searching = false;
      _settings = false;
      _playlistId = null;
      _playlist = null;
      _collectionId = null;
      _collectionWorks = const [];
      _genres = const [];
    });
    ref.read(wallPageProvider.notifier).selectLibrary(id);
    unawaited(_loadGenres(id));
    if (_libraryScroll.hasClients) _libraryScroll.jumpTo(0);
  }

  Future<void> _loadGenres(int id) async {
    try {
      final facets = await loadWorkFacets(ref.read(apiClientProvider), libraryId: id);
      if (!mounted || _libraryId != id || _searching || _settings) return;
      setState(() => _genres = facets.genres.take(16).toList());
    } catch (_) {}
  }

  void _clearCollection() {
    if (_collectionId == null) return;
    setState(() {
      _collectionId = null;
      _collectionWorks = const [];
      _collectionLoading = false;
    });
  }

  Future<void> _openCollection(CollectionCard card) async {
    final libraryId = _libraryId;
    if (libraryId == null) return;
    if (_collectionId == card.id) {
      _clearCollection();
      return;
    }
    setState(() {
      _collectionId = card.id;
      _collectionLoading = true;
      _collectionWorks = const [];
    });
    try {
      final works = await ref.read(apiClientProvider).get(
            ApiPath.libraries.collectionWorks(libraryId),
            queryParameters: {'collectionId': card.id},
            parser: listParser(WorkCard.fromJson),
          );
      if (!mounted || _collectionId != card.id) return;
      setState(() {
        _collectionWorks = works;
        _collectionLoading = false;
      });
    } on ApiFailure catch (failure) {
      if (!mounted || _collectionId != card.id) return;
      setState(() => _collectionLoading = false);
      _toast(folioLocalize(context, failure.message));
    }
  }

  Future<void> _openPlaylist(int id) async {
    setState(() {
      _playlistId = id;
      _playlist = null;
      _playlistError = null;
      _playlistLoading = true;
      _libraryId = null;
      _searching = false;
      _settings = false;
      _collectionId = null;
    });
    try {
      final detail = await ref.read(apiClientProvider).get(
            ApiPath.playlists.one(id),
            parser: jsonParser(PlaylistDetail.fromJson),
          );
      if (!mounted || _playlistId != id) return;
      setState(() {
        _playlist = detail;
        _playlistLoading = false;
      });
    } on ApiFailure catch (failure) {
      if (!mounted || _playlistId != id) return;
      setState(() {
        _playlistError = failure.message;
        _playlistLoading = false;
      });
    }
  }

  Widget _playlistBody() {
    final detail = _playlist;
    if (_playlistLoading || detail == null && _playlistError == null) {
      return const Center(child: FolioLoading());
    }
    if (_playlistError != null && detail == null) {
      return _message(folioLocalize(context, _playlistError));
    }
    final items = detail?.items ?? const <PlaylistItem>[];
    final playable = items.where((item) => item.playFileId != null).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                detail?.name ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: folioDisplay(size: 28, weight: FontWeight.w500),
              ),
            ),
            if (playable.isNotEmpty)
              TvFocus(
                autofocus: true,
                onPressed: () => _playPlaylistItem(detail!, playable.first),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  decoration: BoxDecoration(color: FolioColors.copper, borderRadius: BorderRadius.circular(10)),
                  child: Text(
                    folioT(context, 'common.play'),
                    style: const TextStyle(color: Color(0xFF1A1208), fontWeight: FontWeight.w700),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Expanded(
          child: items.isEmpty
              ? _message(folioT(context, 'playlist.emptyTitle'))
              : GridView.builder(
                  clipBehavior: Clip.none,
                  padding: const EdgeInsets.fromLTRB(4, 8, 4, 24),
                  gridDelegate: _posterGridDelegate,
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final item = items[index];
                    return TvFocus(
                      onPressed: () {
                        final current = _playlist;
                        if (current == null) return;
                        _playPlaylistItem(current, item);
                      },
                      child: _TvPosterFace(
                        url: item.posterUrl,
                        title: item.workTitle,
                        caption: item.subtitle,
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Future<void> _playPlaylistItem(PlaylistDetail detail, PlaylistItem item) async {
    final fileId = item.playFileId;
    if (fileId == null) {
      _toast(folioT(context, 'playlist.noPlayableToast'));
      return;
    }
    final series = item.kind == 'series' && item.seasonNumber != null && item.episodeNumber != null;
    await playLibraryFile(
      context,
      ref,
      fileId: fileId,
      fileName: item.playFileName ?? 'video',
      posterUrl: item.posterUrl,
      playlistId: detail.id,
      catalog: PlaybackCatalogContext(
        workId: item.workId,
        kind: item.kind,
        seasonNumber: item.seasonNumber,
        episodeNumber: item.episodeNumber,
        showCatalog: series,
      ),
      meta: PlaybackPrepareMeta(
        title: item.workTitle,
        subtitle: item.subtitle,
        playbackTitle: series
            ? seriesPlaybackTitle(
                workTitle: item.workTitle,
                seasonNumber: item.seasonNumber!,
                episodeNumber: item.episodeNumber!,
                episodeTitle: item.episodeTitle,
              )
            : item.workTitle,
        kindLabel: item.kind == 'series' ? folioT(context, 'common.series') : folioT(context, 'common.movie'),
        year: item.year,
      ),
    );
  }

  void _toast(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  void _onLibraryScroll() {
    if (_searching || _settings || _libraryId == null || !_libraryScroll.hasClients) return;
    final pos = _libraryScroll.position;
    if (pos.pixels > pos.maxScrollExtent - 480) {
      unawaited(ref.read(wallPageProvider.notifier).loadMore());
    }
  }

  void _onSearchScroll() {
    if (!_searching || !_searchScroll.hasClients) return;
    final pos = _searchScroll.position;
    if (pos.pixels > pos.maxScrollExtent - 480) {
      unawaited(ref.read(wallPageProvider.notifier).loadMoreSearch());
    }
  }

  void _typeSearch(String next) {
    _search.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
    ref.read(wallPageProvider.notifier).onSearch(next);
  }

  Widget _searchBody(WallPageUiState ui) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 420,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _search,
                style: const TextStyle(color: FolioColors.ink, fontSize: 20, fontWeight: FontWeight.w600),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: folioT(context, 'wall.searchPlaceholder'),
                  prefixIcon: const Icon(Icons.search_rounded),
                ),
                onChanged: ref.read(wallPageProvider.notifier).onSearch,
                onSubmitted: ref.read(wallPageProvider.notifier).onSearch,
              ),
              const SizedBox(height: 8),
              Text(
                folioT(context, 'wall.searchHintBody'),
                style: const TextStyle(color: FolioColors.inkMuted, fontSize: 12, height: 1.4),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: SingleChildScrollView(
                  child: _searchKeyboard(),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 20),
        Expanded(child: _searchResults(ui)),
      ],
    );
  }

  Widget _searchKeyboard() {
    const rows = <List<String>>[
      ['1', '2', '3', '4', '5', '6', '7', '8', '9', '0'],
      ['Q', 'W', 'E', 'R', 'T', 'Y', 'U', 'I', 'O', 'P'],
      ['A', 'S', 'D', 'F', 'G', 'H', 'J', 'K', 'L'],
      ['Z', 'X', 'C', 'V', 'B', 'N', 'M'],
    ];
    return Column(
      children: [
        for (var r = 0; r < rows.length; r++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                for (var i = 0; i < rows[r].length; i++) ...[
                  if (i > 0) const SizedBox(width: 6),
                  Expanded(
                    child: _KeyCap(
                      label: rows[r][i],
                      autofocus: r == 1 && i == 0,
                      onPressed: () => _typeSearch('${_search.text}${rows[r][i].toLowerCase()}'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        Row(
          children: [
            Expanded(
              flex: 3,
              child: _KeyCap(
                label: folioT(context, 'tv.space'),
                onPressed: () => _typeSearch('${_search.text} '),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              flex: 2,
              child: _KeyCap(
                label: folioT(context, 'tv.delete'),
                onPressed: () {
                  final text = _search.text;
                  if (text.isEmpty) return;
                  _typeSearch(text.substring(0, text.length - 1));
                },
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              flex: 2,
              child: _KeyCap(
                label: folioT(context, 'tv.clear'),
                onPressed: () => _typeSearch(''),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _searchResults(WallPageUiState ui) {
    final pending = ui.searchText.trim() != ui.query;
    final loading = pending || (ui.searchLoading && ui.searchResults.isEmpty);
    final emptyQuery = ui.searchText.trim().isEmpty;
    if (emptyQuery) {
      return _message(folioT(context, 'wall.searchHintBody'));
    }
    if (ui.searchError != null && !pending && ui.searchResults.isEmpty) {
      return _message(folioLocalize(context, ui.searchError));
    }
    if (loading) {
      return const Center(child: FolioLoading());
    }
    if (ui.searchResults.isEmpty) {
      return _message('${folioT(context, 'common.searchMissTitle')}\n${folioT(context, 'common.searchMissBody')}');
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          folioT(context, 'wall.searchResult', {'query': ui.query, 'total': ui.searchTotal}),
          style: const TextStyle(color: FolioColors.inkMuted, fontSize: 14, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: GridView.builder(
            controller: _searchScroll,
            clipBehavior: Clip.none,
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 24),
            gridDelegate: _posterGridDelegate,
            itemCount: ui.searchResults.length + (ui.searchLoadingMore ? 1 : 0),
            itemBuilder: (context, index) {
              if (index >= ui.searchResults.length) {
                return const Center(child: FolioLoading());
              }
              return _workTile(ui.searchResults[index], autofocus: false);
            },
          ),
        ),
      ],
    );
  }
}

class _PlaylistCard extends StatelessWidget {
  const _PlaylistCard({required this.item});

  final PlaylistSummary item;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 148,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: _TvPosterFace(
              url: item.posterUrl,
              title: item.name,
              caption: folioT(context, 'playlist.itemCount', {'n': item.itemCount}),
            ),
          ),
        ],
      ),
    );
  }
}

class _CollectionCard extends StatelessWidget {
  const _CollectionCard({
    required this.title,
    required this.posterUrl,
    required this.count,
    required this.selected,
    required this.onPressed,
  });

  final String title;
  final String? posterUrl;
  final int count;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return TvFocus(
      borderRadius: BorderRadius.circular(12),
      scale: 1.04,
      inset: 2,
      onPressed: onPressed,
      child: SizedBox(
        width: 220,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (posterUrl == null)
                const ColoredBox(color: FolioColors.bgSoft)
              else
                PosterImage(url: posterUrl, fallback: title),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, Color(0xE6080A0E)],
                  ),
                ),
              ),
              if (selected)
                DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: FolioColors.copper, width: 2),
                  ),
                ),
              Positioned(
                left: 10,
                right: 10,
                bottom: 10,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: FolioColors.ink, fontWeight: FontWeight.w700),
                    ),
                    Text(
                      folioT(context, 'setup.workCount', {'n': count}),
                      style: const TextStyle(color: FolioColors.inkMuted, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({required this.label, required this.selected, required this.onPressed});

  final String label;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: TvFocus(
        borderRadius: BorderRadius.circular(20),
        scale: 1.05,
        inset: 2,
        onPressed: onPressed,
        child: Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: selected ? FolioColors.copperSoft : FolioColors.bgSoft,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? FolioColors.copper : FolioColors.ink,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
        ),
      ),
    );
  }
}

class _KeyCap extends StatelessWidget {
  const _KeyCap({required this.label, required this.onPressed, this.autofocus = false});

  final String label;
  final VoidCallback onPressed;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    return TvFocus(
      autofocus: autofocus,
      borderRadius: BorderRadius.circular(10),
      scale: 1.06,
      inset: 2,
      onPressed: onPressed,
      child: Container(
        height: 42,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: FolioColors.bgSoft,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: FolioColors.ink, fontWeight: FontWeight.w700, fontSize: 14),
        ),
      ),
    );
  }
}

class _WorkPoster extends StatelessWidget {
  const _WorkPoster({required this.work});

  final WorkCard work;

  @override
  Widget build(BuildContext context) {
    final caption = [
      if (work.year != null) '${work.year}',
      if (work.genres.isNotEmpty) work.genres.take(2).join(' / '),
    ].join(' · ');
    return _TvPosterFace(
      url: work.posterUrl,
      title: work.title,
      adult: work.adult,
      caption: caption,
      kindLabel: work.kindLabel,
      rating: work.rating?.toStringAsFixed(1),
    );
  }
}

class _ContinueCard extends StatelessWidget {
  const _ContinueCard({required this.item});

  final ContinueWatchItem item;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 148,
      child: AspectRatio(
        aspectRatio: 2 / 3,
        child: _TvPosterFace(
          url: item.posterUrl,
          title: item.workTitle,
          adult: item.adult,
          caption: item.subtitle,
          progress: item.progressRatio,
        ),
      ),
    );
  }
}

class _TvPosterFace extends StatelessWidget {
  const _TvPosterFace({
    required this.url,
    required this.title,
    this.adult,
    this.caption,
    this.kindLabel,
    this.rating,
    this.progress,
  });

  final String? url;
  final String title;
  final bool? adult;
  final String? caption;
  final String? kindLabel;
  final String? rating;
  final double? progress;

  @override
  Widget build(BuildContext context) {
    final captionText = caption?.trim() ?? '';
    final hasTopChips = kindLabel != null || rating != null;
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Stack(
        fit: StackFit.expand,
        children: [
          PosterImage(url: url, fallback: title, adult: adult),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xB3080A0E),
                  Colors.transparent,
                  Colors.transparent,
                  Color(0xF2080A0E),
                ],
                stops: [0, 0.22, 0.48, 1],
              ),
            ),
          ),
          if (hasTopChips)
            Positioned(
              top: 8,
              left: 8,
              right: 8,
              child: Row(
                children: [
                  if (kindLabel != null) _TvChip(text: kindLabel!),
                  const Spacer(),
                  if (rating != null) _TvChip(text: rating!, accent: true),
                ],
              ),
            ),
          Positioned(
            left: 8,
            right: 8,
            bottom: 8,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: FolioColors.ink,
                    fontSize: 14,
                    height: 1.2,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (captionText.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      captionText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: FolioColors.inkMuted, fontSize: 11, height: 1.2),
                    ),
                  ),
                if (progress != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: progress!.clamp(0, 1),
                        minHeight: 3,
                        backgroundColor: const Color(0x55F2EFE8),
                        color: FolioColors.copper,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TvChip extends StatelessWidget {
  const _TvChip({required this.text, this.accent = false});

  final String text;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: accent ? FolioColors.copperSoft : const Color(0x99080A0E),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: accent ? const Color(0x73D4A574) : FolioColors.lineStrong),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: accent ? FolioColors.copper : FolioColors.ink,
        ),
      ),
    );
  }
}

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:folio/api/api_path.dart';
import 'package:folio/api/entity/models.dart';
import 'package:folio/offline/offline_actions.dart';
import 'package:folio/play/play_continue.dart';
import 'package:folio/router/router_path.dart';
import 'package:folio/session/session_view_model.dart';
import 'package:folio/theme/artwork_color.dart';
import 'package:folio/theme/folio_theme.dart';
import 'package:folio/util/image_source.dart';
import 'package:folio/util/save_artwork.dart';
import 'package:folio/widget/folio_widgets.dart';
import 'package:folio/widget/rating_chip.dart';
import 'package:folio/widget/sheet/blur_modal_bottom_sheet.dart';
import 'package:folio/http/api_client.dart';
import 'package:folio/tasks/manual_match_page.dart';
import 'package:folio/work/playlist_sheet.dart';
import 'package:folio/work/video_info_sheet.dart';
import 'package:folio/i18n/folio_i18n.dart';
import 'package:folio/work/work_view_model.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

class WorkPage extends ConsumerWidget {
  const WorkPage({super.key, required this.id});

  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(folioI18nProvider);
    final ui = ref.watch(workProvider(id));
    ref.listen(workProvider(id), (previous, next) {
      final target = next.redirectWorkId;
      if (target != null && target != id && context.mounted) {
        context.go(RouterPath.work(target));
      }
      final message = next.error;
      if (message != null &&
          next.work != null &&
          message != previous?.error &&
          context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      }
      final notice = next.notice;
      if (notice != null && notice != previous?.notice && context.mounted) {
        final messenger = ScaffoldMessenger.of(context);
        messenger.hideCurrentSnackBar();
        messenger.showSnackBar(SnackBar(content: Text(notice)));
      }
    });
    final work = ui.work;
    return FolioBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: work == null
            ? _Status(loading: ui.loading, error: ui.error, onRetry: () => ref.read(workProvider(id).notifier).load())
            : _DetailBody(work: work, parts: ui.parts, progress: ui.progress),
      ),
    );
  }
}

TextStyle _body({Color color = FolioColors.ink, double height = 1.55}) {
  return TextStyle(fontFamily: folioSystemFont(), fontSize: 15, height: height, color: color);
}

TextStyle _caption({Color color = FolioColors.inkMuted, double size = 13, FontStyle? style}) {
  return TextStyle(fontFamily: folioSystemFont(), fontSize: size, color: color, fontStyle: style);
}

class _PlayButton extends StatelessWidget {
  const _PlayButton({
    required this.title,
    required this.onPressed,
    this.subtitle = '',
  });

  final String title;
  final String subtitle;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final onPrimary = Theme.of(context).colorScheme.onPrimary;
    final hasSubtitle = subtitle.isNotEmpty;
    return FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        padding: EdgeInsets.fromLTRB(14, hasSubtitle ? 8 : 10, 18, hasSubtitle ? 8 : 10),
        shape: const StadiumBorder(),
        minimumSize: const Size(0, 44),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.play_arrow_rounded, size: hasSubtitle ? 30 : 26, color: onPrimary),
          const SizedBox(width: 4),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 220),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: folioSystemFont(),
                    fontSize: 16,
                    height: 1.15,
                    fontWeight: FontWeight.w600,
                    color: onPrimary,
                  ),
                ),
                if (hasSubtitle)
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: folioSystemFont(),
                      fontSize: 12,
                      height: 1.25,
                      color: onPrimary.withValues(alpha: 0.68),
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

String? _firstLogoUrl(WorkDetail work) {
  for (final art in work.artworks) {
    if (art.kind == 'logo' && art.remoteUrl.isNotEmpty) return art.remoteUrl;
  }
  return null;
}

class _TitleMark extends StatefulWidget {
  const _TitleMark({required this.title, required this.logoUrl});

  final String title;
  final String? logoUrl;

  @override
  State<_TitleMark> createState() => _TitleMarkState();
}

class _TitleMarkState extends State<_TitleMark> {
  static const _logoMaxHeight = 84.0;
  static const _fadeDuration = Duration(milliseconds: 260);

  bool _logoReady = false;
  bool _logoFailed = false;

  @override
  void didUpdateWidget(covariant _TitleMark oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.logoUrl != widget.logoUrl) {
      _logoReady = false;
      _logoFailed = false;
    }
  }

  Widget _text() => Text(widget.title, textAlign: TextAlign.center, style: folioDisplay(size: 26));

  void _markReady() {
    if (!mounted || _logoReady) return;
    setState(() => _logoReady = true);
  }

  void _markFailed() {
    if (!mounted || _logoFailed) return;
    setState(() {
      _logoFailed = true;
      _logoReady = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final url = widget.logoUrl;
    if (url == null || _logoFailed) return _text();

    final maxWidth = MediaQuery.sizeOf(context).width - 48;
    return SizedBox(
      width: maxWidth,
      height: _logoMaxHeight,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CachedNetworkImage(
            imageUrl: resolveFolioImageUrl(context, url, kind: ImageSizeKind.logo) ?? url,
            fadeInDuration: _fadeDuration,
            fadeOutDuration: Duration.zero,
            imageBuilder: (context, imageProvider) {
              WidgetsBinding.instance.addPostFrameCallback((_) => _markReady());
              return Image(
                image: imageProvider,
                fit: BoxFit.contain,
                width: maxWidth,
                height: _logoMaxHeight,
              );
            },
            placeholder: (_, _) => const SizedBox.shrink(),
            errorWidget: (_, _, _) {
              WidgetsBinding.instance.addPostFrameCallback((_) => _markFailed());
              return const SizedBox.shrink();
            },
          ),
          IgnorePointer(
            ignoring: _logoReady,
            child: AnimatedOpacity(
              opacity: _logoReady ? 0 : 1,
              duration: _fadeDuration,
              curve: Curves.easeOut,
              child: _text(),
            ),
          ),
        ],
      ),
    );
  }
}

class _Status extends StatelessWidget {
  const _Status({required this.loading, required this.error, required this.onRetry});

  final bool loading;
  final String? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _BackBar(),
          Expanded(
            child: Center(
              child: loading
                  ? const FolioLoading()
                  : EmptyHint(
                      title: folioT(context, 'work.loadFailed'),
                      body: error ?? folioT(context, 'common.tryLater'),
                      error: true,
                      action: EmptyHintAction(label: folioT(context, 'common.retry'), onPressed: onRetry),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailBody extends StatefulWidget {
  const _DetailBody({required this.work, required this.parts, this.progress});

  final WorkDetail work;
  final List<CollectionPart> parts;
  final PlaybackProgress? progress;

  @override
  State<_DetailBody> createState() => _DetailBodyState();
}

class _DetailBodyState extends State<_DetailBody> {
  final _scroll = ScrollController();
  double _offset = 0;
  Color _background = FolioColors.bgDeep;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (!mounted) return;
      setState(() => _offset = _scroll.offset);
    });
    _loadBackground();
  }

  @override
  void didUpdateWidget(covariant _DetailBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = widget.work.backdropUrl ?? widget.work.posterUrl;
    final previous = oldWidget.work.backdropUrl ?? oldWidget.work.posterUrl;
    if (next != previous) _loadBackground();
  }

  Future<void> _loadBackground() async {
    final url = widget.work.backdropUrl ?? widget.work.posterUrl;
    if (url == null || url.isEmpty) {
      if (mounted) setState(() => _background = FolioColors.bgDeep);
      return;
    }
    try {
      final color = await artworkBackground(url);
      if (mounted) setState(() => _background = color);
    } catch (_) {
      if (mounted) setState(() => _background = FolioColors.bgDeep);
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final work = widget.work;
    final top = MediaQuery.paddingOf(context).top;
    final original = work.originalTitle.trim();
    final showOriginal = original.isNotEmpty && original != work.displayTitle;
    return LayoutBuilder(
      builder: (context, constraints) {
        final backdropHeight = top + constraints.maxWidth * 2 / 3;
        final shift = _offset * 0.72;
        final barFade = (_offset / (backdropHeight * 0.55)).clamp(0.0, 1.0);
        return Stack(
          children: [
            Positioned.fill(child: ColoredBox(color: _background)),
            Positioned(
              top: -shift,
              left: 0,
              right: 0,
              height: backdropHeight,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  PosterImage(
                    url: work.backdropUrl ?? work.posterUrl,
                    fallback: work.displayTitle,
                    sizeKind: work.backdropUrl != null ? ImageSizeKind.backdrop : ImageSizeKind.poster,
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [const Color(0x99080A0E), const Color(0x66080A0E), const Color(0xB3080A0E), _background],
                        stops: const [0, 0.42, 0.75, 1],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            CustomScrollView(
              controller: _scroll,
              slivers: [
                SliverToBoxAdapter(
                  child: Column(
                    children: [
                      SizedBox(height: backdropHeight - 40),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                        child: Column(
                          children: [
                            _TitleMark(title: work.displayTitle, logoUrl: _firstLogoUrl(work)),
                            if (showOriginal)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(original, textAlign: TextAlign.center, style: _caption()),
                              ),
                            if (work.tagline != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  work.tagline!,
                                  textAlign: TextAlign.center,
                                  style: _caption(color: FolioColors.copper, style: FontStyle.italic),
                                ),
                              ),
                            const SizedBox(height: 10),
                            _MetaLine(work: work),
                            if (work.sortedRatings.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              Wrap(
                                alignment: WrapAlignment.center,
                                spacing: 4,
                                runSpacing: 4,
                                children: [
                                  for (final rating in work.sortedRatings) RatingChip(rating: rating, compact: true),
                                ],
                              ),
                            ],
                            if ((!work.isSeries && work.files.isNotEmpty) ||
                                (work.isSeries &&
                                    work.seasons.any((s) => s.localEpisodeCount > 0))) ...[
                              const SizedBox(height: 16),
                              Consumer(
                                builder: (context, ref, _) {
                                  final progress = widget.progress;
                                  final continuing = progress != null;
                                  final subtitle = continuing
                                      ? [
                                          if (progress.episodeLabel.isNotEmpty) progress.episodeLabel,
                                          if (progress.resumePositionMs != null && progress.resumePositionMs! > 0)
                                            folioT(context, 'player.resumeAt', {'time': formatPlaybackClock(progress.resumePositionMs!)})
                                          else if (progress.episodeLabel.isNotEmpty)
                                            folioT(context, 'player.nextEpisode'),
                                        ].join(' · ')
                                      : '';
                                  final title = continuing ? folioT(context, 'work.continueWatching') : folioT(context, 'common.play');
                                  return _PlayButton(
                                    title: title,
                                    subtitle: subtitle,
                                    onPressed: () => playWorkDetail(
                                      context,
                                      ref,
                                      work,
                                      showCollectionCatalog: widget.parts.any((part) => part.hasLocalMedia),
                                      progress: progress,
                                    ),
                                  );
                                },
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      if (widget.parts.isNotEmpty || (work.collectionExternalId?.trim().isNotEmpty ?? false))
                        _Block(
                          title: work.collectionName?.trim().isNotEmpty == true ? work.collectionName!.trim() : folioT(context, 'browse.collection'),
                          trailing: work.collectionExternalId?.trim().isNotEmpty == true
                              ? TextButton(
                                  onPressed: () => context.push(RouterPath.collection(work.collectionExternalId!.trim())),
                                  child: Text(folioT(context, 'work.viewCollection')),
                                )
                              : null,
                          child: widget.parts.isEmpty
                              ? null
                              : _MateRail(parts: widget.parts, currentId: work.id),
                        ),
                      if (work.seasons.isNotEmpty)
                        _Block(
                          title: folioT(context, 'work.seasonsHeading', {'n': work.seasons.length}),
                          child: _SeasonRail(workId: work.id, seasons: work.seasons),
                        ),
                      if (work.overview != null) _Block(title: folioT(context, 'work.overview'), child: Text(work.overview!, style: _body())),
                      if (work.cast.isNotEmpty)
                        _Block(
                          title: folioT(context, 'common.cast'),
                          child: _PeopleRail(
                            title: folioT(context, 'common.cast'),
                            people: [
                              for (final person in work.cast)
                                _Face(
                                  name: person.name,
                                  subtitle: person.subtitle,
                                  imageUrl: person.profileUrl,
                                  provider: person.provider,
                                  externalId: person.externalId,
                                ),
                            ],
                          ),
                        ),
                      if (work.facts.isNotEmpty) _Block(title: folioT(context, 'work.facts'), child: _FactRows(facts: work.facts)),
                      if (sortedContentRatings(work.contentRatings).isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 22),
                          child: _ContentRatingRail(items: sortedContentRatings(work.contentRatings)),
                        ),
                      if (work.sortedRatings.isNotEmpty)
                        _Block(
                          title: folioT(context, 'work.ratings'),
                          child: _FactRows(
                            facts: [
                              for (final rating in work.sortedRatings)
                                WorkFact(
                                  rating.kindLabel != null && rating.kindLabel != rating.label
                                      ? '${rating.label} · ${rating.kindLabel}'
                                      : rating.label,
                                  '${rating.display}${rating.votesLabel}',
                                ),
                            ],
                          ),
                        ),
                      if (work.countries.isNotEmpty)
                        _Block(
                          title: folioT(context, 'work.countries'),
                          child: _ChipRail(
                            items: [
                              for (final item in work.countries)
                                (
                                  label: item.label,
                                  subtitle: [
                                    item.code.trim(),
                                    item.kindLabel,
                                  ].where((part) => part.isNotEmpty).join(' · '),
                                ),
                            ],
                          ),
                        ),
                      if (work.spokenLanguages.isNotEmpty)
                        _Block(
                          title: folioT(context, 'work.spoken'),
                          child: _ChipRail(
                            items: [
                              for (final item in work.spokenLanguages) (label: item.label, subtitle: item.code.trim()),
                            ],
                          ),
                        ),
                      if (work.companies.isNotEmpty)
                        _Block(title: folioT(context, 'work.companies'), child: _CompanyRail(companies: work.companies)),
                      if (work.videos.isNotEmpty) _Block(title: folioT(context, 'player.relatedVideos'), child: _VideoRail(videos: work.videos)),
                      if (work.keywords.isNotEmpty) _Block(title: folioT(context, 'work.keywords'), child: _KeywordWrap(keywords: work.keywords)),
                      if (work.externalIds.isNotEmpty)
                        _Block(
                          title: folioT(context, 'work.externalIds'),
                          child: _ExternalIdGrid(items: work.externalIds, kind: work.kind),
                        ),
                      if (work.artworksByKind.isNotEmpty) _Block(title: folioT(context, 'work.artworks', {'n': work.artworks.length}), child: _ArtworkGroups(groups: work.artworksByKind)),
                      if (work.crew.isNotEmpty)
                        _Block(
                          title: folioT(context, 'work.crew'),
                          child: _PeopleRail(
                            title: folioT(context, 'work.crew'),
                            people: [
                              for (final person in work.crew)
                                _Face(
                                  name: person.name,
                                  subtitle: person.subtitle,
                                  imageUrl: person.profileUrl,
                                  provider: person.provider,
                                  externalId: person.externalId,
                                ),
                            ],
                          ),
                        ),
                      if (work.people.isNotEmpty)
                        _Block(
                          title: folioT(context, 'work.relatedPeople'),
                          child: _PeopleRail(
                            title: folioT(context, 'work.relatedPeople'),
                            people: [
                              for (final person in work.people)
                                _Face(
                                  name: person.name,
                                  subtitle: person.subtitle,
                                  imageUrl: person.imageUrl,
                                  provider: person.provider,
                                  externalId: person.externalId,
                                ),
                            ],
                          ),
                        ),
                    ]),
                  ),
                ),
              ],
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: ColoredBox(
                color: _background.withValues(alpha: barFade),
                child: Padding(
                  padding: EdgeInsets.only(top: top),
                  child: _BackBar(work: work),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _BackBar extends ConsumerWidget {
  const _BackBar({this.work});

  final WorkDetail? work;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = work;
    final files = current?.files ?? const <LibraryFileBrief>[];
    final canRematch = ref.watch(
      sessionProvider.select((session) => session.isAdmin || session.hasWriteLibrary),
    );
    final hasTmdb =
        current?.externalIds.any((item) => item.provider.trim().toLowerCase() == 'tmdb') == true;
    final showRematch = canRematch && files.isNotEmpty;
    final showRefreshMetadata = hasTmdb && files.isEmpty;
    final showVideo = current != null && !current.isSeries && files.isNotEmpty;
    final showDownload = showVideo;
    final playable = current != null &&
        ((!current.isSeries && files.isNotEmpty) ||
            (current.isSeries && current.seasons.any((season) => season.localEpisodeCount > 0)));
    final ui = current == null ? null : ref.watch(workProvider(current.id));
    final refreshing = ui?.refreshing == true;
    final watched = ui?.watchState == 'watched';
    final series = current?.isSeries == true;
    return SizedBox(
      height: 48,
      child: Row(
        children: [
          IconButton(
            onPressed: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go(RouterPath.home);
              }
            },
            icon: const Icon(Icons.arrow_back, color: FolioColors.ink),
            tooltip: folioT(context, 'common.back'),
          ),
          Spacer(),
          if (playable && ui != null) ...[
            IconButton(
              tooltip: watched
                  ? (series ? folioT(context, 'work.markSeriesUnwatched') : folioT(context, 'wall.markUnwatched'))
                  : (series ? folioT(context, 'work.markSeriesWatched') : folioT(context, 'wall.markWatched')),
              onPressed: () => ref.read(workProvider(current.id).notifier).setWatched(!watched),
              icon: Icon(
                watched ? Icons.check_circle_rounded : Icons.check_circle_outline_rounded,
                color: watched ? FolioColors.copper : FolioColors.ink,
              ),
            ),
            IconButton(
              tooltip: ui.savingWant ? folioT(context, 'common.saving') : (ui.wanted ? folioT(context, 'wall.wanted') : folioT(context, 'wall.wantToWatch')),
              onPressed: ui.savingWant
                  ? null
                  : () => ref.read(workProvider(current.id).notifier).setWanted(!ui.wanted),
              icon: Icon(
                ui.wanted ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                color: ui.wanted ? FolioColors.copper : FolioColors.ink,
              ),
            ),
          ],
          if (current != null)
            _MoreMenu(
              entries: [
                (_MoreAction.playlist, folioT(context, 'playlist.addTo')),
                if (showDownload) (_MoreAction.download, offlineDownloadMenuLabel(context, ref, files)),
                if (showRematch) (_MoreAction.rematch, folioT(context, 'work.rematch')),
                if (showRefreshMetadata) (_MoreAction.refreshMetadata, refreshing ? folioT(context, 'work.refreshing') : folioT(context, 'work.refreshMetadata')),
                if (showVideo) (_MoreAction.videoInfo, folioT(context, 'player.videoInfo')),
              ],
              onSelected: (action) {
                if (action == _MoreAction.playlist) {
                  showFolioSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => PlaylistPickerSheet(workId: current.id),
                  );
                } else if (action == _MoreAction.download) {
                  enqueueWorkDownload(context, ref, current);
                } else if (action == _MoreAction.rematch) {
                  _rematch(context, files, current.kind);
                } else if (action == _MoreAction.refreshMetadata) {
                  if (refreshing) return;
                  ref.read(workProvider(current.id).notifier).refresh();
                } else {
                  _videoInfo(context, files);
                }
              },
            ),
        ],
      ),
    );
  }
}

enum _MoreAction { playlist, download, rematch, refreshMetadata, videoInfo }

class _MoreMenu extends StatelessWidget {
  const _MoreMenu({required this.entries, required this.onSelected});

  final List<(_MoreAction, String)> entries;
  final ValueChanged<_MoreAction> onSelected;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<_MoreAction>(
      tooltip: folioT(context, 'common.more'),
      padding: EdgeInsets.zero,
      color: FolioColors.bgPanel,
      icon: const Icon(Icons.more_vert, color: FolioColors.ink),
      onSelected: onSelected,
      itemBuilder: (context) => [
        for (final entry in entries)
          PopupMenuItem(value: entry.$1, child: Text(entry.$2, style: const TextStyle(color: FolioColors.ink))),
      ],
    );
  }
}

void _videoInfo(BuildContext context, List<LibraryFileBrief> files) {
  showFolioSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => VideoInfoSheet(files: files),
  );
}

Future<void> _rematch(BuildContext context, List<LibraryFileBrief> files, String kind) async {
  if (files.isEmpty) return;
  final choice = await context.push<MatchChoice>(
    RouterPath.manualMatch(files.first.id),
    extra: ManualMatchArgs.files(files: files, kind: kind),
  );
  if (choice == null || !context.mounted) return;
  try {
    await ProviderScope.containerOf(context).read(apiClientProvider).post<Object?>(
      ApiPath.libraryFiles.match(choice.fileId),
        data: {
          'kind': choice.candidate.kind,
          'tmdbId': choice.tmdbId,
          'year': ?choice.year,
          'season': ?choice.season,
          'episode': ?choice.episode,
          'scope': ?choice.scope,
        },
    );
  } on ApiFailure catch (failure) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(failure.message)));
    }
  }
}

class _MetaLine extends StatelessWidget {
  const _MetaLine({required this.work});

  final WorkDetail work;

  @override
  Widget build(BuildContext context) {
    final statusRaw = work.status?.trim();
    final status = statusRaw == null || statusRaw.isEmpty ? null : folioLocalize(context, statusRaw);
    final seasonEpisode = [
      if (work.numberOfSeasons != null) folioT(context, 'work.seasonCountShort', {'n': work.numberOfSeasons}),
      if (work.numberOfEpisodes != null) folioT(context, 'work.episodeCountShort', {'n': work.numberOfEpisodes}),
    ].join();
    final parts = <({String text, Color? color})>[
      if (work.year != null) (text: '${work.year}', color: null),
      if (status != null && status.isNotEmpty) (text: status, color: FolioColors.teal),
      if (seasonEpisode.isNotEmpty) (text: seasonEpisode, color: null),
      for (final genre in work.genres) (text: genre, color: null),
      if (work.runtimeMinutes != null) (text: folioT(context, 'common.minutes', {'n': work.runtimeMinutes}), color: null),
    ];
    if (parts.isEmpty) return const SizedBox.shrink();
    return Text.rich(
      TextSpan(
        children: [
          for (var i = 0; i < parts.length; i++) ...[
            if (i > 0) TextSpan(text: '  ·  ', style: _caption(size: 13)),
            TextSpan(
              text: parts[i].text,
              style: parts[i].color == null ? _caption(size: 13) : _caption(size: 13, color: parts[i].color!),
            ),
          ],
        ],
      ),
      textAlign: TextAlign.center,
    );
  }
}

class _Block extends StatelessWidget {
  const _Block({required this.title, this.child, this.trailing});

  final String title;
  final Widget? child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(title, style: folioDisplay(size: 18, color: FolioColors.copper))),
              ?trailing,
            ],
          ),
          if (child != null) ...[
            const SizedBox(height: 12),
            child!,
          ],
        ],
      ),
    );
  }
}

class _SeasonRail extends StatelessWidget {
  const _SeasonRail({required this.workId, required this.seasons});

  final int workId;
  final List<SeasonCard> seasons;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 176,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: seasons.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final season = seasons[index];
          return GestureDetector(
            onTap: () => context.push(RouterPath.season(workId, season.seasonNumber)),
            child: SizedBox(
              width: 96,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: PosterImage(url: season.posterUrl, fallback: 'S${season.seasonNumber}'),
                    ),
                  ),
                  SizedBox(height: 6),
                  Text(season.heading, maxLines: 1, overflow: TextOverflow.ellipsis, style: _caption(color: FolioColors.ink, size: 13)),
                  Text(folioT(context, 'work.localEpisodes', {'n': season.localEpisodeCount}), style: _caption(size: 11)),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _MateRail extends StatelessWidget {
  const _MateRail({required this.parts, required this.currentId});

  final List<CollectionPart> parts;
  final int currentId;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 230,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: parts.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final part = parts[index];
          final current = part.workId == currentId;
          return SizedBox(
            width: 108,
            child: _CollectionPoster(part: part, current: current),
          );
        },
      ),
    );
  }
}

class _CollectionPoster extends StatelessWidget {
  const _CollectionPoster({required this.part, required this.current});

  final CollectionPart part;
  final bool current;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: current
          ? null
          : () {
              final workId = part.workId;
              if (workId != null) {
                context.push(RouterPath.work(workId));
                return;
              }
              final tmdbId = part.tmdbId.trim();
              if (tmdbId.isEmpty) return;
              context.push(RouterPath.workExternal(provider: 'tmdb', externalId: tmdbId, kind: 'movie'));
            },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 2 / 3,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(color: current ? FolioColors.copper : FolioColors.line),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    PosterImage(url: part.posterUrl, fallback: part.title),
                    Positioned(
                      left: 4,
                      right: 4,
                      bottom: 4,
                      child: Wrap(
                        spacing: 4,
                        runSpacing: 4,
                        children: [
                          if (current) _PosterTag(folioT(context, 'work.current'), accent: true),
                          if (part.hasLocalMedia) _PosterTag(folioT(context, 'work.local')),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            part.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _caption(color: FolioColors.ink, size: 12),
          ),
          if (part.year != null)
            Text('${part.year}', style: _caption(size: 11)),
        ],
      ),
    );
  }
}

class _PosterTag extends StatelessWidget {
  const _PosterTag(this.label, {this.accent = false});

  final String label;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: const Color(0xB8080A0E),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: accent ? FolioColors.copper : FolioColors.line),
      ),
      child: Text(label, style: _caption(size: 10, color: accent ? FolioColors.copper : FolioColors.inkMuted)),
    );
  }
}

class _Face {
  const _Face({
    required this.name,
    required this.subtitle,
    required this.imageUrl,
    this.provider = '',
    this.externalId = '',
  });

  final String name;
  final String subtitle;
  final String? imageUrl;
  final String provider;
  final String externalId;

  bool get canOpen => provider.trim().isNotEmpty && externalId.trim().isNotEmpty;
}

class _PeopleRail extends StatelessWidget {
  const _PeopleRail({required this.title, required this.people});

  final String title;
  final List<_Face> people;

  static const _previewCount = 12;

  void _openPerson(BuildContext context, _Face person) {
    if (!person.canOpen) return;
    context.push(RouterPath.person(person.provider, person.externalId));
  }

  void _openAll(BuildContext context) {
    showFolioSheet<void>(
      context: context,
      maxHeightFactor: 0.85,
      builder: (sheetContext) {
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          children: [
            Text(title, style: folioDisplay(size: 20, color: FolioColors.ink)),
            SizedBox(height: 4),
            Text(folioT(context, 'work.peopleCount', {'n': people.length}), style: _caption(size: 13, color: FolioColors.inkFaint)),
            const SizedBox(height: 14),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 110,
                mainAxisExtent: 132,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
              ),
              itemCount: people.length,
              itemBuilder: (context, index) {
                final person = people[index];
                return _PersonTile(
                  person: person,
                  onTap: person.canOpen
                      ? () {
                          Navigator.of(sheetContext).pop();
                          _openPerson(context, person);
                        }
                      : null,
                );
              },
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final preview = people.take(_previewCount).toList();
    final hasMore = people.length > _previewCount;
    return SizedBox(
      height: 132,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: preview.length + (hasMore ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          if (index >= preview.length) {
            return SizedBox(
              width: 84,
              child: InkWell(
                onTap: () => _openAll(context),
                borderRadius: BorderRadius.circular(12),
                child: Column(
                  children: [
                    Container(
                      width: 72,
                      height: 72,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0x14D4A574),
                        border: Border.all(color: FolioColors.lineStrong),
                      ),
                      child: Text(folioT(context, 'common.all'), style: _caption(size: 13, color: FolioColors.copper).copyWith(fontWeight: FontWeight.w700)),
                    ),
                    SizedBox(height: 6),
                    Text(folioT(context, 'work.peopleCount', {'n': people.length}), maxLines: 1, overflow: TextOverflow.ellipsis, style: _caption(size: 11)),
                  ],
                ),
              ),
            );
          }
          final person = preview[index];
          return _PersonTile(
            person: person,
            onTap: person.canOpen ? () => _openPerson(context, person) : null,
          );
        },
      ),
    );
  }
}

class _PersonTile extends StatelessWidget {
  const _PersonTile({required this.person, required this.onTap});

  final _Face person;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tile = SizedBox(
      width: 84,
      child: Column(
        children: [
          ClipOval(
            child: SizedBox(
              width: 72,
              height: 72,
              child: PosterImage(
                url: person.imageUrl,
                fallback: person.name.isEmpty ? '·' : person.name.characters.first,
                sizeKind: ImageSizeKind.profile,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(person.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: _caption(color: FolioColors.ink, size: 13)),
          Text(
            person.subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _caption(size: 11),
          ),
        ],
      ),
    );
    if (onTap == null) return tile;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: tile,
    );
  }
}

Future<void> _openExternal(String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null) return;
  await launchUrl(uri, mode: LaunchMode.externalApplication);
}

class _FactRows extends StatelessWidget {
  const _FactRows({required this.facts});

  final List<WorkFact> facts;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < facts.length; i++) ...[
          if (i > 0) const Divider(height: 1, thickness: 1, color: Color(0x0AF2EFE8)),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 96,
                  child: Text(facts[i].label, style: _caption(size: 14, color: FolioColors.ink)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: facts[i].href != null
                      ? GestureDetector(
                          onTap: () => _openExternal(facts[i].href!),
                          child: Text(
                            facts[i].value,
                            textAlign: TextAlign.right,
                            style: _body(color: FolioColors.teal, height: 1.4).copyWith(fontSize: 16),
                          ),
                        )
                      : Text(
                          facts[i].value,
                          textAlign: TextAlign.right,
                          style: _body(height: 1.4).copyWith(fontSize: 16),
                        ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _ContentRatingRail extends StatelessWidget {
  const _ContentRatingRail({required this.items});

  final List<ContentRating> items;

  static const _previewCount = 12;
  static const _cardWidth = 148.0;

  void _openAll(BuildContext context) {
    showFolioSheet<void>(
      context: context,
      maxHeightFactor: 0.8,
      builder: (context) {
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          children: [
            Text(folioT(context, 'work.contentRating'), style: folioDisplay(size: 20, color: FolioColors.ink)),
            SizedBox(height: 4),
            Text(folioT(context, 'work.ratingCount', {'n': items.length}), style: _caption(size: 13, color: FolioColors.inkFaint)),
            const SizedBox(height: 14),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 180,
                mainAxisExtent: 72,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
              ),
              itemCount: items.length,
              itemBuilder: (context, index) => _ContentRatingCard(item: items[index]),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final preview = items.take(_previewCount).toList();
    final hasMore = items.length > _previewCount;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(folioT(context, 'work.ratingsHeading', {'n': items.length}), style: folioDisplay(size: 18, color: FolioColors.copper)),
        const SizedBox(height: 12),
        SizedBox(
          height: 72,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: preview.length + (hasMore ? 1 : 0),
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              if (index >= preview.length) {
                return SizedBox(
                  width: _cardWidth,
                  child: Material(
                    color: const Color(0x14D4A574),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: const BorderSide(color: FolioColors.lineStrong),
                    ),
                    child: InkWell(
                      onTap: () => _openAll(context),
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(folioT(context, 'common.all'), style: _caption(size: 15, color: FolioColors.copper).copyWith(fontWeight: FontWeight.w700)),
                            SizedBox(height: 4),
                            Text(folioT(context, 'work.ratingCount', {'n': items.length}), style: _caption(size: 12, color: FolioColors.inkFaint)),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }
              return SizedBox(width: _cardWidth, child: _ContentRatingCard(item: preview[index]));
            },
          ),
        ),
      ],
    );
  }
}

class _ContentRatingCard extends StatelessWidget {
  const _ContentRatingCard({required this.item});

  final ContentRating item;

  @override
  Widget build(BuildContext context) {
    final flag = contentRatingFlagCode(item.countryCode);
    final base = ProviderScope.containerOf(context).read(apiClientProvider).baseUrl?.replaceAll(RegExp(r'/+$'), '');
    final flagUrl = flag.isEmpty || base == null || base.isEmpty ? null : '$base/assets/flags/$flag.svg';
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: const Color(0x0AF2EFE8),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: FolioColors.lineStrong),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (flagUrl != null) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: SvgPicture.network(
                    flagUrl,
                    width: 18,
                    height: 13,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: Text(
                  contentRatingCountry(item.countryCode),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _caption(size: 12, color: FolioColors.inkFaint),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            item.rating.trim(),
            style: _caption(size: 15, color: FolioColors.ink).copyWith(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _ExternalIdGrid extends StatelessWidget {
  const _ExternalIdGrid({required this.items, required this.kind});

  final List<WorkExternalId> items;
  final String kind;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 10.0;
        final columns = constraints.maxWidth >= 340 ? 2 : 1;
        final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final item in items)
              SizedBox(
                width: width,
                child: _ExternalIdTile(item: item, kind: kind),
              ),
          ],
        );
      },
    );
  }
}

class _ExternalIdTile extends StatelessWidget {
  const _ExternalIdTile({required this.item, required this.kind});

  final WorkExternalId item;
  final String kind;

  @override
  Widget build(BuildContext context) {
    final href = item.urlFor(kind);
    final logo = item.logoAsset;
    final tile = Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: const Color(0x0AF2EFE8),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: FolioColors.lineStrong),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 28,
            height: 28,
            child: Center(
              child: logo == null
                  ? Text(
                      item.title.characters.isEmpty ? '?' : item.title.characters.first,
                      style: _caption(color: FolioColors.ink, size: 14),
                    )
                  : logo.endsWith('.svg')
                      ? SvgPicture.asset(logo, height: 18)
                      : Image.asset(logo, height: 18),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: _caption(size: 12)),
                const SizedBox(height: 2),
                Text(
                  item.externalId,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _caption(
                    color: href != null ? FolioColors.teal : FolioColors.ink,
                    size: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    if (href == null) return tile;
    return GestureDetector(
      onTap: () => _openExternal(href),
      child: tile,
    );
  }
}

class _ChipRail extends StatelessWidget {
  const _ChipRail({required this.items});

  final List<({String label, String subtitle})> items;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 54,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final item = items[index];
          final subtitle = item.subtitle.trim();
          final showSubtitle = subtitle.isNotEmpty && subtitle != item.label;
          return Align(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0x0AF2EFE8),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: FolioColors.lineStrong),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: _caption(size: 13, color: FolioColors.ink)),
                  if (showSubtitle)
                    Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: _caption(size: 11)),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.label, {this.accent = false});

  final String label;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: accent ? const Color(0x145FB3A8) : const Color(0x0AF2EFE8),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: accent ? const Color(0x665FB3A8) : FolioColors.lineStrong),
      ),
      child: Text(label, style: _caption(size: 13, color: accent ? FolioColors.teal : FolioColors.inkMuted)),
    );
  }
}

const _keywordPreviewLimit = 10;

class _KeywordWrap extends StatelessWidget {
  const _KeywordWrap({required this.keywords});

  final List<WorkKeyword> keywords;

  @override
  Widget build(BuildContext context) {
    final overflow = keywords.length > _keywordPreviewLimit;
    final visible = overflow ? keywords.take(_keywordPreviewLimit).toList() : keywords;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final keyword in visible) _Chip(keyword.name),
        if (overflow)
          GestureDetector(
            onTap: () => _showKeywordsSheet(context, keywords),
            child: _Chip(folioT(context, 'common.more'), accent: true),
          ),
      ],
    );
  }
}

void _showKeywordsSheet(BuildContext context, List<WorkKeyword> keywords) {
  showFolioSheet<void>(
    context: context,
    builder: (context) {
      final maxH = MediaQuery.sizeOf(context).height * 0.55;
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(folioT(context, 'work.keywordsHeading', {'n': keywords.length}), style: folioDisplay(size: 20, color: FolioColors.copper)),
              const SizedBox(height: 14),
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: maxH),
                child: SingleChildScrollView(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [for (final keyword in keywords) _Chip(keyword.name)],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _CompanyRail extends StatelessWidget {
  const _CompanyRail({required this.companies});

  final List<WorkCompany> companies;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: companies.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, index) => _CompanyTile(company: companies[index]),
      ),
    );
  }
}

class _CompanyTile extends StatelessWidget {
  const _CompanyTile({required this.company});

  final WorkCompany company;

  @override
  Widget build(BuildContext context) {
    final hasLogo = company.logoUrl != null && company.logoUrl!.trim().isNotEmpty;
    final initial = company.name.characters.isEmpty ? '·' : company.name.characters.first;
    final href = company.href;
    final tile = Container(
      width: 176,
      padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
      decoration: BoxDecoration(
        color: const Color(0x0AF2EFE8),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: FolioColors.lineStrong),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: ColoredBox(
              color: const Color(0x0AF2EFE8),
              child: SizedBox(
                width: 40,
                height: 40,
                child: hasLogo
                    ? Padding(
                        padding: const EdgeInsets.all(5),
                        child: CachedNetworkImage(
                          imageUrl: resolveFolioImageUrl(context, company.logoUrl, kind: ImageSizeKind.logo) ?? company.logoUrl!,
                          fit: BoxFit.contain,
                          memCacheWidth: folioMemCachePx(context, 40),
                          fadeInDuration: Duration.zero,
                          fadeOutDuration: Duration.zero,
                          placeholder: (_, _) => PosterImage.placeholder(),
                          errorWidget: (_, _, _) => Center(
                            child: Text(initial, style: _caption(color: FolioColors.ink, size: 15)),
                          ),
                        ),
                      )
                    : Center(child: Text(initial, style: _caption(color: FolioColors.ink, size: 15))),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  company.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _caption(color: FolioColors.ink, size: 13),
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    company.roleLabel,
                    if (company.originCountry != null && company.originCountry!.trim().isNotEmpty)
                      company.originCountry!.trim(),
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _caption(size: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    if (href == null) return tile;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _openExternal(href),
        borderRadius: BorderRadius.circular(12),
        child: tile,
      ),
    );
  }
}

class _VideoRail extends StatelessWidget {
  const _VideoRail({required this.videos});

  final List<WorkVideo> videos;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 128,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: videos.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final video = videos[index];
          final thumb = video.thumbnailUrl;
          final card = SizedBox(
            width: 196,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ColoredBox(
                          color: FolioColors.bgPanel,
                          child: thumb == null
                              ? const Center(child: Icon(Icons.play_circle_outline, color: FolioColors.inkMuted, size: 36))
                              : CachedNetworkImage(
                                  imageUrl: resolveFolioImageUrl(context, thumb) ?? thumb,
                                  fit: BoxFit.cover,
                                  memCacheWidth: folioMemCachePx(context, 196),
                                  fadeInDuration: Duration.zero,
                                  fadeOutDuration: Duration.zero,
                                  placeholder: (_, _) => PosterImage.placeholder(),
                                  errorWidget: (_, _, _) => const Center(
                                    child: Icon(Icons.play_circle_outline, color: FolioColors.inkMuted, size: 36),
                                  ),
                                ),
                        ),
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Color(0x00080A0E), Color(0x88080A0E)],
                            ),
                          ),
                        ),
                        const Center(
                          child: Icon(Icons.play_circle_fill, color: Color(0xE6F2EFE8), size: 40),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  video.heading,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _caption(color: FolioColors.ink, size: 13),
                ),
                Text(
                  video.meta,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _caption(size: 11),
                ),
              ],
            ),
          );
          if (video.url == null) return card;
          return GestureDetector(
            onTap: () => _openExternal(video.url!),
            child: card,
          );
        },
      ),
    );
  }
}

class _ArtworkGroups extends StatelessWidget {
  const _ArtworkGroups({required this.groups});

  final List<({String kind, List<WorkArtwork> items})> groups;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final group in groups) ...[
          Text(artworkKindLabel(group.kind), style: _caption(color: FolioColors.ink, size: 13)),
          const SizedBox(height: 8),
          SizedBox(
            height: _artHeight(group.kind),
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: group.items.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final art = group.items[index];
                final logo = group.kind == 'logo';
                return GestureDetector(
                  onLongPress: () => saveArtworkToGallery(context, art.remoteUrl),
                  child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: ColoredBox(
                    color: logo ? const Color(0x1AF2EFE8) : Colors.transparent,
                    child: SizedBox(
                      width: _artWidth(group.kind),
                      child: Padding(
                        padding: EdgeInsets.all(logo ? 8 : 0),
                        child: CachedNetworkImage(
                          imageUrl: resolveFolioImageUrl(
                                context,
                                art.remoteUrl,
                                kind: sizeKindFromArtwork(group.kind),
                              ) ??
                              art.remoteUrl,
                          fit: logo ? BoxFit.contain : BoxFit.cover,
                          memCacheWidth: folioMemCachePx(context, _artWidth(group.kind)),
                          fadeInDuration: Duration.zero,
                          fadeOutDuration: Duration.zero,
                          placeholder: (_, _) => PosterImage.placeholder(),
                          errorWidget: (_, _, _) => PosterImage.placeholder(),
                        ),
                      ),
                    ),
                  ),
                ),
                );
              },
            ),
          ),
          const SizedBox(height: 14),
        ],
      ],
    );
  }

  double _artWidth(String kind) {
    switch (kind) {
      case 'backdrop':
      case 'still':
      case 'collection_backdrop':
        return 168;
      case 'logo':
        return 120;
      default:
        return 96;
    }
  }

  double _artHeight(String kind) {
    switch (kind) {
      case 'backdrop':
      case 'still':
      case 'collection_backdrop':
        return 94;
      case 'logo':
        return 64;
      default:
        return 144;
    }
  }
}


import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:folio/api/entity/models.dart';
import 'package:folio/i18n/folio_i18n.dart';
import 'package:folio/play/play_continue.dart';
import 'package:folio/play/play_library.dart';
import 'package:folio/theme/folio_theme.dart';
import 'package:folio/tv/tv_focus.dart';
import 'package:folio/router/router_path.dart';
import 'package:folio/tv/tv_mode.dart';
import 'package:folio/widget/folio_widgets.dart';
import 'package:folio/widget/rating_chip.dart';
import 'package:folio/work/season_ui_state.dart';
import 'package:folio/work/work_ui_state.dart';
import 'package:folio/work/season_view_model.dart';
import 'package:folio/work/work_view_model.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class TvWorkPage extends ConsumerStatefulWidget {
  const TvWorkPage({super.key, required this.id});

  final int id;

  @override
  ConsumerState<TvWorkPage> createState() => _TvWorkPageState();
}

class _TvWorkPageState extends ConsumerState<TvWorkPage> {
  int? _seasonNumber;

  @override
  Widget build(BuildContext context) {
    ref.watch(folioI18nProvider);
    final ui = ref.watch(workProvider(widget.id));
    final work = ui.work;
    return FolioBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: work == null
            ? Padding(
                padding: tvOverscan(context),
                child: ui.loading
                    ? const Center(child: FolioLoading())
                    : Center(
                        child: Text(
                          ui.error ?? folioT(context, 'common.tryLater'),
                          style: const TextStyle(color: FolioColors.inkMuted),
                        ),
                      ),
              )
            : _stage(work, ui),
      ),
    );
  }

  Widget _stage(WorkDetail work, WorkUiState ui) {
    final progress = ui.progress;
    final inset = tvOverscan(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        PosterImage(
          url: work.backdropUrl ?? work.posterUrl,
          fallback: work.displayTitle,
          adult: work.adult,
          fit: BoxFit.cover,
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [Color(0xE6080A0E), Color(0x99080A0E), Color(0x33080A0E)],
              stops: [0, 0.42, 1],
            ),
          ),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: [Color(0xF2080A0E), Color(0x00080A0E)],
              stops: [0, 0.55],
            ),
          ),
        ),
        Padding(
          padding: inset,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TvFocus(
                borderRadius: BorderRadius.circular(22),
                scale: 1.06,
                onPressed: () {
                  if (context.canPop()) {
                    context.pop();
                  } else {
                    context.go(RouterPath.home);
                  }
                },
                child: Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0x99080A0E),
                    border: Border.all(color: FolioColors.lineStrong),
                  ),
                  child: const Icon(Icons.arrow_back_rounded, color: FolioColors.ink, size: 22),
                ),
              ),
              const SizedBox(height: 18),
              Expanded(child: _billboard(work, ui)),
              if (work.isSeries) _seriesRail(work, progress),
            ],
          ),
        ),
      ],
    );
  }

  Widget _billboard(WorkDetail work, WorkUiState ui) {
    final progress = ui.progress;
    final continuing = progress != null && (progress.resumePositionMs ?? 0) > 0 && !progress.completed;
    final meta = [
      if (work.year != null) '${work.year}',
      work.isSeries ? folioT(context, 'common.series') : folioT(context, 'common.movie'),
      if (work.runtimeMinutes != null) folioT(context, 'common.minutes', {'n': work.runtimeMinutes!}),
      ...work.genres.take(3),
    ].join('  ·  ');
    final resume = continuing && progress.resumePositionMs != null
        ? [
            if (progress.episodeLabel.isNotEmpty) progress.episodeLabel,
            folioT(context, 'player.resumeAt', {'time': formatPlaybackClock(progress.resumePositionMs!)}),
          ].join(' · ')
        : null;
    final overview = _overviewOf(work);
    final versions = work.files;
    return Align(
      alignment: Alignment.bottomLeft,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          SizedBox(
            height: 360,
            child: AspectRatio(
              aspectRatio: 2 / 3,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: const [
                    BoxShadow(color: Color(0x99000000), blurRadius: 28, offset: Offset(0, 14)),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: PosterImage(
                    url: work.posterUrl ?? work.backdropUrl,
                    fallback: work.displayTitle,
                    adult: work.adult,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 28),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    work.displayTitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: folioDisplay(size: 36, weight: FontWeight.w500),
                  ),
                  if (work.tagline != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      work.tagline!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: FolioColors.copper, fontSize: 15, fontStyle: FontStyle.italic),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Text(meta, style: const TextStyle(color: FolioColors.inkMuted, fontSize: 14, height: 1.35)),
                  if (work.sortedRatings.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final rating in work.sortedRatings.take(4)) RatingChip(rating: rating, compact: true),
                      ],
                    ),
                  ],
                  if (overview != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      overview,
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Color(0xE6F2EFE8), fontSize: 16, height: 1.55),
                    ),
                  ],
                  if (resume != null) ...[
                    const SizedBox(height: 8),
                    Text(resume, style: const TextStyle(color: FolioColors.inkFaint, fontSize: 13)),
                  ],
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      TvFocus(
                        autofocus: true,
                        onPressed: () => _play(work, progress),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
                          decoration: BoxDecoration(color: FolioColors.copper, borderRadius: BorderRadius.circular(10)),
                          child: Text(
                            continuing ? folioT(context, 'work.continueWatching') : folioT(context, 'common.play'),
                            style: const TextStyle(color: Color(0xFF1A1208), fontWeight: FontWeight.w700, fontSize: 16),
                          ),
                        ),
                      ),
                      TvFocus(
                        onPressed: ui.savingWant
                            ? null
                            : () => ref.read(workProvider(work.id).notifier).setWanted(!ui.wanted),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                          decoration: BoxDecoration(
                            color: ui.wanted ? FolioColors.copperSoft : const Color(0x66080A0E),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: ui.wanted ? const Color(0x73D4A574) : FolioColors.lineStrong),
                          ),
                          child: Text(
                            ui.wanted ? folioT(context, 'wall.wanted') : folioT(context, 'wall.wantToWatch'),
                            style: TextStyle(
                              color: ui.wanted ? FolioColors.copper : FolioColors.ink,
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                            ),
                          ),
                        ),
                      ),
                      if (!work.isSeries && versions.length > 1)
                        for (final file in versions)
                          TvFocus(
                            onPressed: () => playLibraryFile(
                              context,
                              ref,
                              fileId: file.id,
                              fileName: file.fileName,
                              posterUrl: work.posterUrl ?? work.backdropUrl,
                              meta: PlaybackPrepareMeta.fromWork(work),
                            ),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              decoration: BoxDecoration(
                                color: const Color(0x66080A0E),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: FolioColors.lineStrong),
                              ),
                              child: Text(
                                _versionLabel(file),
                                style: const TextStyle(color: FolioColors.inkMuted, fontWeight: FontWeight.w600, fontSize: 13),
                              ),
                            ),
                          ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String? _overviewOf(WorkDetail work) {
    final primary = work.overview?.trim();
    if (primary != null && primary.isNotEmpty) return primary;
    for (final item in work.translations) {
      final text = item.overview?.trim();
      if (text != null && text.isNotEmpty) return text;
    }
    return null;
  }

  Widget _seriesRail(WorkDetail work, PlaybackProgress? progress) {
    final seasons = work.seasons.where((s) => s.localEpisodeCount > 0).toList()
      ..sort((a, b) => a.seasonNumber.compareTo(b.seasonNumber));
    if (seasons.isEmpty) return const SizedBox.shrink();
    final selected = _seasonNumber ?? progress?.seasonNumber ?? seasons.first.seasonNumber;
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: seasons.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final season = seasons[index];
                final on = season.seasonNumber == selected;
                return TvFocus(
                  onPressed: () => setState(() => _seasonNumber = season.seasonNumber),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: on ? FolioColors.copperSoft : const Color(0x66080A0E),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      folioT(context, 'common.seasonN', {'n': season.seasonNumber}),
                      style: TextStyle(color: on ? FolioColors.copper : FolioColors.inkMuted, fontWeight: FontWeight.w600),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 176,
            child: _EpisodeRail(work: work, seasonNumber: selected),
          ),
        ],
      ),
    );
  }

  String _versionLabel(LibraryFileBrief file) {
    final parts = [
      if (file.videoHeight != null) '${file.videoHeight}p',
      if (file.videoDynamicRange != null && file.videoDynamicRange!.trim().isNotEmpty) file.videoDynamicRange!.trim().toUpperCase(),
      if (file.videoCodec != null && file.videoCodec!.trim().isNotEmpty) file.videoCodec!.trim().toUpperCase(),
    ];
    if (parts.isEmpty) return folioT(context, 'player.qualityOriginal');
    return parts.join(' · ');
  }

  Future<void> _play(WorkDetail work, PlaybackProgress? progress) async {
    if (progress != null && progress.libraryFileId > 0) {
      await playWorkDetail(context, ref, work, progress: progress);
      return;
    }
    if (!work.isSeries) {
      if (work.files.isEmpty) {
        _toast(folioT(context, 'tv.noPlayable'));
        return;
      }
      await playLibraryFile(
        context,
        ref,
        fileId: work.files.first.id,
        fileName: work.files.first.fileName,
        posterUrl: work.posterUrl ?? work.backdropUrl,
        meta: PlaybackPrepareMeta.fromWork(work),
      );
      return;
    }
    await playWorkDetail(context, ref, work);
  }

  void _toast(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }
}

class _EpisodeRail extends ConsumerWidget {
  const _EpisodeRail({required this.work, required this.seasonNumber});

  final WorkDetail work;
  final int seasonNumber;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ui = ref.watch(seasonProvider(SeasonKey(work.id, seasonNumber)));
    if (ui.loading && ui.detail == null) {
      return const Center(child: FolioLoading());
    }
    final episodes = ui.detail?.episodes.where((row) => row.files.isNotEmpty).toList() ?? const [];
    if (episodes.isEmpty) {
      return Center(child: Text(folioT(context, 'tv.noPlayable'), style: const TextStyle(color: FolioColors.inkMuted)));
    }
    return ListView.separated(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      itemCount: episodes.length,
      separatorBuilder: (_, _) => const SizedBox(width: 12),
      itemBuilder: (context, index) {
        final episode = episodes[index];
        return TvFocus(
          onPressed: () => playLibraryFiles(
            context,
            ref,
            episode.files,
            posterUrl: episode.stillUrl ?? work.posterUrl,
            meta: PlaybackPrepareMeta(
              title: episode.heading,
              subtitle: work.displayTitle,
              kindLabel: folioT(context, 'common.series'),
            ),
          ),
          child: SizedBox(
            width: 220,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AspectRatio(
                  aspectRatio: 16 / 9,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: PosterImage(
                      url: episode.stillUrl ?? work.backdropUrl ?? work.posterUrl,
                      fallback: episode.heading,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  episode.heading,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: FolioColors.ink, fontWeight: FontWeight.w600, fontSize: 13),
                ),
                if (episode.runtimeMinutes != null)
                  Text(
                    folioT(context, 'common.minutes', {'n': episode.runtimeMinutes!}),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: FolioColors.inkFaint, fontSize: 11),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

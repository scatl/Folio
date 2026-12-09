import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:folio/api/entity/models.dart';
import 'package:folio/i18n/folio_i18n.dart';
import 'package:folio/router/router_path.dart';
import 'package:folio/tasks/manual_match_page.dart';
import 'package:folio/tasks/tasks_ui_state.dart';
import 'package:folio/tasks/tasks_view_model.dart';
import 'package:folio/theme/folio_theme.dart';
import 'package:folio/widget/dialog/confirm_dialog.dart';
import 'package:folio/widget/folio_widgets.dart';
import 'package:go_router/go_router.dart';


class TasksPage extends ConsumerStatefulWidget {
  const TasksPage({super.key});

  @override
  ConsumerState<TasksPage> createState() => _TasksPageState();
}

class _TasksPageState extends ConsumerState<TasksPage> with SingleTickerProviderStateMixin {
  String _t(String key, [Map<String, Object?> args = const {}]) => ref.read(folioI18nProvider).t(key, args);

  static const _filterValues = ['', 'queued', 'running', 'needs_review', 'failed'];

  List<String> get _filterLabels => [
        _t('common.all'),
        _t('tasks.status.queued'),
        _t('tasks.status.running'),
        _t('tasks.needsReview'),
        _t('tasks.status.failed'),
      ];

  late final TabController _tabs;
  late final List<ScrollController> _scrolls;
  final Set<String> _expandedGroups = {};
  final Map<String, Set<int>> _selectedByGroup = {};

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: _filterValues.length, vsync: this);
    _tabs.addListener(_onTab);
    _scrolls = List.generate(_filterValues.length, (index) {
      final controller = ScrollController();
      controller.addListener(() => _onScroll(index, controller));
      return controller;
    });
  }

  void _onTab() {
    final value = _filterValues[_tabs.index];
    if (ref.read(tasksProvider).status == value) return;
    ref.read(tasksProvider.notifier).setStatus(value);
  }

  void _onScroll(int index, ScrollController controller) {
    if (_tabs.index != index || !controller.hasClients) return;
    final status = _filterValues[index];
    final slice = ref.read(tasksProvider).slice(status);
    if (!slice.hasMore || slice.loading || slice.loadingMore) return;
    if (controller.position.pixels > controller.position.maxScrollExtent - 320) {
      ref.read(tasksProvider.notifier).loadMore(status);
    }
  }

  @override
  void dispose() {
    _tabs.removeListener(_onTab);
    _tabs.dispose();
    for (final controller in _scrolls) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _remove(ScrapeJobRow job) async {
    final ok = await ConfirmDialog.show(
      context,
      title: _t('tasks.deleteTitle'),
      message: _t('tasks.deleteBody', {'name': job.fileName}),
      confirmText: _t('common.delete'),
      destructive: true,
    );
    if (ok == true) await ref.read(tasksProvider.notifier).remove(job);
  }

  Future<void> _match(ScrapeJobRow job) async {
    final choice = await context.push<MatchChoice>(
      RouterPath.manualMatch(job.fileId),
      extra: ManualMatchArgs.fromJob(job),
    );
    if (choice == null || !mounted) return;
    await ref.read(tasksProvider.notifier).confirmMatch(
          job: job,
          fileId: choice.fileId,
          kind: choice.candidate.kind,
          tmdbId: choice.tmdbId,
          year: choice.year,
          season: choice.season,
          episode: choice.episode,
          scope: choice.scope,
          fileIds: choice.fileIds,
        );
  }

  Future<void> _matchSelected(List<ScrapeJobRow> jobs) async {
    if (jobs.isEmpty) return;
    final choice = await context.push<MatchChoice>(
      RouterPath.manualMatch(jobs.first.fileId),
      extra: ManualMatchArgs.fromJobs(jobs, batchSelected: true),
    );
    if (choice == null || !mounted) return;
    await ref.read(tasksProvider.notifier).confirmMatch(
          job: jobs.first,
          fileId: choice.fileId,
          kind: choice.candidate.kind,
          tmdbId: choice.tmdbId,
          year: choice.year,
          season: choice.season,
          episode: choice.episode,
          scope: choice.scope,
          fileIds: choice.fileIds,
        );
  }

  bool _isFoldable(ScrapeJobRow job) => job.matchStatus == 'needs_review' || job.matchStatus == 'failed';

  /// 按文件直接上级目录折叠（Season 01 / Season 02 各一组）。
  String _folderForJob(ScrapeJobRow job) => _parentPath(job.locator);

  String _groupKey(ScrapeJobRow job) {
    final folder = _folderForJob(job);
    return '${job.mediaLibraryId ?? 'none'}::$folder';
  }

  String _groupTitle(String folder, List<ScrapeJobRow> jobs) {
    final name = _folderName(folder);
    final show = _majorityTitle(jobs);
    if (show != null && show.isNotEmpty && name.isNotEmpty && show != name) {
      return '$show · $name';
    }
    if (name.isNotEmpty) return name;
    return show ?? jobs.first.fileName;
  }

  List<_JobGroup> _groups(List<ScrapeJobRow> jobs) {
    final map = <String, _JobGroup>{};
    for (final job in jobs) {
      final folder = _folderForJob(job);
      final key = _groupKey(job);
      final existing = map[key];
      if (existing != null) {
        existing.jobs.add(job);
        continue;
      }
      map[key] = _JobGroup(
        key: key,
        title: _groupTitle(folder, [job]),
        seriesFolder: folder,
        mediaLibraryName: job.mediaLibraryName,
        jobs: [job],
      );
    }
    for (final group in map.values) {
      group.jobs.sort((a, b) {
        final sa = a.parsedSeason ?? 0;
        final sb = b.parsedSeason ?? 0;
        if (sa != sb) return sa.compareTo(sb);
        return (a.parsedEpisode ?? 0).compareTo(b.parsedEpisode ?? 0);
      });
      group.title = _groupTitle(group.seriesFolder, group.jobs);
    }
    return map.values.toList();
  }

  /// 待确认/失败折叠；排队中/执行中单条。「全部」混合两者。
  List<_ListEntry> _listEntries(String status, List<ScrapeJobRow> jobs) {
    if (status == 'needs_review' || status == 'failed') {
      return _groups(jobs).map((group) => _ListEntry.group(group)).toList();
    }
    if (status == 'queued' || status == 'running') {
      return jobs.map((job) => _ListEntry.job(job)).toList();
    }
    final foldable = jobs.where(_isFoldable).toList();
    final groupsByKey = {for (final group in _groups(foldable)) group.key: group};
    final seen = <String>{};
    final entries = <_ListEntry>[];
    for (final job in jobs) {
      if (!_isFoldable(job)) {
        entries.add(_ListEntry.job(job));
        continue;
      }
      final key = _groupKey(job);
      if (!seen.add(key)) continue;
      final group = groupsByKey[key];
      if (group != null) entries.add(_ListEntry.group(group));
    }
    return entries;
  }

  String _parentPath(String locator) {
    final normalized = locator.replaceAll('\\', '/');
    final slash = normalized.lastIndexOf('/');
    return slash <= 0 ? '' : normalized.substring(0, slash);
  }

  String _folderName(String folder) {
    final normalized = folder.replaceAll('\\', '/');
    final slash = normalized.lastIndexOf('/');
    return slash < 0 ? folder : normalized.substring(slash + 1);
  }

  String? _majorityTitle(List<ScrapeJobRow> jobs) {
    final counts = <String, int>{};
    for (final job in jobs) {
      final title = job.parsedTitle?.trim();
      if (title == null || title.isEmpty) continue;
      counts[title] = (counts[title] ?? 0) + 1;
    }
    String? best;
    var bestCount = 0;
    counts.forEach((title, count) {
      if (count > bestCount) {
        best = title;
        bestCount = count;
      }
    });
    return best;
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(folioI18nProvider);
    final ui = ref.watch(tasksProvider);
    final vm = ref.read(tasksProvider.notifier);
    return FolioBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
                child: Row(
                  children: [
                    IconButton(onPressed: () => context.pop(), icon: const Icon(Icons.arrow_back)),
                    Expanded(child: Text(_t('tasks.title'), style: folioDisplay(size: 22, weight: FontWeight.w400))),
                    IconButton(
                      tooltip: _t('common.refresh'),
                      onPressed: ui.loading ? null : () => vm.fetch(0, append: false),
                      icon: FolioRefreshIcon(spinning: ui.loading),
                    ),
                  ],
                ),
              ),
              TabBar(
                controller: _tabs,
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                indicatorSize: TabBarIndicatorSize.tab,
                indicatorWeight: 0,
                indicatorPadding: const EdgeInsets.symmetric(vertical: 6),
                indicator: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0x38D4A574), Color(0x2E5FB3A8)],
                  ),
                ),
                splashFactory: NoSplash.splashFactory,
                overlayColor: const WidgetStatePropertyAll(Colors.transparent),
                labelColor: FolioColors.ink,
                unselectedLabelColor: FolioColors.inkMuted,
                labelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                dividerColor: Colors.transparent,
                tabs: [for (final label in _filterLabels) Tab(text: label)],
              ),
              if (ui.actionError != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(32, 8, 32, 8),
                  child: Text(ref.read(folioI18nProvider).localize(ui.actionError), textAlign: TextAlign.center, style: const TextStyle(color: FolioColors.danger)),
                ),
              Expanded(
                child: TabBarView(
                  controller: _tabs,
                  children: [
                    for (var i = 0; i < _filterValues.length; i++) _list(ui, vm, status: _filterValues[i], scroll: _scrolls[i]),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _list(TasksUiState ui, TasksViewModel vm, {required String status, required ScrollController scroll}) {
    final slice = ui.slice(status);
    if (!slice.loaded && slice.items.isEmpty) {
      if (slice.error != null) {
        return Center(child: EmptyHint(title: _t('error.loadFailed'), body: ref.read(folioI18nProvider).localize(slice.error), error: true));
      }
      return const Center(child: FolioLoading());
    }
    if (slice.items.isEmpty) {
      return Center(
        child: EmptyHint(title: _t('tasks.emptyTitle'), body: _t('tasks.emptyBody')),
      );
    }
    final entries = _listEntries(status, slice.items);
    return ListView.builder(
      controller: scroll,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: entries.length + (slice.loadingMore ? 1 : 0),
      itemBuilder: (context, index) {
        if (index >= entries.length) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: FolioSpinner()),
          );
        }
        final entry = entries[index];
        final group = entry.group;
        if (group != null) {
          final expanded = _expandedGroups.contains(group.key);
          final selected = _selectedByGroup.putIfAbsent(group.key, () => <int>{});
          final selectable = group.jobs
              .where((job) => job.canManualMatch && job.parsedSeason != null && job.parsedEpisode != null)
              .toList();
          final allSelected = selectable.isNotEmpty && selectable.every((job) => selected.contains(job.fileId));
          return _GroupCard(
            group: group,
            expanded: expanded,
            selectedIds: selected,
            allSelected: allSelected,
            onToggleExpand: () => setState(() {
              if (expanded) {
                _expandedGroups.remove(group.key);
              } else {
                _expandedGroups.add(group.key);
              }
            }),
            onToggleSelectAll: () => setState(() {
              if (allSelected) {
                selected.clear();
              } else {
                selected
                  ..clear()
                  ..addAll(selectable.map((job) => job.fileId));
              }
            }),
            onToggleSelect: (fileId) => setState(() {
              if (selected.contains(fileId)) {
                selected.remove(fileId);
              } else {
                selected.add(fileId);
              }
            }),
            onMatchSelected: () {
              final jobs = group.jobs.where((job) => selected.contains(job.fileId)).toList();
              _matchSelected(jobs);
            },
            onMatch: _match,
            onRetry: vm.retry,
            onDelete: _remove,
            deletingId: ui.deletingId,
            retryingId: ui.retryingId,
          );
        }
        final job = entry.job!;
        return _JobCard(
          job: job,
          deleting: ui.deletingId == job.id,
          retrying: ui.retryingId == job.id,
          onRetry: () => vm.retry(job),
          onMatch: () => _match(job),
          onDelete: () => _remove(job),
        );
      },
    );
  }

}

class _ListEntry {
  const _ListEntry.group(this.group) : job = null;
  const _ListEntry.job(this.job) : group = null;

  final _JobGroup? group;
  final ScrapeJobRow? job;
}

class _JobGroup {
  _JobGroup({
    required this.key,
    required this.title,
    required this.seriesFolder,
    required this.mediaLibraryName,
    required this.jobs,
  });

  final String key;
  String title;
  final String seriesFolder;
  final String? mediaLibraryName;
  final List<ScrapeJobRow> jobs;
}

class _GroupCard extends StatelessWidget {
  const _GroupCard({
    required this.group,
    required this.expanded,
    required this.selectedIds,
    required this.allSelected,
    required this.onToggleExpand,
    required this.onToggleSelectAll,
    required this.onToggleSelect,
    required this.onMatchSelected,
    required this.onMatch,
    required this.onRetry,
    required this.onDelete,
    required this.deletingId,
    required this.retryingId,
  });

  final _JobGroup group;
  final bool expanded;
  final Set<int> selectedIds;
  final bool allSelected;
  final VoidCallback onToggleExpand;
  final VoidCallback onToggleSelectAll;
  final ValueChanged<int> onToggleSelect;
  final VoidCallback onMatchSelected;
  final Future<void> Function(ScrapeJobRow job) onMatch;
  final Future<void> Function(ScrapeJobRow job) onRetry;
  final Future<void> Function(ScrapeJobRow job) onDelete;
  final int? deletingId;
  final int? retryingId;

  @override
  Widget build(BuildContext context) {
    final message = _short(group.jobs.first.lastError ?? group.jobs.first.message);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: const Color(0xCC12151C),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: FolioColors.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: onToggleExpand,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: AnimatedRotation(
                      turns: expanded ? 0.25 : 0,
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOutCubic,
                      child: const Icon(Icons.chevron_right, size: 22, color: FolioColors.inkMuted),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          group.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16, height: 1.25),
                        ),
                        if (expanded) ...[
                          const SizedBox(height: 4),
                          Text(
                            group.seriesFolder,
                            style: const TextStyle(color: FolioColors.inkFaint, fontSize: 12, height: 1.35),
                          ),
                        ],
                        const SizedBox(height: 4),
                        Text(
                          '${folioTranslate('tasks.groupEpisodes', {'n': group.jobs.length})}${message.isEmpty ? '' : ' · ${folioLocalizeMessage(message)}'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: FolioColors.inkMuted, fontSize: 12, height: 1.35),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeInOutCubic,
            alignment: Alignment.topCenter,
            child: expanded
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Divider(height: 1, thickness: 1, color: FolioColors.line),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _actionButton(
                              allSelected ? folioTranslate('tasks.clearSelection') : folioTranslate('tasks.selectAll'),
                              onToggleSelectAll,
                            ),
                            _actionButton(
                              folioTranslate('tasks.matchSelected'),
                              selectedIds.isEmpty ? null : onMatchSelected,
                            ),
                          ],
                        ),
                      ),
                      for (var i = 0; i < group.jobs.length; i++) ...[
                        const Divider(height: 1, thickness: 1, color: FolioColors.line),
                        _EpisodeRow(
                          job: group.jobs[i],
                          selected: selectedIds.contains(group.jobs[i].fileId),
                          deleting: deletingId == group.jobs[i].id,
                          retrying: retryingId == group.jobs[i].id,
                          onToggleSelect: onToggleSelect,
                          onMatch: onMatch,
                          onRetry: onRetry,
                          onDelete: onDelete,
                        ),
                      ],
                    ],
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

class _EpisodeRow extends StatelessWidget {
  const _EpisodeRow({
    required this.job,
    required this.selected,
    required this.deleting,
    required this.retrying,
    required this.onToggleSelect,
    required this.onMatch,
    required this.onRetry,
    required this.onDelete,
  });

  final ScrapeJobRow job;
  final bool selected;
  final bool deleting;
  final bool retrying;
  final ValueChanged<int> onToggleSelect;
  final Future<void> Function(ScrapeJobRow job) onMatch;
  final Future<void> Function(ScrapeJobRow job) onRetry;
  final Future<void> Function(ScrapeJobRow job) onDelete;

  bool get _canSelect => job.canManualMatch && job.parsedSeason != null && job.parsedEpisode != null;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 12, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: FolioCheck(
                  checked: selected,
                  enabled: _canSelect,
                  onTap: () => onToggleSelect(job.fileId),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  job.fileName,
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, height: 1.3),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.only(left: 30),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (job.canRetry)
                  _actionButton(
                    retrying ? folioTranslate('tasks.retrying') : folioTranslate('common.retry'),
                    retrying || deleting ? null : () => onRetry(job),
                  ),
                if (job.canManualMatch)
                  _actionButton(folioTranslate('tasks.manualMatch'), () => onMatch(job)),
                _actionButton(
                  deleting ? folioTranslate('common.deleting') : folioTranslate('common.delete'),
                  !job.canDelete || deleting || retrying ? null : () => onDelete(job),
                  danger: true,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _JobCard extends StatelessWidget {
  const _JobCard({
    required this.job,
    required this.deleting,
    required this.retrying,
    required this.onRetry,
    required this.onMatch,
    required this.onDelete,
  });

  final ScrapeJobRow job;
  final bool deleting;
  final bool retrying;
  final VoidCallback onRetry;
  final VoidCallback onMatch;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final season = job.parsedSeason == null
        ? ''
        : ' · S${job.parsedSeason.toString().padLeft(2, '0')}${job.parsedEpisode == null ? '' : 'E${job.parsedEpisode.toString().padLeft(2, '0')}'}';
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xCC12151C),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: FolioColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            job.parsedTitle?.isNotEmpty == true ? job.parsedTitle! : job.fileName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(job.locator.isEmpty ? job.fileName : job.locator, style: const TextStyle(color: FolioColors.inkFaint, fontSize: 12)),
          if (job.parsedYear != null || season.isNotEmpty)
            Text('${job.parsedYear ?? ''}$season', style: const TextStyle(color: FolioColors.inkMuted, fontSize: 12)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (!_hidesCompleted(job)) _statusChip(job.status, _statusLabel(job.status, folioI18nOf(context))),
              _matchChip(job.matchStatus, _matchLabel(job.matchStatus, folioI18nOf(context))),
              if (_progressText(job, folioI18nOf(context)).isNotEmpty)
                _progressLabel(job, _progressText(job, folioI18nOf(context))),
              if (job.mediaLibraryName != null && job.mediaLibraryName!.trim().isNotEmpty)
                Text(job.mediaLibraryName!, style: const TextStyle(color: FolioColors.inkFaint, fontSize: 13)),
              Text(folioTranslate('tasks.attempts', {'done': job.attempts, 'max': job.maxAttempts}), style: const TextStyle(color: FolioColors.inkFaint, fontSize: 13)),
              if (_short(job.lastError ?? job.message).isNotEmpty)
                Text(
                  folioLocalizeMessage(_short(job.lastError ?? job.message)),
                  style: const TextStyle(color: FolioColors.inkFaint, fontSize: 13, height: 1.4),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (job.canRetry)
                _actionButton(retrying ? folioTranslate('tasks.retrying') : folioTranslate('common.retry'), retrying || deleting ? null : onRetry),
              if (job.canManualMatch) _actionButton(folioTranslate('tasks.manualMatch'), onMatch),
              _actionButton(deleting ? folioTranslate('common.deleting') : folioTranslate('common.delete'), !job.canDelete || deleting || retrying ? null : onDelete, danger: true),
            ],
          ),
        ],
      ),
    );
  }
}

Widget _statusChip(String status, String label) {
  final color = switch (status) {
    'queued' => FolioColors.ink,
    'running' => FolioColors.copper,
    'failed' => FolioColors.danger,
    'succeeded' => FolioColors.teal,
    _ => FolioColors.inkMuted,
  };
  return _chip(label, color);
}

Widget _matchChip(String status, String label) {
  final color = switch (status) {
    'failed' => FolioColors.danger,
    'matched' => FolioColors.teal,
    'needs_review' => FolioColors.copper,
    _ => FolioColors.inkMuted,
  };
  return _chip(label, color);
}

Widget _chip(String text, Color color) {
  return Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: color));
}

Widget _progressLabel(ScrapeJobRow job, String text) {
  final live = job.status == 'queued' || job.status == 'running';
  return Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (live) ...[
        const _LiveDot(),
        const SizedBox(width: 6),
      ],
      Text(
        text,
        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: live ? FolioColors.copper : FolioColors.inkMuted),
      ),
    ],
  );
}

class _LiveDot extends StatefulWidget {
  const _LiveDot();

  @override
  State<_LiveDot> createState() => _LiveDotState();
}

class _LiveDotState extends State<_LiveDot> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final t = Curves.easeOut.transform(_controller.value);
        return Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: FolioColors.copper,
            boxShadow: [
              BoxShadow(
                color: FolioColors.copper.withValues(alpha: 0.45 * (1 - t)),
                blurRadius: 0,
                spreadRadius: 8 * t,
              ),
            ],
          ),
        );
      },
    );
  }
}

Widget _actionButton(String label, VoidCallback? onPressed, {bool danger = false}) {
  final color = danger ? FolioColors.danger : FolioColors.inkMuted;
  return OutlinedButton(
    onPressed: onPressed,
    style: OutlinedButton.styleFrom(
      foregroundColor: color,
      disabledForegroundColor: color.withValues(alpha: 0.45),
      side: BorderSide(color: danger ? const Color(0x73E07A6B) : FolioColors.lineStrong),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
      minimumSize: const Size(0, 36),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      visualDensity: VisualDensity.compact,
      shape: const StadiumBorder(),
      textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, height: 1.2),
    ),
    child: Text(label),
  );
}

bool _hidesCompleted(ScrapeJobRow job) {
  return job.status == 'succeeded' && (job.matchStatus == 'needs_review' || job.matchStatus == 'failed');
}

String _statusLabel(String status, FolioI18nState i18n) {
  switch (status) {
    case 'queued':
      return i18n.t('tasks.status.queued');
    case 'running':
      return i18n.t('tasks.status.running');
    case 'succeeded':
      return i18n.t('tasks.status.succeeded');
    case 'failed':
      return i18n.t('tasks.status.failed');
    default:
      return i18n.localize(status);
  }
}

String _matchLabel(String status, FolioI18nState i18n) {
  switch (status) {
    case 'pending':
      return i18n.t('tasks.match.pending');
    case 'matched':
      return i18n.t('tasks.match.matched');
    case 'needs_review':
      return i18n.t('tasks.match.needsReview');
    case 'failed':
      return i18n.t('tasks.match.failed');
    default:
      return i18n.localize(status);
  }
}

String _progressText(ScrapeJobRow job, FolioI18nState i18n) {
  final progress = job.progress?.trim();
  if (progress != null && progress.isNotEmpty) {
    final shown = i18n.localize(progress);
    if (shown == i18n.t('tasks.needsReview') || shown == i18n.t('scrape.needsReview')) return '';
    if (_hidesCompleted(job) && (shown == i18n.t('tasks.status.succeeded') || shown == i18n.t('common.completed') || shown == i18n.t('scrape.completed'))) {
      return '';
    }
    return shown;
  }
  switch (job.status) {
    case 'queued':
      return i18n.t('tasks.status.waiting');
    case 'running':
      return i18n.t('tasks.status.runningEllipsis');
    case 'succeeded':
      return _hidesCompleted(job) ? '' : i18n.t('tasks.status.succeeded');
    case 'failed':
      return i18n.t('tasks.status.failed');
    default:
      return '';
  }
}

String _short(String? message) {
  if (message == null || message.trim().isEmpty) return '';
  final compact = message.replaceAll(RegExp(r'\s+'), ' ').trim();
  return compact.length > 72 ? '${compact.substring(0, 72)}…' : compact;
}

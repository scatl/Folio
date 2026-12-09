import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:folio/api/api_path.dart';
import 'package:folio/http/api_client.dart';
import 'package:folio/session/session_view_model.dart';
import 'package:folio/settings/auth_security_models.dart';
import 'package:folio/theme/folio_theme.dart';
import 'package:folio/widget/folio_widgets.dart';
import 'package:folio/widget/sheet/blur_modal_bottom_sheet.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rxdart/rxdart.dart';
import 'package:folio/i18n/folio_i18n.dart';

final loginLogsProvider = NotifierProvider.autoDispose<LoginLogsViewModel, LoginLogsState>(
  LoginLogsViewModel.new,
);

class LoginLogsState {
  const LoginLogsState({
    this.loading = true,
    this.loadingMore = false,
    this.items = const [],
    this.page = 0,
    this.totalPages = 1,
    this.query = '',
    this.successFilter,
    this.error,
  });

  final bool loading;
  final bool loadingMore;
  final List<AuthLoginLog> items;
  final int page;
  final int totalPages;
  final String query;
  /// null = 全部，true/false = 成功/失败
  final bool? successFilter;
  final String? error;

  bool get hasMore => page + 1 < totalPages;

  bool get filterActive => successFilter != null;

  LoginLogsState copyWith({
    bool? loading,
    bool? loadingMore,
    List<AuthLoginLog>? items,
    int? page,
    int? totalPages,
    String? query,
    Object? successFilter = _keep,
    Object? error = _keep,
  }) {
    return LoginLogsState(
      loading: loading ?? this.loading,
      loadingMore: loadingMore ?? this.loadingMore,
      items: items ?? this.items,
      page: page ?? this.page,
      totalPages: totalPages ?? this.totalPages,
      query: query ?? this.query,
      successFilter: successFilter == _keep ? this.successFilter : successFilter as bool?,
      error: error == _keep ? this.error : error as String?,
    );
  }
}

const _keep = Object();

class LoginLogsViewModel extends Notifier<LoginLogsState> {
  final _queries = PublishSubject<({String q, bool immediate})>();
  StreamSubscription<({String q, bool immediate})>? _querySub;
  int _fetchGen = 0;

  @override
  LoginLogsState build() {
    _querySub = _queries
        .switchMap((event) {
          if (event.immediate || event.q.isEmpty) return Stream.value(event);
          return TimerStream(event, const Duration(milliseconds: 320));
        })
        .listen((event) {
          if (!ref.mounted) return;
          if (!event.immediate && state.query == event.q) return;
          state = state.copyWith(query: event.q);
          unawaited(reload());
        });
    ref.onDispose(() {
      _querySub?.cancel();
      _queries.close();
    });
    Future.microtask(reload);
    return const LoginLogsState();
  }

  /// 输入即搜；非空 320ms 防抖，清空立刻请求。
  void onQueryChanged(String value) {
    _queries.add((q: value.trim(), immediate: false));
  }

  /// 回车立即搜，并取消尚未触发的防抖。
  void submitQuery(String value) {
    _queries.add((q: value.trim(), immediate: true));
  }

  Future<void> setSuccessFilter(bool? value) async {
    state = state.copyWith(successFilter: value);
    await reload();
  }

  Future<void> reload() async {
    final gen = ++_fetchGen;
    final keep = state.items.isNotEmpty;
    state = state.copyWith(
      loading: !keep,
      error: null,
      page: 0,
      items: keep ? state.items : const [],
    );
    await _fetch(page: 0, append: false, gen: gen);
  }

  Future<void> loadMore() async {
    if (!state.hasMore || state.loadingMore || state.loading) return;
    final gen = _fetchGen;
    state = state.copyWith(loadingMore: true);
    await _fetch(page: state.page + 1, append: true, gen: gen);
  }

  Future<void> _fetch({required int page, required bool append, required int gen}) async {
    try {
      final admin = ref.read(sessionProvider).isAdmin;
      final query = <String, dynamic>{'page': page, 'size': 20};
      if (state.query.isNotEmpty) query['q'] = state.query;
      if (state.successFilter != null) query['success'] = state.successFilter;
      final path = admin ? ApiPath.users.loginLogs : ApiPath.auth.loginLogs;
      final result = await ref.read(apiClientProvider).get(
            path,
            queryParameters: query,
            parser: jsonParser(AuthLoginLogPage.fromJson),
          );
      if (!ref.mounted || gen != _fetchGen) return;
      state = state.copyWith(
        loading: false,
        loadingMore: false,
        items: append ? [...state.items, ...result.items] : result.items,
        page: result.page,
        totalPages: result.totalPages,
      );
    } on ApiFailure catch (failure) {
      if (!ref.mounted || gen != _fetchGen) return;
      if (failure.unauthorized) {
        await ref.read(sessionProvider.notifier).signOut();
        return;
      }
      state = state.copyWith(loading: false, loadingMore: false, error: failure.message);
    }
  }
}

class LoginLogsPage extends ConsumerStatefulWidget {
  const LoginLogsPage({super.key});

  @override
  ConsumerState<LoginLogsPage> createState() => _LoginLogsPageState();
}

class _LoginLogsPageState extends ConsumerState<LoginLogsPage>
    with SingleTickerProviderStateMixin {
  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  late final AnimationController _searchAnim;
  bool _fieldOpen = false;

  @override
  void initState() {
    super.initState();
    _searchAnim = AnimationController(vsync: this, duration: const Duration(milliseconds: 320));
  }

  @override
  void dispose() {
    _searchAnim.dispose();
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ui = ref.watch(loginLogsProvider);
    final admin = ref.watch(sessionProvider.select((session) => session.isAdmin));
    return FolioBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
                child: SizedBox(
                  height: 48,
                  child: AnimatedBuilder(
                    animation: _searchAnim,
                    builder: (context, _) {
                      final t = Curves.easeOutCubic.transform(_searchAnim.value);
                      return Row(
                        children: [
                          IconButton(onPressed: () => context.pop(), icon: const Icon(Icons.arrow_back)),
                          Expanded(
                            child: Stack(
                              alignment: Alignment.centerLeft,
                              children: [
                                IgnorePointer(
                                  ignoring: t > 0.4,
                                  child: Opacity(
                                    opacity: (1 - t).clamp(0, 1),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            folioTranslate('loginLogs.title'),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: folioDisplay(size: 22, weight: FontWeight.w400),
                                          ),
                                        ),
                                        IconButton(
                                          tooltip: folioTranslate('wall.search'),
                                          onPressed: _openSearch,
                                          icon: const Icon(Icons.search),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                if (_fieldOpen)
                                  Positioned.fill(
                                    child: IgnorePointer(
                                      ignoring: t < 0.45,
                                      child: Opacity(
                                        opacity: t.clamp(0, 1),
                                        child: Align(
                                          alignment: Alignment.centerRight,
                                          child: ClipRect(
                                            child: Align(
                                              alignment: Alignment.centerRight,
                                              widthFactor: t.clamp(0.001, 1),
                                              child: _searchField(),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: ui.filterActive ? folioTranslate('loginLogs.filterOn') : folioTranslate('loginLogs.filter'),
                            onPressed: _openFilter,
                            icon: Badge(
                              isLabelVisible: ui.filterActive,
                              smallSize: 8,
                              backgroundColor: FolioColors.copper,
                              child: const Icon(Icons.filter_list),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
              Expanded(child: _body(ui, admin: admin)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _searchField() {
    return SizedBox(
      height: 34,
      child: TextField(
        controller: _search,
        focusNode: _searchFocus,
        textInputAction: TextInputAction.search,
        style: const TextStyle(fontSize: 14, height: 1.1),
        decoration: InputDecoration(
          hintText: folioTranslate('loginLogs.searchHint'),
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 0),
          prefixIcon: const Icon(Icons.search, size: 18),
          prefixIconConstraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          suffixIcon: IconButton(
            tooltip: folioTranslate('wall.closeSearch'),
            onPressed: _closeSearch,
            icon: const Icon(Icons.close, size: 18),
            padding: EdgeInsets.zero,
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          ),
          suffixIconConstraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(999),
            borderSide: const BorderSide(color: FolioColors.lineStrong),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(999),
            borderSide: const BorderSide(color: FolioColors.lineStrong),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(999),
            borderSide: const BorderSide(color: FolioColors.copper),
          ),
        ),
        onChanged: (value) => ref.read(loginLogsProvider.notifier).onQueryChanged(value),
        onSubmitted: (value) => ref.read(loginLogsProvider.notifier).submitQuery(value),
      ),
    );
  }

  void _openSearch() {
    setState(() => _fieldOpen = true);
    _searchAnim.forward();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _searchFocus.requestFocus();
    });
  }

  void _closeSearch() {
    _searchFocus.unfocus();
    if (_search.text.isNotEmpty) _search.clear();
    final hadQuery = ref.read(loginLogsProvider).query.isNotEmpty;
    _searchAnim.reverse().whenComplete(() {
      if (mounted) setState(() => _fieldOpen = false);
    });
    if (hadQuery) {
      ref.read(loginLogsProvider.notifier).submitQuery('');
    }
  }

  Future<void> _openFilter() async {
    final current = ref.read(loginLogsProvider).successFilter;
    final picked = await showFolioSheet<_SuccessFilterChoice>(
      context: context,
      maxHeightFactor: 0.42,
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(folioTranslate('loginLogs.filter'), style: folioDisplay(size: 20)),
              SizedBox(height: 6),
              Text(
                folioTranslate('loginLogs.status'),
                style: TextStyle(color: FolioColors.inkMuted, fontSize: 13),
              ),
              SizedBox(height: 10),
              _filterOption(
                label: folioTranslate('logs.level.all'),
                selected: current == null,
                onTap: () => Navigator.pop(context, const _SuccessFilterChoice(null)),
              ),
              _filterOption(
                label: folioTranslate('common.success'),
                selected: current == true,
                onTap: () => Navigator.pop(context, const _SuccessFilterChoice(true)),
              ),
              _filterOption(
                label: folioTranslate('tasks.status.failed'),
                selected: current == false,
                onTap: () => Navigator.pop(context, const _SuccessFilterChoice(false)),
              ),
            ],
          ),
        );
      },
    );
    if (!mounted || picked == null) return;
    await ref.read(loginLogsProvider.notifier).setSuccessFilter(picked.value);
  }

  Widget _filterOption({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(label),
      trailing: selected ? const Icon(Icons.check, color: FolioColors.copper) : null,
      onTap: onTap,
    );
  }

  Widget _body(LoginLogsState ui, {required bool admin}) {
    if (ui.loading && ui.items.isEmpty) {
      return Center(child: FolioLoading(label: folioTranslate('loginLogs.loading')));
    }
    if (ui.error != null && ui.items.isEmpty) {
      return EmptyHint(
        title: folioTranslate('loginLogs.loadTitle'),
        body: ui.error!,
        error: true,
        action: EmptyHintAction(label: folioTranslate('common.retry'), onPressed: () => ref.read(loginLogsProvider.notifier).reload()),
      );
    }
    if (ui.items.isEmpty) {
      return EmptyHint(title: folioTranslate('loginLogs.emptyTitle'), body: folioTranslate('loginLogs.emptyHint'));
    }
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification.metrics.extentAfter < 240) {
          ref.read(loginLogsProvider.notifier).loadMore();
        }
        return false;
      },
      child: RefreshIndicator(
        color: FolioColors.copper,
        backgroundColor: FolioColors.bgSoft,
        onRefresh: () => ref.read(loginLogsProvider.notifier).reload(),
        child: ListView.separated(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          itemCount: ui.items.length + (ui.loadingMore ? 1 : 0),
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            if (index >= ui.items.length) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Center(child: FolioLoading()),
              );
            }
            final log = ui.items[index];
            return DecoratedBox(
              decoration: BoxDecoration(
                color: const Color(0x14FFFFFF),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: FolioColors.lineStrong),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            [
                              log.success ? folioTranslate('common.success') : folioTranslate('common.failure'),
                              if (!log.success &&
                                  log.failureReason != null &&
                                  log.failureReason!.trim().isNotEmpty)
                                log.failureReason!.trim(),
                            ].join(' · '),
                            style: TextStyle(
                              color: log.success ? FolioColors.teal : FolioColors.danger,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          formatLogTime(log.createdAt),
                          style: const TextStyle(color: FolioColors.inkMuted, fontSize: 13),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      [
                        if (admin) log.username,
                        if (log.deviceName != null && log.deviceName!.trim().isNotEmpty) log.deviceName!.trim(),
                        if (log.ip != null && log.ip!.isNotEmpty) 'IP ${log.ip}',
                      ].where((part) => part.isNotEmpty).join(' · '),
                      style: const TextStyle(color: FolioColors.ink, fontSize: 13, height: 1.35),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _SuccessFilterChoice {
  const _SuccessFilterChoice(this.value);

  final bool? value;
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:folio/api/api_path.dart';
import 'package:folio/http/api_client.dart';
import 'package:folio/session/session_view_model.dart';
import 'package:folio/settings/auth_security_models.dart';
import 'package:folio/theme/folio_theme.dart';
import 'package:folio/widget/folio_widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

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
    this.adminAll = false,
    this.usernameFilter = '',
    this.successFilter,
    this.error,
  });

  final bool loading;
  final bool loadingMore;
  final List<AuthLoginLog> items;
  final int page;
  final int totalPages;
  final bool adminAll;
  final String usernameFilter;
  /// null = 全部，true/false = 成功/失败
  final bool? successFilter;
  final String? error;

  bool get hasMore => page + 1 < totalPages;

  LoginLogsState copyWith({
    bool? loading,
    bool? loadingMore,
    List<AuthLoginLog>? items,
    int? page,
    int? totalPages,
    bool? adminAll,
    String? usernameFilter,
    Object? successFilter = _keep,
    Object? error = _keep,
  }) {
    return LoginLogsState(
      loading: loading ?? this.loading,
      loadingMore: loadingMore ?? this.loadingMore,
      items: items ?? this.items,
      page: page ?? this.page,
      totalPages: totalPages ?? this.totalPages,
      adminAll: adminAll ?? this.adminAll,
      usernameFilter: usernameFilter ?? this.usernameFilter,
      successFilter: successFilter == _keep ? this.successFilter : successFilter as bool?,
      error: error == _keep ? this.error : error as String?,
    );
  }
}

const _keep = Object();

class LoginLogsViewModel extends Notifier<LoginLogsState> {
  @override
  LoginLogsState build() {
    Future.microtask(reload);
    return const LoginLogsState();
  }

  Future<void> setAdminAll(bool value) async {
    state = state.copyWith(adminAll: value, usernameFilter: value ? state.usernameFilter : '');
    await reload();
  }

  Future<void> setUsernameFilter(String value) async {
    state = state.copyWith(usernameFilter: value.trim());
    await reload();
  }

  Future<void> setSuccessFilter(bool? value) async {
    state = state.copyWith(successFilter: value);
    await reload();
  }

  Future<void> reload() async {
    state = state.copyWith(loading: true, error: null, items: const [], page: 0);
    await _fetch(page: 0, append: false);
  }

  Future<void> loadMore() async {
    if (!state.hasMore || state.loadingMore || state.loading) return;
    state = state.copyWith(loadingMore: true);
    await _fetch(page: state.page + 1, append: true);
  }

  Future<void> _fetch({required int page, required bool append}) async {
    try {
      final admin = ref.read(sessionProvider).isAdmin;
      final useAll = admin && state.adminAll;
      final query = <String, dynamic>{'page': page, 'size': 20};
      if (useAll && state.usernameFilter.isNotEmpty) {
        query['username'] = state.usernameFilter;
      }
      if (state.successFilter != null) {
        query['success'] = state.successFilter;
      }
      final path = useAll ? ApiPath.users.loginLogs : ApiPath.auth.loginLogs;
      final result = await ref.read(apiClientProvider).get(
            path,
            queryParameters: query,
            parser: jsonParser(AuthLoginLogPage.fromJson),
          );
      if (!ref.mounted) return;
      state = state.copyWith(
        loading: false,
        loadingMore: false,
        items: append ? [...state.items, ...result.items] : result.items,
        page: result.page,
        totalPages: result.totalPages,
      );
    } on ApiFailure catch (failure) {
      if (!ref.mounted) return;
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

class _LoginLogsPageState extends ConsumerState<LoginLogsPage> with SingleTickerProviderStateMixin {
  final _filter = TextEditingController();
  late final TabController _scopeTabs;

  @override
  void initState() {
    super.initState();
    _scopeTabs = TabController(length: 2, vsync: this);
    _scopeTabs.addListener(() {
      if (_scopeTabs.indexIsChanging) return;
      ref.read(loginLogsProvider.notifier).setAdminAll(_scopeTabs.index == 1);
    });
  }

  @override
  void dispose() {
    _scopeTabs.dispose();
    _filter.dispose();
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
                padding: const EdgeInsets.fromLTRB(8, 4, 12, 8),
                child: Row(
                  children: [
                    IconButton(onPressed: () => context.pop(), icon: const Icon(Icons.arrow_back)),
                    Expanded(child: Text('登录记录', style: folioDisplay(size: 22, weight: FontWeight.w400))),
                  ],
                ),
              ),
              if (admin)
                TabBar(
                  controller: _scopeTabs,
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
                  tabs: const [Tab(text: '我的'), Tab(text: '全部用户')],
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: '登录状态',
                          isDense: true,
                          contentPadding: EdgeInsets.fromLTRB(12, 8, 10, 8),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<bool?>(
                            value: ui.successFilter,
                            isExpanded: true,
                            icon: const Padding(
                              padding: EdgeInsets.only(right: 2),
                              child: Icon(Icons.keyboard_arrow_down, size: 22),
                            ),
                            items: const [
                              DropdownMenuItem(value: null, child: Text('全部')),
                              DropdownMenuItem(value: true, child: Text('成功')),
                              DropdownMenuItem(value: false, child: Text('失败')),
                            ],
                            onChanged: (value) => ref.read(loginLogsProvider.notifier).setSuccessFilter(value),
                          ),
                        ),
                      ),
                    ),
                    if (admin && ui.adminAll) ...[
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: _filter,
                          textInputAction: TextInputAction.search,
                          decoration: const InputDecoration(
                            labelText: '用户名',
                            hintText: '按用户名筛选',
                            isDense: true,
                          ),
                          onSubmitted: (value) => ref.read(loginLogsProvider.notifier).setUsernameFilter(value),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Expanded(child: _body(ui)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body(LoginLogsState ui) {
    if (ui.loading) {
      return const Center(child: FolioLoading(label: '正在加载登录记录'));
    }
    if (ui.error != null && ui.items.isEmpty) {
      return EmptyHint(
        title: '无法加载登录记录',
        body: ui.error!,
        error: true,
        action: EmptyHintAction(label: '重试', onPressed: () => ref.read(loginLogsProvider.notifier).reload()),
      );
    }
    if (ui.items.isEmpty) {
      return const EmptyHint(title: '还没有登录记录', body: '之后的登录成功与失败会出现在这里。');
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
                              log.success ? '成功' : '失败',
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
                        if (ui.adminAll) log.username,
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

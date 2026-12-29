import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:folio/api/api_path.dart';
import 'package:folio/http/api_client.dart';
import 'package:folio/login/login_page_ui_state.dart';
import 'package:folio/session/session_view_model.dart';

final loginPageProvider =
    NotifierProvider.autoDispose<LoginPageViewModel, LoginPageUiState>(
      LoginPageViewModel.new,
    );

class LoginPageViewModel extends Notifier<LoginPageUiState> {
  int _probe = 0;

  @override
  LoginPageUiState build() => const LoginPageUiState();

  /// 用海报接口探测这台服务器。成功后页面才进入用户名和密码。
  Future<void> probe(String server) async {
    final ticket = ++_probe;
    final trimmed = server.trim();
    if (trimmed.isEmpty) {
      state = state.copyWith(
        serverLink: ServerLink.down,
        error: 'login.serverRequired',
        posters: const [],
      );
      return;
    }
    late final ServerConnection connection;
    try {
      connection = ServerConnection.parse(trimmed);
    } on InvalidServerUrlError {
      state = state.copyWith(
        serverLink: ServerLink.down,
        error: 'login.serverInvalid',
        posters: const [],
      );
      return;
    }
    state = state.copyWith(serverLink: ServerLink.checking, error: null);
    try {
      final urls = await ref
          .read(apiClientProvider)
          .getWithConfig<List<String>>(
            config: connection,
            apiPath: ApiPath.auth.posters,
            parser: (data) {
              if (data is! List) return const <String>[];
              return data
                  .map((item) => item.toString())
                  .where((url) => url.isNotEmpty)
                  .toList();
            },
          );
      if (!_current(ticket)) return;
      ref.read(apiClientProvider).use(connection);
      state = state.copyWith(
        serverLink: ServerLink.up,
        posters: urls,
        error: null,
      );
    } catch (_) {
      if (!_current(ticket)) return;
      state = state.copyWith(
        serverLink: ServerLink.down,
        posters: const [],
        error: 'login.serverUnreachable',
      );
    }
  }

  void noteServerEdited() {
    if (state.serverLink == ServerLink.up || state.error == null) return;
    state = state.copyWith(serverLink: ServerLink.idle, error: null);
  }

  void resetServer() {
    if (state.serverLink == ServerLink.checking) return;
    state = state.copyWith(serverLink: ServerLink.idle, error: null, posters: const []);
  }

  void dismissError() {
    if (state.error == null || state.serverLink == ServerLink.checking) return;
    state = state.copyWith(error: null);
  }

  bool _current(int ticket) => ticket == _probe && ref.mounted;

  Future<void> submit({
    required String server,
    required String username,
    required String password,
  }) async {
    if (state.submitting) return;
    state = state.copyWith(submitting: true, error: null);
    try {
      await ref
          .read(sessionProvider.notifier)
          .signIn(server: server, username: username, password: password);
    } on ApiFailure catch (error) {
      state = state.copyWith(submitting: false, error: error.message);
    } catch (_) {
      state = state.copyWith(submitting: false, error: 'login.failed');
    }
  }
}

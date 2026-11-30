enum ServerLink { idle, checking, up, down }

class LoginPageUiState {
  const LoginPageUiState({
    this.submitting = false,
    this.error,
    this.posters = const [],
    this.serverLink = ServerLink.idle,
  });

  final bool submitting;
  final String? error;
  final List<String> posters;
  final ServerLink serverLink;

  LoginPageUiState copyWith({
    bool? submitting,
    Object? error = _keep,
    List<String>? posters,
    ServerLink? serverLink,
  }) {
    return LoginPageUiState(
      submitting: submitting ?? this.submitting,
      error: error == _keep ? this.error : error as String?,
      posters: posters ?? this.posters,
      serverLink: serverLink ?? this.serverLink,
    );
  }
}

const _keep = Object();

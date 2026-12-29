import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:folio/i18n/folio_i18n.dart';
import 'package:folio/login/login_page_ui_state.dart';
import 'package:folio/login/login_page_view_model.dart';
import 'package:folio/session/session_view_model.dart';
import 'package:folio/theme/folio_theme.dart';
import 'package:folio/tv/tv_focus.dart';
import 'package:folio/tv/tv_mode.dart';
import 'package:folio/widget/folio_widgets.dart';
import 'package:material_ui/material_ui.dart';

class TvLoginPage extends ConsumerStatefulWidget {
  const TvLoginPage({super.key});

  @override
  ConsumerState<TvLoginPage> createState() => _TvLoginPageState();
}

class _TvLoginPageState extends ConsumerState<TvLoginPage> {
  late final TextEditingController _server;
  late final TextEditingController _username;
  late final TextEditingController _password;
  var _showPassword = false;

  @override
  void initState() {
    super.initState();
    final session = ref.read(sessionProvider);
    _server = TextEditingController(text: session.serverUrl);
    _username = TextEditingController(text: session.username);
    _password = TextEditingController();
  }

  @override
  void dispose() {
    _server.dispose();
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(folioI18nProvider);
    final ui = ref.watch(loginPageProvider);
    final credentials = ui.serverLink == ServerLink.up;
    final error = folioLocalize(context, ui.error);
    return FolioBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Padding(
          padding: tvOverscan(context),
          child: Align(
            alignment: Alignment.centerLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  GestureDetector(
                    onLongPress: () => toggleForceTvUi(context, ref),
                    child: Text('Folio', style: folioDisplay(size: 48)),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    folioT(context, 'login.lede'),
                    style: const TextStyle(color: FolioColors.inkMuted, height: 1.45, fontSize: 16),
                  ),
                  const SizedBox(height: 28),
                  if (!credentials) ...[
                    TextField(
                      controller: _server,
                      autofocus: true,
                      keyboardType: TextInputType.url,
                      textInputAction: TextInputAction.done,
                      style: const TextStyle(color: FolioColors.ink, fontSize: 18),
                      decoration: InputDecoration(labelText: folioT(context, 'login.serverHint')),
                      onSubmitted: (_) => _probe(),
                    ),
                    const SizedBox(height: 20),
                    TvFocus(
                      onPressed: ui.serverLink == ServerLink.checking ? null : _probe,
                      child: _ActionLabel(
                        label: ui.serverLink == ServerLink.checking
                            ? folioT(context, 'login.connecting')
                            : folioT(context, 'login.continue'),
                      ),
                    ),
                  ] else ...[
                    TextField(
                      controller: _username,
                      autofocus: true,
                      textInputAction: TextInputAction.next,
                      style: const TextStyle(color: FolioColors.ink, fontSize: 18),
                      decoration: InputDecoration(labelText: folioT(context, 'login.username')),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _password,
                      obscureText: !_showPassword,
                      textInputAction: TextInputAction.done,
                      style: const TextStyle(color: FolioColors.ink, fontSize: 18),
                      decoration: InputDecoration(
                        labelText: folioT(context, 'login.password'),
                        suffixIcon: IconButton(
                          onPressed: () => setState(() => _showPassword = !_showPassword),
                          icon: Icon(_showPassword ? Icons.visibility_off : Icons.visibility),
                        ),
                      ),
                      onSubmitted: (_) => _submit(),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        TvFocus(
                          onPressed: ui.submitting ? null : _backToServer,
                          child: _ActionLabel(label: folioT(context, 'common.back'), ghost: true),
                        ),
                        const SizedBox(width: 16),
                        TvFocus(
                          onPressed: ui.submitting ? null : _submit,
                          child: _ActionLabel(
                            label: ui.submitting ? folioT(context, 'login.submitting') : folioT(context, 'login.submit'),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (error.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text(error, style: const TextStyle(color: FolioColors.copper, height: 1.4)),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _probe() => ref.read(loginPageProvider.notifier).probe(_server.text);

  void _backToServer() {
    ref.read(loginPageProvider.notifier).resetServer();
  }

  void _submit() {
    ref.read(loginPageProvider.notifier).submit(
          server: _server.text,
          username: _username.text,
          password: _password.text,
        );
  }
}

class _ActionLabel extends StatelessWidget {
  const _ActionLabel({required this.label, this.ghost = false});

  final String label;
  final bool ghost;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
      decoration: BoxDecoration(
        color: ghost ? FolioColors.bgSoft : FolioColors.copper,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: ghost ? FolioColors.ink : const Color(0xFF1A1208),
          fontWeight: FontWeight.w700,
          fontSize: 16,
        ),
      ),
    );
  }
}

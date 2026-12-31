import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:folio/api/api_path.dart';
import 'package:folio/api/entity/models.dart';
import 'package:folio/http/api_client.dart';
import 'package:folio/i18n/folio_i18n.dart';
import 'package:folio/i18n/keys.generated.dart';
import 'package:folio/theme/folio_theme.dart';
import 'package:folio/util/ui_locale.dart';
import 'package:folio/widget/dialog/select_dialog.dart';

class SubtitleSearchPanel extends StatefulWidget {
  const SubtitleSearchPanel({
    super.key,
    required this.api,
    required this.fileId,
    required this.onApplied,
    this.showTitle = true,
  });

  final ApiClient api;
  final int fileId;
  final Future<void> Function(String name) onApplied;
  final bool showTitle;

  @override
  State<SubtitleSearchPanel> createState() => _SubtitleSearchPanelState();
}

class _SubtitleSearchPanelState extends State<SubtitleSearchPanel> {
  late String _language = folioAcceptLanguage;
  List<OpenSubtitlesSearchHit> _items = const [];
  OpenSubtitlesSession _session = const OpenSubtitlesSession(loggedIn: false);
  var _loading = true;
  var _loggingIn = false;
  var _needLogin = false;
  int? _downloadingId;
  String? _error;
  OpenSubtitlesSearchHit? _pending;
  final _username = TextEditingController();
  final _password = TextEditingController();

  @override
  void initState() {
    super.initState();
    unawaited(_bootstrap());
  }

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    unawaited(_loadSession());
    await _search();
  }

  Future<void> _loadSession() async {
    try {
      final session = await widget.api.get(
        ApiPath.opensubtitles.session,
        parser: jsonParser(OpenSubtitlesSession.fromJson),
      );
      if (!mounted) return;
      setState(() => _session = session);
    } catch (_) {}
  }

  Future<void> _search() async {
    setState(() {
      _loading = true;
      _error = null;
      _needLogin = false;
    });
    try {
      final result = await widget.api.get(
        ApiPath.libraryFiles.subtitleSearch(widget.fileId),
        queryParameters: {'language': _language},
        parser: jsonParser(OpenSubtitlesSearch.fromJson),
      );
      if (!mounted) return;
      setState(() {
        _items = result.items;
        _loading = false;
      });
    } on ApiFailure catch (failure) {
      if (!mounted) return;
      setState(() {
        _items = const [];
        _loading = false;
        _error = folioLocalizeMessage(failure.message);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _items = const [];
        _loading = false;
        _error = folioTranslate(I18nKeys.errorOpenSubtitlesSearchFailed);
      });
    }
  }

  Future<void> _pickLanguage() async {
    final selected = await FolioSelectDialog.show<String>(
      context,
      title: folioTranslate(I18nKeys.playerSearchLanguage),
      selected: _language,
      options: [
        for (final item in uiLocaleChoices) FolioSelectOption(value: item.$1, label: item.$2),
      ],
    );
    if (selected == null || selected == _language) return;
    setState(() => _language = selected);
    await _search();
  }

  Future<bool> _applyDownload(OpenSubtitlesSearchHit hit) async {
    final result = await widget.api.post(
      ApiPath.libraryFiles.subtitleDownload(widget.fileId),
      data: {'fileId': hit.fileId, 'language': hit.language},
      parser: jsonParser(OpenSubtitlesDownload.fromJson),
    );
    if (result.loginRequired) {
      if (!mounted) return false;
      setState(() {
        _pending = hit;
        _needLogin = true;
      });
      return false;
    }
    final name = result.name?.trim();
    if (name != null && name.isNotEmpty) {
      await widget.onApplied(name);
      return true;
    }
    return false;
  }

  Future<void> _download(OpenSubtitlesSearchHit hit) async {
    setState(() {
      _downloadingId = hit.fileId;
      _error = null;
    });
    try {
      await _applyDownload(hit);
    } on ApiFailure catch (failure) {
      if (!mounted) return;
      setState(() => _error = folioLocalizeMessage(failure.message));
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = folioTranslate(I18nKeys.errorOpenSubtitlesDownloadFailed));
    } finally {
      if (mounted) setState(() => _downloadingId = null);
    }
  }

  Future<void> _login() async {
    if (_username.text.trim().isEmpty || _password.text.isEmpty) return;
    setState(() {
      _loggingIn = true;
      _error = null;
    });
    try {
      final session = await widget.api.post(
        ApiPath.opensubtitles.login,
        data: {
          'username': _username.text.trim(),
          'password': _password.text,
        },
        parser: jsonParser(OpenSubtitlesSession.fromJson),
      );
      _password.clear();
      if (!mounted) return;
      setState(() {
        _session = session;
        _needLogin = false;
        _loggingIn = false;
      });
      final pending = _pending;
      _pending = null;
      if (pending != null) {
        setState(() => _downloadingId = pending.fileId);
        await _applyDownload(pending);
      }
    } on ApiFailure catch (failure) {
      if (!mounted) return;
      setState(() {
        _loggingIn = false;
        _error = folioLocalizeMessage(failure.message);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loggingIn = false;
        _error = folioTranslate(I18nKeys.errorOpenSubtitlesLoginFailed);
      });
    } finally {
      if (mounted) setState(() => _downloadingId = null);
    }
  }

  Future<void> _logout() async {
    try {
      final session = await widget.api.delete(
        ApiPath.opensubtitles.session,
        parser: jsonParser(OpenSubtitlesSession.fromJson),
      );
      if (!mounted) return;
      setState(() => _session = session);
    } catch (_) {
      if (!mounted) return;
      setState(() => _session = const OpenSubtitlesSession(loggedIn: false));
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      shrinkWrap: widget.showTitle,
      padding: const EdgeInsets.only(bottom: 16),
      children: [
        if (widget.showTitle)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
            child: Text(
              folioTranslate(I18nKeys.playerSearchOnline),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
          ),
        ListTile(
          title: Text(folioTranslate(I18nKeys.playerSearchLanguage)),
          subtitle: Text(uiLocaleLabel(_language)),
          trailing: const Icon(Icons.chevron_right, color: FolioColors.inkFaint),
          onTap: _loading ? null : _pickLanguage,
        ),
        if (_loading)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            child: Text(folioTranslate(I18nKeys.playerSearching), style: TextStyle(color: FolioColors.inkMuted)),
          )
        else if (_error != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            child: Text(_error!, style: TextStyle(color: scheme.primary, height: 1.35)),
          )
        else if (_items.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            child: Text(folioTranslate(I18nKeys.playerNoSubtitleResults), style: TextStyle(color: FolioColors.inkMuted)),
          ),
        if (_needLogin) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
            child: Text(
              folioTranslate(I18nKeys.playerOpenSubtitlesLoginHint),
              style: const TextStyle(color: FolioColors.inkMuted, height: 1.4),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
            child: TextField(
              controller: _username,
              autocorrect: false,
              decoration: InputDecoration(hintText: folioTranslate(I18nKeys.loginUsername)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
            child: TextField(
              controller: _password,
              obscureText: true,
              decoration: InputDecoration(hintText: folioTranslate(I18nKeys.loginPassword)),
              onSubmitted: (_) => unawaited(_login()),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
            child: FilledButton(
              onPressed: _loggingIn
                  ? null
                  : () {
                      unawaited(_login());
                    },
              child: Text(
                _loggingIn
                    ? folioTranslate(I18nKeys.loginSubmitting)
                    : folioTranslate(I18nKeys.playerOpenSubtitlesLogin),
              ),
            ),
          ),
        ],
        for (final hit in _items)
          ListTile(
            enabled: _downloadingId == null,
            title: Text(
              _downloadingId == hit.fileId
                  ? folioTranslate(I18nKeys.playerDownloadingSubtitle)
                  : hit.displayTitle,
            ),
            subtitle: Text(
              [
                hit.language,
                folioTranslate(I18nKeys.playerDownloadsN, {'n': hit.downloadCount}),
              ].whereType<String>().where((part) => part.trim().isNotEmpty).join(' · '),
            ),
            onTap: () => unawaited(_download(hit)),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
          child: Text(
            folioTranslate(I18nKeys.playerOpenSubtitlesCredit),
            style: const TextStyle(color: FolioColors.inkFaint, fontSize: 12, height: 1.35),
          ),
        ),
        if (_session.loggedIn)
          ListTile(
            title: Text(folioTranslate(I18nKeys.playerOpenSubtitlesLogout)),
            subtitle: _session.username == null || _session.username!.isEmpty ? null : Text(_session.username!),
            onTap: _logout,
          ),
      ],
    );
  }
}

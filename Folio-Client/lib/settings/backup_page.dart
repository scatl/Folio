import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:folio/api/api_path.dart';
import 'package:folio/api/entity/models.dart';
import 'package:folio/http/api_client.dart';
import 'package:folio/i18n/folio_i18n.dart';
import 'package:folio/router/router_path.dart';
import 'package:folio/session/session_view_model.dart';
import 'package:folio/theme/folio_theme.dart';
import 'package:folio/widget/dialog/confirm_dialog.dart';
import 'package:folio/widget/folio_widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class BackupSettingsPage extends ConsumerWidget {
  const BackupSettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(folioI18nProvider);
    return FolioBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 12, 8),
                child: Row(
                  children: [
                    IconButton(onPressed: () => context.pop(), icon: const Icon(Icons.arrow_back)),
                    Expanded(
                      child: Text(
                        folioT(context, 'settings.backup'),
                        style: folioDisplay(size: 22, weight: FontWeight.w400),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                  children: [
                    Text(
                      folioT(context, 'settings.backupLede'),
                      style: const TextStyle(color: FolioColors.inkMuted, height: 1.5),
                    ),
                    const SizedBox(height: 16),
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: _DownloadBackupButton(),
                    ),
                    const SizedBox(height: 28),
                    Text(folioT(context, 'settings.importBackup'), style: folioDisplay(size: 20, weight: FontWeight.w400)),
                    const SizedBox(height: 12),
                    BackupRestoreForm(
                      onDone: (relogin) => finishBackupRestore(context, ref, relogin),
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

class BackupRestoreForm extends ConsumerStatefulWidget {
  const BackupRestoreForm({super.key, this.onCancel, required this.onDone});

  final VoidCallback? onCancel;
  final Future<void> Function(bool relogin) onDone;

  @override
  ConsumerState<BackupRestoreForm> createState() => _BackupRestoreFormState();
}

class _BackupRestoreFormState extends ConsumerState<BackupRestoreForm> {
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _roots = <_RootField>[];
  var _phase = 0;
  var _busy = false;
  var _workCount = 0;
  var _fileCount = 0;
  String? _token;
  String? _error;

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    for (final root in _roots) {
      root.to.dispose();
    }
    super.dispose();
  }

  String _t(String key, [Map<String, Object?> args = const {}]) => ref.read(folioI18nProvider).t(key, args);

  Future<void> _pick() async {
    if (_busy) return;
    final file = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: const ['zip']);
    if (file == null) return;
    final Uint8List bytes;
    try {
      bytes = await file.readAsBytes();
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = _t('error.backupInvalid'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final form = FormData.fromMap({
        'file': MultipartFile.fromBytes(bytes, filename: file.name.isEmpty ? 'folio-backup.zip' : file.name),
      });
      final data = await ref.read(apiClientProvider).postMultipart(ApiPath.backup.upload, form);
      final token = data['token']?.toString() ?? '';
      if (token.isEmpty) throw const ApiFailure(message: 'error.invalidResponse');
      if (!mounted) return;
      setState(() {
        _token = token;
        _phase = 1;
      });
    } on ApiFailure catch (failure) {
      if (!mounted) return;
      setState(() => _error = failure.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verify() async {
    final token = _token;
    if (token == null || _busy || _username.text.trim().isEmpty || _password.text.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final data = await ref.read(apiClientProvider).post(
            ApiPath.backup.verify,
            data: {
              'token': token,
              'username': _username.text.trim(),
              'password': _password.text,
            },
          );
      if (data is! Map) throw const ApiFailure(message: 'error.invalidResponse');
      final map = Map<String, dynamic>.from(data);
      final roots = (map['roots'] as List?)?.map((item) => item.toString()).toList() ?? const <String>[];
      for (final root in _roots) {
        root.to.dispose();
      }
      _roots
        ..clear()
        ..addAll(roots.map((from) => _RootField(from, TextEditingController(text: from))));
      if (!mounted) return;
      setState(() {
        _workCount = (map['workCount'] as num?)?.toInt() ?? 0;
        _fileCount = (map['fileCount'] as num?)?.toInt() ?? 0;
        _phase = 2;
      });
    } on ApiFailure catch (failure) {
      if (!mounted) return;
      setState(() {
        _error = failure.message;
        _token = null;
        _phase = 0;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirm() async {
    final token = _token;
    if (token == null || _busy) return;
    final ok = await ConfirmDialog.show(
      context,
      title: _t('setup.restoreConfirm'),
      message: _t('setup.restoreConfirmMessage'),
      confirmText: _t('setup.restoreConfirm'),
      destructive: true,
    );
    if (ok != true || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final roots = {for (final root in _roots) root.from: root.to.text.trim()};
      final data = await ref.read(apiClientProvider).post(
            ApiPath.backup.restore,
            data: {'token': token, 'roots': roots},
          );
      if (data is! Map) throw const ApiFailure(message: 'error.invalidResponse');
      final relogin = Map<String, dynamic>.from(data)['relogin'] == true;
      if (!mounted) return;
      await widget.onDone(relogin);
    } on ApiFailure catch (failure) {
      if (!mounted) return;
      setState(() => _error = failure.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _backButton(VoidCallback? onPressed) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: FolioColors.inkMuted,
        side: const BorderSide(color: FolioColors.lineStrong),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      ),
      child: Text(_t('common.back')),
    );
  }

  Widget _pathButton(_RootField root) {
    final label = root.to.text.isEmpty ? _t('setup.pickDirectory') : root.to.text;
    return Material(
      color: const Color(0xB312151C),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: _busy ? null : () => _pickDirectory(root),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: FolioColors.lineStrong),
          ),
          child: Text(label, style: const TextStyle(color: FolioColors.ink, fontSize: 16)),
        ),
      ),
    );
  }

  Future<void> _pickDirectory(_RootField root) async {
    final selected = await showDialog<String>(
      context: context,
      builder: (context) => _DirectoryDialog(initial: root.to.text),
    );
    if (!mounted || selected == null || selected.isEmpty) return;
    setState(() => root.to.text = selected);
  }

  void _backToFile() {
    setState(() {
      _phase = 0;
      _token = null;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(folioI18nProvider);
    final error = _error == null ? null : folioLocalizeMessage(_error!);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_phase == 0) ...[
          Text(_t('setup.restoreLede'), style: const TextStyle(color: FolioColors.inkMuted, height: 1.5)),
          const SizedBox(height: 16),
          Row(
            children: [
              if (widget.onCancel != null) ...[
                _backButton(_busy ? null : widget.onCancel),
                const SizedBox(width: 12),
              ],
              FilledButton(
                onPressed: _busy ? null : _pick,
                child: Text(_busy ? _t('common.loading') : _t('setup.pickBackupFile')),
              ),
            ],
          ),
        ] else if (_phase == 1) ...[
          Text(_t('setup.backupAdminHint'), style: const TextStyle(color: FolioColors.inkMuted, height: 1.5)),
          const SizedBox(height: 16),
          TextField(
            controller: _username,
            decoration: InputDecoration(labelText: _t('setup.backupAdmin')),
            enabled: !_busy,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _password,
            decoration: InputDecoration(labelText: _t('setup.backupPassword')),
            obscureText: true,
            enabled: !_busy,
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _backButton(_busy ? null : _backToFile),
              const SizedBox(width: 12),
              FilledButton(onPressed: _busy ? null : _verify, child: Text(_t('common.next'))),
            ],
          ),
        ] else ...[
          Text(_t('setup.rootsLede'), style: const TextStyle(color: FolioColors.inkMuted, height: 1.5)),
          const SizedBox(height: 8),
          Text(
            '${_t('setup.workCount', {'n': _workCount})} · ${_t('setup.fileCount', {'n': _fileCount})}',
            style: const TextStyle(color: FolioColors.ink),
          ),
          const SizedBox(height: 12),
          for (final root in _roots) ...[
            Text('${_t('setup.rootFrom')} ${root.from}', style: const TextStyle(color: FolioColors.inkMuted, fontSize: 12)),
            const SizedBox(height: 6),
            _pathButton(root),
            const SizedBox(height: 12),
          ],
          Row(
            children: [
              _backButton(_busy ? null : _backToFile),
              const SizedBox(width: 12),
              FilledButton(
                onPressed: _busy ? null : _confirm,
                child: Text(_busy ? _t('setup.restoring') : _t('setup.restoreConfirm')),
              ),
            ],
          ),
        ],
        if (error != null) ...[
          const SizedBox(height: 12),
          Text(error, style: const TextStyle(color: FolioColors.copper, height: 1.4)),
        ],
      ],
    );
  }
}

class _RootField {
  _RootField(this.from, this.to);

  final String from;
  final TextEditingController to;
}

class _DownloadBackupButton extends ConsumerStatefulWidget {
  const _DownloadBackupButton();

  @override
  ConsumerState<_DownloadBackupButton> createState() => _DownloadBackupButtonState();
}

class _DownloadBackupButtonState extends ConsumerState<_DownloadBackupButton> {
  var _busy = false;

  Future<void> _download() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final bytes = await ref.read(apiClientProvider).getBytes(ApiPath.backup.export);
      if (!mounted) return;
      await FilePicker.saveFile(
        dialogTitle: folioT(context, 'settings.exportBackup'),
        fileName: 'folio-backup.zip',
        bytes: bytes,
      );
    } on ApiFailure catch (failure) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(folioLocalizeMessage(failure.message))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: _busy ? null : _download,
      style: FilledButton.styleFrom(
        disabledBackgroundColor: FolioColors.copper,
        disabledForegroundColor: const Color(0xFF1A1208),
      ),
      child: _busy
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF1A1208)),
            )
          : Text(folioT(context, 'settings.exportBackup')),
    );
  }
}

class _DirectoryDialog extends ConsumerStatefulWidget {
  const _DirectoryDialog({required this.initial});

  final String initial;

  @override
  ConsumerState<_DirectoryDialog> createState() => _DirectoryDialogState();
}

class _DirectoryDialogState extends ConsumerState<_DirectoryDialog> {
  BrowseResult? _browse;
  var _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load(widget.initial.trim().isEmpty ? null : widget.initial.trim(), fallback: true);
  }

  Future<void> _load(String? path, {bool fallback = false}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await ref.read(apiClientProvider).get(
            ApiPath.libraries.browse,
            queryParameters: {if (path != null && path.isNotEmpty) 'path': path},
            parser: jsonParser(BrowseResult.fromJson),
          );
      if (mounted) setState(() => _browse = result);
    } on ApiFailure catch (failure) {
      if (fallback && path != null) {
        await _load(null);
        return;
      }
      if (mounted) setState(() => _error = failure.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final path = _browse?.path ?? '';
    final dirs = _browse?.directories ?? const <BrowseEntry>[];
    return Dialog(
      backgroundColor: const Color(0xFF12151C),
      child: SizedBox(
        width: 480,
        height: 520,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(child: Text(folioT(context, 'setup.pickDirectory'), style: folioDisplay(size: 20, weight: FontWeight.w400))),
                  IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      path.isEmpty ? folioT(context, 'library.pathPlaceholder') : path,
                      style: const TextStyle(color: FolioColors.teal, fontSize: 13, height: 1.35),
                    ),
                  ),
                  TextButton(
                    onPressed: _loading || _browse?.parent == null ? null : () => _load(_browse!.parent!.isEmpty ? null : _browse!.parent),
                    child: Text(folioT(context, 'common.up')),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: FolioColors.lineStrong),
                  ),
                  child: _loading && _browse == null
                      ? const Center(child: FolioSpinner())
                      : _error != null
                          ? Padding(
                              padding: const EdgeInsets.all(16),
                              child: Text(folioLocalizeMessage(_error), style: const TextStyle(color: FolioColors.copper)),
                            )
                          : dirs.isEmpty
                              ? Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Text(folioT(context, 'library.noSubdirs'), style: const TextStyle(color: FolioColors.inkMuted)),
                                )
                              : ListView.separated(
                                  padding: const EdgeInsets.all(8),
                                  itemCount: dirs.length,
                                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                                  itemBuilder: (context, index) {
                                    final entry = dirs[index];
                                    return ListTile(
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                      tileColor: const Color(0xB312151C),
                                      leading: const Icon(Icons.folder_rounded, color: FolioColors.inkMuted),
                                      title: Text(entry.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                                      onTap: _loading ? null : () => _load(entry.path),
                                    );
                                  },
                                ),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: path.isEmpty || _loading ? null : () => Navigator.pop(context, path),
                child: Text(folioT(context, 'setup.useDirectory')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> finishBackupRestore(BuildContext context, WidgetRef ref, bool relogin) async {
  if (relogin) {
    await ref.read(sessionProvider.notifier).signOut();
    if (context.mounted) context.go(RouterPath.login);
    return;
  }
  await ref.read(sessionProvider.notifier).reloadProfile();
}

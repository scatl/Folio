import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:folio/api/api_path.dart';
import 'package:folio/api/entity/models.dart';
import 'package:folio/http/api_client.dart';
import 'package:folio/i18n/folio_i18n.dart';
import 'package:folio/theme/folio_theme.dart';
import 'package:folio/widget/folio_nav_icon.dart';
import 'package:folio/widget/folio_widgets.dart';
import 'package:go_router/go_router.dart';

const _libraryIconOptions = <(String, FolioNavGlyph)>[
  ('movie', FolioNavGlyph.movie),
  ('series', FolioNavGlyph.series),
  ('folder', FolioNavGlyph.folder),
  ('star', FolioNavGlyph.star),
  ('disc', FolioNavGlyph.disc),
  ('play', FolioNavGlyph.play),
];

class EditLibraryPage extends ConsumerStatefulWidget {
  const EditLibraryPage({super.key, required this.library});

  final MediaLibrary library;

  @override
  ConsumerState<EditLibraryPage> createState() => _EditLibraryPageState();
}

class _EditLibraryPageState extends ConsumerState<EditLibraryPage> {
  String _t(String key, [Map<String, Object?> args = const {}]) => ref.read(folioI18nProvider).t(key, args);

  late final TextEditingController _name;
  late List<String> _rootPaths;
  late String _icon;
  bool _submitting = false;
  String? _error;
  BrowseResult? _browse;
  bool _browseLoading = true;
  String? _browseError;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.library.name);
    _name.addListener(() {
      if (mounted) setState(() {});
    });
    _rootPaths = List<String>.from(widget.library.rootPaths);
    _icon = normalizeLibraryIcon(widget.library.icon);
    _loadBrowse();
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _loadBrowse([String? path]) async {
    setState(() {
      _browseLoading = true;
      _browseError = null;
    });
    try {
      final result = await ref.read(apiClientProvider).get(
            ApiPath.libraries.browse,
            queryParameters: {if (path != null && path.isNotEmpty) 'path': path},
            parser: jsonParser(BrowseResult.fromJson),
          );
      if (mounted) setState(() => _browse = result);
    } on ApiFailure catch (failure) {
      if (mounted) setState(() => _browseError = failure.message);
    } finally {
      if (mounted) setState(() => _browseLoading = false);
    }
  }

  void _openDir(String path) => _loadBrowse(path);

  void _addCurrent() {
    final path = _browse?.path.trim() ?? '';
    if (path.isEmpty || _rootPaths.contains(path)) return;
    setState(() => _rootPaths = [..._rootPaths, path]);
  }

  void _removeDir(String path) {
    setState(() => _rootPaths = _rootPaths.where((item) => item != path).toList());
  }

  Future<void> _submit() async {
    final name = _name.text.trim();
    if (name.isEmpty || _submitting) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final library = await ref.read(apiClientProvider).put(
            ApiPath.libraries.one(widget.library.id),
            data: {
              'name': name,
              'rootPaths': _rootPaths,
              'icon': _icon,
            },
            parser: jsonParser(MediaLibrary.fromJson),
          );
      if (mounted) context.pop(library);
    } on ApiFailure catch (failure) {
      if (mounted) setState(() => _error = failure.message);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  bool get _canAdd {
    final path = _browse?.path.trim() ?? '';
    return path.isNotEmpty && !_rootPaths.contains(path) && !_submitting;
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(folioI18nProvider);
    final browserHeight = (MediaQuery.sizeOf(context).height * 0.36).clamp(220.0, 360.0);
    return FolioBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 12, 8),
                child: Row(
                  children: [
                    IconButton(onPressed: () => context.pop(), icon: const Icon(Icons.arrow_back)),
                    Expanded(child: Text(_t('wall.editLibrary'), style: folioDisplay(size: 22, weight: FontWeight.w400))),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_t('library.editHint'), style: const TextStyle(color: FolioColors.inkMuted, height: 1.4)),
                      const SizedBox(height: 16),
                      Text(_t('library.nameRequired'), style: const TextStyle(color: FolioColors.inkMuted, fontSize: 13)),
                      const SizedBox(height: 10),
                      TextField(controller: _name, decoration: InputDecoration(hintText: _t('library.nameHint'))),
                      const SizedBox(height: 14),
                      _iconPicker(),
                      const SizedBox(height: 18),
                      Text(_t('library.serverDirs'), style: const TextStyle(color: FolioColors.inkMuted, fontSize: 13)),
                      const SizedBox(height: 10),
                      _rootPathsPanel(),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Text(_t('library.addDir'), style: const TextStyle(color: FolioColors.inkMuted, fontSize: 13)),
                          const Spacer(),
                          _ghostButton(
                            label: _t('library.addDir'),
                            enabled: _canAdd,
                            onTap: _addCurrent,
                          ),
                          const SizedBox(width: 8),
                          _ghostButton(
                            label: _t('common.up'),
                            enabled: !_browseLoading && _browse?.parent != null && !_submitting,
                            onTap: () => _loadBrowse(_browse!.parent!.isEmpty ? null : _browse!.parent),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SizedBox(height: browserHeight, child: _browserPanel()),
                      if (_error != null) ...[
                        const SizedBox(height: 10),
                        Text(ref.read(folioI18nProvider).localize(_error), style: const TextStyle(color: FolioColors.danger)),
                      ],
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: FilledButton(
                  onPressed: _name.text.trim().isEmpty || _submitting ? null : _submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: FolioColors.copper,
                    foregroundColor: const Color(0xFF1A1208),
                    minimumSize: const Size.fromHeight(48),
                  ),
                  child: Text(_submitting ? _t('library.saving') : _t('library.saveChanges')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _rootPathsPanel() {
    if (_rootPaths.isEmpty) {
      return Text(_t('library.noDirs'), style: const TextStyle(color: FolioColors.inkFaint));
    }
    return Column(
      children: [
        for (var index = 0; index < _rootPaths.length; index++) ...[
          if (index > 0) const SizedBox(height: 6),
          DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0xB312151C),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: FolioColors.line),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _rootPaths[index],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: FolioColors.teal, fontSize: 13, height: 1.3),
                    ),
                  ),
                  TextButton(
                    onPressed: _submitting ? null : () => _removeDir(_rootPaths[index]),
                    style: TextButton.styleFrom(
                      foregroundColor: FolioColors.danger,
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      minimumSize: const Size(0, 36),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(_t('library.removeDir'), style: const TextStyle(fontSize: 13)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _iconPicker() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(_t('library.iconAria'), style: const TextStyle(color: FolioColors.inkMuted, fontSize: 13)),
        const SizedBox(height: 10),
        Semantics(
          label: _t('library.iconAria'),
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final option in _libraryIconOptions)
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: _submitting ? null : () => setState(() => _icon = option.$1),
                    borderRadius: BorderRadius.circular(10),
                    child: Semantics(
                      button: true,
                      selected: _icon == option.$1,
                      label: _t(libraryIconLabelKey(option.$1)),
                      child: FolioNavIcon(option.$2, active: _icon == option.$1),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _ghostButton({required String label, required bool enabled, required VoidCallback onTap}) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(999),
        child: Opacity(
          opacity: enabled ? 1 : 0.4,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: FolioColors.line),
            ),
            child: Text(label, style: const TextStyle(color: FolioColors.inkMuted, fontSize: 13)),
          ),
        ),
      ),
    );
  }

  Widget _browserPanel() {
    final browsePath = _browse?.path ?? '';
    final empty = browsePath.isEmpty;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0x590A0C10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: FolioColors.lineStrong, style: BorderStyle.solid),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Icon(
                    Icons.folder_open_rounded,
                    size: 16,
                    color: empty ? FolioColors.inkFaint : FolioColors.teal,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    empty ? _t('library.pathHint') : browsePath,
                    style: TextStyle(
                      color: empty ? FolioColors.inkFaint : FolioColors.teal,
                      fontSize: 13,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, thickness: 1, color: FolioColors.line),
          Expanded(child: _browserBody()),
        ],
      ),
    );
  }

  Widget _browserBody() {
    if (_browseError != null) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Text(ref.read(folioI18nProvider).localize(_browseError), style: const TextStyle(color: FolioColors.danger, height: 1.4)),
      );
    }
    if (_browseLoading && _browse == null) {
      return const Center(child: FolioSpinner());
    }
    final dirs = _browse?.directories ?? const [];
    if (dirs.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Text(_t('library.noSubdirs'), style: const TextStyle(color: FolioColors.inkMuted, height: 1.45)),
      );
    }
    return ListView.separated(
      primary: false,
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
      itemCount: dirs.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final entry = dirs[index];
        final active = _rootPaths.contains(entry.path);
        return Material(
          color: active ? const Color(0x24D4A574) : const Color(0xB312151C),
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: _submitting || _browseLoading ? null : () => _openDir(entry.path),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: active ? const Color(0x73D4A574) : FolioColors.line),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.folder_rounded,
                    size: 20,
                    color: active ? FolioColors.copper : FolioColors.inkMuted,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          entry.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          entry.path,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: FolioColors.inkFaint, fontSize: 12, height: 1.3),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: active ? FolioColors.copper : FolioColors.inkFaint,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

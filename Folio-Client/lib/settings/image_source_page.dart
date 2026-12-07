import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:folio/api/api_path.dart';
import 'package:folio/api/entity/models.dart';
import 'package:folio/http/api_client.dart';
import 'package:folio/session/session_view_model.dart';
import 'package:folio/settings/settings_view_model.dart';
import 'package:folio/theme/folio_theme.dart';
import 'package:folio/util/image_source.dart';
import 'package:folio/widget/dialog/select_dialog.dart';
import 'package:folio/widget/folio_widgets.dart';
import 'package:go_router/go_router.dart';

class ImageSourcePage extends ConsumerStatefulWidget {
  const ImageSourcePage({super.key});

  @override
  ConsumerState<ImageSourcePage> createState() => _ImageSourcePageState();
}

class _ImageSourcePageState extends ConsumerState<ImageSourcePage> {
  late ImageSourceMode _mode;
  late final TextEditingController _custom;

  static const _sizeFields = [
    (kind: ImageSizeKind.poster, label: '海报尺寸'),
    (kind: ImageSizeKind.backdrop, label: '背景尺寸'),
    (kind: ImageSizeKind.still, label: '剧照尺寸'),
    (kind: ImageSizeKind.profile, label: '头像尺寸'),
    (kind: ImageSizeKind.logo, label: 'Logo 尺寸'),
  ];

  @override
  void initState() {
    super.initState();
    _mode = imageSourceMode;
    _custom = TextEditingController(text: imageCustomBase);
    void load() async {
      await loadImageSourcePreference();
      if (!mounted) return;
      setState(() {
        _mode = imageSourceMode;
        _custom.text = imageCustomBase;
      });
    }

    load();
    imageSourceListenable.addListener(_onPrefsChanged);
    Future.microtask(() {
      ref.read(sessionProvider.notifier).refreshImageSizes();
      ref.read(settingsProvider.notifier).ensureImageSizeOptions();
    });
  }

  void _onPrefsChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    imageSourceListenable.removeListener(_onPrefsChanged);
    _custom.dispose();
    super.dispose();
  }

  Future<void> _persist({ImageSourceMode? mode}) async {
    final next = mode ?? _mode;
    await setImageSourcePreference(mode: next, customBase: _custom.text);
    if (!mounted) return;
    setState(() => _mode = next);
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(const SnackBar(content: Text('图片源已更新')));
  }

  Future<void> _pickImageSize(ImageSizeKind kind, String label) async {
    final vm = ref.read(settingsProvider.notifier);
    await vm.ensureImageSizeOptions();
    if (!mounted) return;
    final ui = ref.read(settingsProvider);
    final current = imageSizeValue(kind);
    final selected = await FolioSelectDialog.show<String>(
      context,
      title: label,
      hint: ui.imageSizesLoading
          ? '正在拉取 TMDB 尺寸列表…'
          : '保存在当前账号，换设备也会用同一套尺寸。',
      selected: current,
      options: [
        for (final size in vm.sizeOptionsForLocal(kind.name, current))
          FolioSelectOption(value: size, label: size, mono: true),
      ],
    );
    if (!mounted || selected == null) return;
    final next = UserImageSizes(
      poster: kind == ImageSizeKind.poster ? selected : imageSizeValue(ImageSizeKind.poster),
      backdrop: kind == ImageSizeKind.backdrop ? selected : imageSizeValue(ImageSizeKind.backdrop),
      still: kind == ImageSizeKind.still ? selected : imageSizeValue(ImageSizeKind.still),
      profile: kind == ImageSizeKind.profile ? selected : imageSizeValue(ImageSizeKind.profile),
      logo: kind == ImageSizeKind.logo ? selected : imageSizeValue(ImageSizeKind.logo),
    );
    final messenger = ScaffoldMessenger.of(context);
    try {
      final saved = await ref.read(apiClientProvider).put(
            ApiPath.auth.imageSizes,
            data: next.toJson(),
            parser: jsonParser(UserImageSizes.fromJson),
          );
      applyUserImageSizes(
        poster: saved.poster,
        backdrop: saved.backdrop,
        still: saved.still,
        profile: saved.profile,
        logo: saved.logo,
      );
      if (!mounted) return;
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(const SnackBar(content: Text('图片尺寸已更新')));
    } on ApiFailure catch (failure) {
      if (!mounted) return;
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(SnackBar(content: Text(failure.message)));
    }
  }

  Widget _choice({
    required ImageSourceMode value,
    required String title,
  }) {
    final selected = _mode == value;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => _persist(mode: value),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            FolioRadio(selected: selected, onTap: () => _persist(mode: value)),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  color: selected ? FolioColors.copper : FolioColors.ink,
                  fontSize: 15,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _label(String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 4),
      child: Text(text, style: const TextStyle(color: FolioColors.inkMuted, fontSize: 13)),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Rebuild when TMDB size lists finish loading (orphan hints).
    ref.watch(settingsProvider.select((s) => s.imageSizes?.source));
    final vm = ref.read(settingsProvider.notifier);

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
                    Expanded(child: Text('图片源', style: folioDisplay(size: 22, weight: FontWeight.w400))),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  children: [
                    const Text(
                      '由本机直连图片源。官方使用 images.tmdb.org；自定义填你自己的前缀。',
                      style: TextStyle(color: FolioColors.inkMuted, height: 1.45, fontSize: 13),
                    ),
                    const SizedBox(height: 12),
                    _choice(value: ImageSourceMode.official, title: '官方（images.tmdb.org）'),
                    _choice(value: ImageSourceMode.custom, title: '自定义'),
                    if (_mode == ImageSourceMode.custom) ...[
                      const SizedBox(height: 8),
                      const Text('自定义图片前缀', style: TextStyle(color: FolioColors.inkMuted, fontSize: 12)),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _custom,
                        decoration: const InputDecoration(
                          hintText: defaultCustomImageBase,
                        ),
                        onEditingComplete: _persist,
                        onSubmitted: (_) => _persist(),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        '形如 https://cdn.example.com/t/p/original，改前缀后无需重刮。',
                        style: TextStyle(color: FolioColors.inkFaint, fontSize: 12, height: 1.4),
                      ),
                    ],
                    const SizedBox(height: 22),
                    Text('图片尺寸', style: folioDisplay(size: 18, weight: FontWeight.w500)),
                    const SizedBox(height: 6),
                    const Text(
                      '保存在当前账号，换设备也会用同一套尺寸。',
                      style: TextStyle(color: FolioColors.inkMuted, height: 1.4, fontSize: 13),
                    ),
                    for (final field in _sizeFields) ...[
                      _label(field.label),
                      Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => _pickImageSize(field.kind, field.label),
                          child: InputDecorator(
                            decoration: const InputDecoration(
                              isDense: true,
                              suffixIcon: Icon(Icons.chevron_right, color: FolioColors.inkFaint),
                            ),
                            child: Text(
                              imageSizeValue(field.kind),
                              style: const TextStyle(color: FolioColors.ink, fontSize: 16, height: 1.25),
                            ),
                          ),
                        ),
                      ),
                      if (vm.isOrphanLocalSize(field.kind.name, imageSizeValue(field.kind)))
                        const Padding(
                          padding: EdgeInsets.only(top: 4),
                          child: Text(
                            '当前尺寸已不在 TMDB 最新列表中，建议改选',
                            style: TextStyle(color: FolioColors.danger, fontSize: 12, height: 1.4),
                          ),
                        ),
                    ],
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

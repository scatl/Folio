import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:folio/api/api_path.dart';
import 'package:folio/api/entity/models.dart';
import 'package:folio/http/api_client.dart';
import 'package:folio/session/session_view_model.dart';
import 'package:folio/theme/folio_theme.dart';
import 'package:folio/util/scrape_language.dart';
import 'package:folio/widget/dialog/select_dialog.dart';
import 'package:folio/widget/folio_flow_light.dart';
import 'package:folio/widget/folio_widgets.dart';

class SetupPage extends ConsumerStatefulWidget {
  const SetupPage({super.key});

  @override
  ConsumerState<SetupPage> createState() => _SetupPageState();
}

class _SetupPageState extends ConsumerState<SetupPage> {
  final _tmdbKey = TextEditingController();
  final _omdbKey = TextEditingController();
  final _tvdbKey = TextEditingController();
  final _tvdbPin = TextEditingController();
  String _language = scrapeLanguageChoices.first.$1;
  var _step = 1;
  var _saving = false;
  String? _error;

  @override
  void dispose() {
    _tmdbKey.dispose();
    _omdbKey.dispose();
    _tvdbKey.dispose();
    _tvdbPin.dispose();
    super.dispose();
  }

  Future<void> _pickLanguage() async {
    if (_saving) return;
    final selected = await FolioSelectDialog.show<String>(
      context,
      title: '影库语言',
      hint: '海报墙和详情页的标题、简介会按这个语言显示。选定后不能再改。',
      selected: _language,
      options: [
        for (final item in scrapeLanguageChoices) FolioSelectOption(value: item.$1, label: item.$2),
      ],
    );
    if (!mounted || selected == null) return;
    setState(() => _language = selected);
  }

  void _goNext() {
    if (_step >= 2 || _saving) return;
    setState(() {
      _step = 2;
      _error = null;
    });
  }

  void _goBack() {
    if (_step <= 1 || _saving) return;
    setState(() {
      _step = 1;
      _error = null;
    });
  }

  Future<void> _submit() async {
    final key = _tmdbKey.text.trim();
    if (key.isEmpty || _saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final saved = await ref.read(apiClientProvider).post(
            ApiPath.setup,
            data: {
              'tmdbApiKey': key,
              'tmdbLanguage': _language,
              'omdbApiKey': _omdbKey.text.trim().isEmpty ? null : _omdbKey.text.trim(),
              'tvdbApiKey': _tvdbKey.text.trim().isEmpty ? null : _tvdbKey.text.trim(),
              'tvdbPin': _tvdbPin.text.trim().isEmpty ? null : _tvdbPin.text.trim(),
            },
            parser: jsonParser(AppSettings.fromJson),
          );
      if (!mounted) return;
      final language = saved.tmdbLanguage;
      if (language == null || language.isEmpty) {
        setState(() => _error = '没有保存影库语言');
        return;
      }
      ref.read(sessionProvider.notifier).finishSetup(language);
    } on ApiFailure catch (failure) {
      if (!mounted) return;
      setState(() => _error = failure.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _stepNode(int index, String label) {
    final active = _step == index;
    final done = _step > index;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final duration = reduceMotion ? Duration.zero : const Duration(milliseconds: 280);
    final color = done
        ? FolioColors.teal
        : active
            ? FolioColors.copper
            : FolioColors.inkFaint;
    final fill = done
        ? FolioColors.teal.withValues(alpha: 0.16)
        : active
            ? FolioColors.copperSoft
            : Colors.transparent;
    final border = done
        ? FolioColors.teal.withValues(alpha: 0.55)
        : active
            ? FolioColors.copper.withValues(alpha: 0.7)
            : FolioColors.lineStrong;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedContainer(
          duration: duration,
          curve: Curves.easeOutCubic,
          width: 26,
          height: 26,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: fill,
            shape: BoxShape.circle,
            border: Border.all(color: border),
          ),
          child: AnimatedDefaultTextStyle(
            duration: duration,
            curve: Curves.easeOutCubic,
            style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w700),
            child: Text('$index'),
          ),
        ),
        const SizedBox(width: 8),
        AnimatedDefaultTextStyle(
          duration: duration,
          curve: Curves.easeOutCubic,
          style: TextStyle(
            color: active || done ? FolioColors.ink : FolioColors.inkFaint,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
          child: Text(label),
        ),
      ],
    );
  }

  Widget _stepRail() {
    final done = _step > 1;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final duration = reduceMotion ? Duration.zero : const Duration(milliseconds: 320);
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: SizedBox(
          height: 1,
          child: LayoutBuilder(
            builder: (context, constraints) {
              return Stack(
                alignment: Alignment.centerLeft,
                children: [
                  Container(
                    width: constraints.maxWidth,
                    height: 1,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      color: FolioColors.lineStrong,
                    ),
                  ),
                  AnimatedContainer(
                    duration: duration,
                    curve: Curves.easeOutCubic,
                    width: done ? constraints.maxWidth : 0,
                    height: 1,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      gradient: const LinearGradient(
                        colors: [
                          Color(0xBF5FB3A8),
                          Color(0x8CD4A574),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _languageStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          '先选择影库标题、简介使用的语言。选定后不能再改。',
          style: TextStyle(color: FolioColors.inkMuted, height: 1.5),
        ),
        const SizedBox(height: 20),
        const Text('影库语言', style: TextStyle(color: FolioColors.inkMuted)),
        const SizedBox(height: 6),
        Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: _saving ? null : _pickLanguage,
            child: InputDecorator(
              decoration: const InputDecoration(
                isDense: true,
                suffixIcon: Icon(Icons.chevron_right, color: FolioColors.inkFaint),
              ),
              child: Text(
                scrapeLanguageLabel(_language),
                style: const TextStyle(color: FolioColors.ink, fontSize: 16, height: 1.25),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          '海报墙和详情页会按这个语言显示。',
          style: TextStyle(color: FolioColors.inkFaint, fontSize: 12, height: 1.4),
        ),
        const SizedBox(height: 24),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton(
            onPressed: _goNext,
            child: const Text('下一步'),
          ),
        ),
      ],
    );
  }

  Widget _keysStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          '填写接口密钥。TMDB 必填，其余可稍后在设置里补。',
          style: TextStyle(color: FolioColors.inkMuted, height: 1.5),
        ),
        const SizedBox(height: 20),
        const Text('TMDB API Key', style: TextStyle(color: FolioColors.inkMuted)),
        const SizedBox(height: 6),
        TextField(
          controller: _tmdbKey,
          autocorrect: false,
          style: const TextStyle(color: FolioColors.ink),
          decoration: const InputDecoration(hintText: '可在 themoviedb.org 免费申请'),
        ),
        const SizedBox(height: 16),
        const Text('OMDb API Key', style: TextStyle(color: FolioColors.inkMuted)),
        const SizedBox(height: 6),
        TextField(
          controller: _omdbKey,
          autocorrect: false,
          style: const TextStyle(color: FolioColors.ink),
          decoration: const InputDecoration(hintText: '可选，只补充评分和奖项'),
        ),
        const SizedBox(height: 16),
        const Text('TVDB API Key', style: TextStyle(color: FolioColors.inkMuted)),
        const SizedBox(height: 6),
        TextField(
          controller: _tvdbKey,
          autocorrect: false,
          style: const TextStyle(color: FolioColors.ink),
          decoration: const InputDecoration(hintText: '可选，填写后补充资料，不参与匹配'),
        ),
        const SizedBox(height: 16),
        const Text('TVDB PIN', style: TextStyle(color: FolioColors.inkMuted)),
        const SizedBox(height: 6),
        TextField(
          controller: _tvdbPin,
          autocorrect: false,
          style: const TextStyle(color: FolioColors.ink),
          decoration: const InputDecoration(hintText: '没有可留空'),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(_error!, style: const TextStyle(color: FolioColors.copper)),
        ],
        const SizedBox(height: 24),
        Row(
          children: [
            OutlinedButton(
              onPressed: _saving ? null : _goBack,
              child: const Text('上一步'),
            ),
            const SizedBox(width: 12),
            FilledButton(
              onPressed: _saving ? null : _submit,
              child: Text(_saving ? '正在校验…' : '完成'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _contentCard(Widget child) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xC70C0F14),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: FolioColors.lineStrong),
        boxShadow: const [
          BoxShadow(
            color: Color(0x73000000),
            blurRadius: 40,
            offset: Offset(0, 18),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final admin = ref.watch(sessionProvider).isAdmin;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return FolioBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(
          children: [
            const Positioned.fill(child: FolioFlowLight()),
            SafeArea(
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
                    children: [
                      const Text(
                        'FOLIO',
                        style: TextStyle(
                          color: FolioColors.copper,
                          letterSpacing: 2.4,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        '初始设置',
                        style: TextStyle(color: FolioColors.ink, fontSize: 28, fontWeight: FontWeight.w700),
                      ),
                      if (!admin) ...[
                        const SizedBox(height: 16),
                        _contentCard(
                          const Text(
                            '管理员还没有完成初始设置，请稍后再试。',
                            style: TextStyle(color: FolioColors.inkMuted, height: 1.5),
                          ),
                        ),
                      ] else ...[
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            _stepNode(1, '影库语言'),
                            _stepRail(),
                            _stepNode(2, 'API Key'),
                          ],
                        ),
                        const SizedBox(height: 16),
                        AnimatedSize(
                          duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 420),
                          curve: Curves.easeOutCubic,
                          alignment: Alignment.topCenter,
                          child: KeyedSubtree(
                            key: ValueKey(_step),
                            child: _contentCard(_step == 1 ? _languageStep() : _keysStep()),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

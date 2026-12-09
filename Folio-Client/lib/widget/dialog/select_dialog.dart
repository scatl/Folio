import 'package:folio/i18n/folio_i18n.dart';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:folio/theme/folio_theme.dart';
import 'package:folio/widget/dialog/blur_dialog_scaffold.dart';

class FolioSelectOption<T> {
  const FolioSelectOption({
    required this.value,
    required this.label,
    this.subtitle,
    this.mono = false,
  });

  final T value;
  final String label;
  final String? subtitle;
  final bool mono;
}

/// 标题 + 可滚动列表的选择对话框。
abstract final class FolioSelectDialog {
  /// 单选：点选项即返回；点遮罩返回 `null`。
  static Future<T?> show<T>(
    BuildContext context, {
    required String title,
    required List<FolioSelectOption<T>> options,
    T? selected,
    String? hint,
    bool Function(T a, T b)? equals,
  }) {
    final eq = equals ?? ((a, b) => a == b);
    final current = selected;
    return showFolioDialog<T>(
      context: context,
      builder: (ctx, animation) {
        return BlurDialogScaffold(
          animation: animation,
          onBarrierTap: () => Navigator.of(ctx).pop(),
          panelConstraints: _panelConstraints(ctx),
          panelPadding: _panelPadding,
          child: _SelectPanel<T>(
            title: title,
            hint: hint,
            options: options,
            isSelected: (value) => current != null && eq(current, value),
            onTap: (value) => Navigator.of(ctx).pop(value),
            mode: _SelectMode.single,
          ),
        );
      },
    );
  }

  /// 多选：点「完成」返回当前选中；「清空」项立即返回空列表；点遮罩返回 `null`。
  static Future<List<T>?> showMulti<T>(
    BuildContext context, {
    required String title,
    required List<FolioSelectOption<T>> options,
    List<T> selected = const [],
    String? clearLabel,
    String? doneText,
    bool Function(T a, T b)? equals,
  }) {
    final eq = equals ?? ((a, b) => a == b);
    final picked = List<T>.from(selected);
    return showFolioDialog<List<T>>(
      context: context,
      builder: (ctx, animation) {
        return StatefulBuilder(
          builder: (context, setLocal) {
            return BlurDialogScaffold(
              animation: animation,
              onBarrierTap: () => Navigator.of(ctx).pop(),
              panelConstraints: _panelConstraints(ctx),
              panelPadding: _panelPadding,
              child: _SelectPanel<T>(
                title: title,
                options: options,
                isSelected: (value) => picked.any((item) => eq(item, value)),
                onTap: (value) {
                  setLocal(() {
                    final index = picked.indexWhere((item) => eq(item, value));
                    if (index >= 0) {
                      picked.removeAt(index);
                    } else {
                      picked.add(value);
                    }
                  });
                },
                mode: _SelectMode.multi,
                clearLabel: clearLabel,
                clearSelected: picked.isEmpty,
                onClear: clearLabel == null ? null : () => Navigator.of(ctx).pop(<T>[]),
                trailing: TextButton(
                  onPressed: () => Navigator.of(ctx).pop(List<T>.from(picked)),
                  style: TextButton.styleFrom(
                    foregroundColor: FolioColors.copper,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.compact,
                  ),
                  child: Text(doneText ?? folioTranslate('common.done'), style: const TextStyle(fontSize: 15, height: 1.2)),
                ),
              ),
            );
          },
        );
      },
    );
  }

  static BoxConstraints _panelConstraints(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return BoxConstraints.tightFor(width: math.min(320.0, size.width - 48));
  }

  static const _panelPadding = EdgeInsets.fromLTRB(14, 16, 14, 12);
}

enum _SelectMode { single, multi }

class _SelectPanel<T> extends StatelessWidget {
  const _SelectPanel({
    required this.title,
    required this.options,
    required this.isSelected,
    required this.onTap,
    required this.mode,
    this.hint,
    this.trailing,
    this.clearLabel,
    this.clearSelected = false,
    this.onClear,
  });

  final String title;
  final String? hint;
  final List<FolioSelectOption<T>> options;
  final bool Function(T value) isSelected;
  final ValueChanged<T> onTap;
  final _SelectMode mode;
  final Widget? trailing;
  final String? clearLabel;
  final bool clearSelected;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final maxListHeight = math.min(420.0, MediaQuery.sizeOf(context).height * 0.55);
    final hasClear = clearLabel != null && onClear != null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Text(title, style: folioDisplay(size: 22)),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 8),
              trailing!,
            ],
          ],
        ),
        if (hint != null && hint!.trim().isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            hint!,
            style: const TextStyle(
              color: FolioColors.inkFaint,
              fontSize: 12,
              height: 1.4,
              fontWeight: FontWeight.w400,
            ),
          ),
        ],
        const SizedBox(height: 12),
        const Divider(height: 1, thickness: 1, color: FolioColors.line),
        const SizedBox(height: 8),
        ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxListHeight),
          child: ListView.separated(
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            itemCount: options.length + (hasClear ? 1 : 0),
            separatorBuilder: (_, _) => const SizedBox(height: 2),
            itemBuilder: (context, index) {
              if (hasClear && index == 0) {
                return _SelectTile(
                  label: clearLabel!,
                  selected: clearSelected,
                  mode: mode,
                  onTap: onClear!,
                );
              }
              final option = options[hasClear ? index - 1 : index];
              final selected = isSelected(option.value);
              return _SelectTile(
                label: option.label,
                subtitle: option.subtitle,
                mono: option.mono,
                selected: selected,
                mode: mode,
                onTap: () => onTap(option.value),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _SelectTile extends StatelessWidget {
  const _SelectTile({
    required this.label,
    required this.selected,
    required this.mode,
    required this.onTap,
    this.subtitle,
    this.mono = false,
  });

  final String label;
  final String? subtitle;
  final bool mono;
  final bool selected;
  final _SelectMode mode;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final labelStyle = TextStyle(
      color: selected ? FolioColors.copper : FolioColors.ink,
      fontSize: 15,
      height: 1.25,
      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
      fontFamily: mono ? 'monospace' : null,
    );
    return Material(
      color: selected ? FolioColors.copperSoft : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            mode == _SelectMode.multi ? 10 : 12,
            subtitle == null ? 11 : 9,
            12,
            subtitle == null ? 11 : 9,
          ),
          child: Row(
            children: [
              if (mode == _SelectMode.multi) ...[
                _SelectCheck(checked: selected),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: labelStyle),
                    if (subtitle != null && subtitle!.trim().isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: FolioColors.inkMuted, fontSize: 12, height: 1.3),
                      ),
                    ],
                  ],
                ),
              ),
              if (mode == _SelectMode.single && selected)
                const Padding(
                  padding: EdgeInsets.only(left: 8),
                  child: Icon(Icons.check_rounded, size: 18, color: FolioColors.copper),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SelectCheck extends StatelessWidget {
  const _SelectCheck({required this.checked});

  final bool checked;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: checked ? 1 : 0),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutBack,
      builder: (context, t, _) {
        final amount = t.clamp(0.0, 1.0);
        final fill = Color.lerp(Colors.transparent, FolioColors.copper, amount)!;
        final border = Color.lerp(FolioColors.lineStrong, FolioColors.copper, amount)!;
        final scale = 0.86 + 0.14 * t.clamp(0.0, 1.12);
        return Transform.scale(
          scale: scale,
          child: Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: border, width: 1.5),
            ),
            child: CustomPaint(
              painter: _CheckPainter(amount, const Color(0xFF1A1208)),
            ),
          ),
        );
      },
    );
  }
}

class _CheckPainter extends CustomPainter {
  const _CheckPainter(this.t, this.color);

  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0) return;
    final path = Path()
      ..moveTo(size.width * 0.24, size.height * 0.52)
      ..lineTo(size.width * 0.43, size.height * 0.7)
      ..lineTo(size.width * 0.76, size.height * 0.34);
    final metric = path.computeMetrics().first;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(metric.extractPath(0, metric.length * t), paint);
  }

  @override
  bool shouldRepaint(covariant _CheckPainter oldDelegate) => oldDelegate.t != t || oldDelegate.color != color;
}

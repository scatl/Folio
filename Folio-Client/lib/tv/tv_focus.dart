import 'package:folio/theme/folio_theme.dart';
import 'package:material_ui/material_ui.dart';

class TvFocus extends StatefulWidget {
  const TvFocus({
    super.key,
    required this.child,
    this.onPressed,
    this.autofocus = false,
    this.onLongPress,
    this.focusNode,
    this.borderRadius = const BorderRadius.all(Radius.circular(12)),
    this.scale = 1.06,
    this.inset = 3,
  });

  final Widget child;
  final VoidCallback? onPressed;
  final VoidCallback? onLongPress;
  final FocusNode? focusNode;
  final bool autofocus;
  final BorderRadius borderRadius;
  final double scale;
  final double inset;

  @override
  State<TvFocus> createState() => _TvFocusState();
}

class _TvFocusState extends State<TvFocus> {
  var _focused = false;
  late var _offerAutofocus = widget.autofocus;

  @override
  Widget build(BuildContext context) {
    return FocusableActionDetector(
      focusNode: widget.focusNode,
      autofocus: _offerAutofocus,
      onFocusChange: (hasFocus) {
        if (hasFocus) _offerAutofocus = false;
      },
      onShowFocusHighlight: (show) {
        if (_focused == show) return;
        setState(() => _focused = show);
      },
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            widget.onPressed?.call();
            return null;
          },
        ),
      },
      child: GestureDetector(
        onTap: widget.onPressed,
        onLongPress: widget.onLongPress,
        child: AnimatedScale(
          scale: _focused ? widget.scale : 1,
          duration: const Duration(milliseconds: 120),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            padding: EdgeInsets.all(widget.inset),
            decoration: BoxDecoration(
              borderRadius: widget.borderRadius,
              border: Border.all(
                color: _focused ? FolioColors.copper : Colors.transparent,
                width: 2,
              ),
              boxShadow: _focused
                  ? const [BoxShadow(color: Color(0x66000000), blurRadius: 16, offset: Offset(0, 8))]
                  : const [],
            ),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

class TvNavButton extends StatelessWidget {
  const TvNavButton({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onPressed,
    this.autofocus = false,
    this.onLongPress,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onPressed;
  final VoidCallback? onLongPress;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    return TvFocus(
      autofocus: autofocus,
      onPressed: onPressed,
      onLongPress: onLongPress,
      borderRadius: BorderRadius.circular(12),
      scale: 1.04,
      inset: 2,
      child: Container(
        width: 52,
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        decoration: BoxDecoration(
          color: selected ? FolioColors.copperSoft : FolioColors.bgSoft,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: selected ? FolioColors.copper : FolioColors.inkMuted, size: 20),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: selected ? FolioColors.ink : FolioColors.inkMuted,
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

import 'dart:math' as math;
import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:folio/theme/folio_theme.dart';

/// 登录页、设置向导等用的青绿/铜色流体背景。
class FolioFlowLight extends StatefulWidget {
  const FolioFlowLight({super.key, this.opacity = 1});

  final double opacity;

  @override
  State<FolioFlowLight> createState() => _FolioFlowLightState();
}

class _FolioFlowLightState extends State<FolioFlowLight> with SingleTickerProviderStateMixin {
  late final AnimationController _flow;
  var _ready = false;

  @override
  void initState() {
    super.initState();
    _flow = AnimationController(vsync: this, duration: const Duration(milliseconds: 18000));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) return;
    _ready = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _flow.value = 0.35;
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _flow.repeat();
    });
  }

  @override
  void dispose() {
    _flow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _flow,
        builder: (context, _) {
          return Opacity(
            opacity: widget.opacity.clamp(0.0, 1.0),
            child: CustomPaint(
              painter: FolioFlowLightPainter(_flow.value),
              size: Size.infinite,
            ),
          );
        },
      ),
    );
  }
}

class FolioFlowLightPainter extends CustomPainter {
  const FolioFlowLightPainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final turn = t * math.pi * 2;
    canvas.saveLayer(
      Offset.zero & size,
      Paint()..imageFilter = ImageFilter.blur(sigmaX: 36, sigmaY: 36),
    );
    _pool(canvas, size, turn, 0.12, 0.18, 0.16, 0.10, 0.58, FolioColors.teal, 0.55, 0.2);
    _pool(canvas, size, turn, 0.88, 0.78, 0.14, 0.12, 0.64, FolioColors.copper, 0.50, 1.7);
    _pool(canvas, size, turn, 0.48, 0.42, 0.18, 0.14, 0.46, const Color(0xFF2E6F78), 0.42, 3.1);
    _pool(canvas, size, turn, 0.22, 0.86, 0.12, 0.08, 0.40, const Color(0xFFC4895A), 0.36, 4.4);
    _pool(canvas, size, turn, 0.72, 0.16, 0.10, 0.11, 0.34, const Color(0xFF7E5A3A), 0.28, 5.2);
    canvas.restore();
  }

  void _pool(
    Canvas canvas,
    Size size,
    double turn,
    double nx,
    double ny,
    double ax,
    double ay,
    double radiusFactor,
    Color color,
    double alpha,
    double phase,
  ) {
    final center = Offset(
      size.width * (nx + ax * math.sin(turn + phase)),
      size.height * (ny + ay * math.cos(turn * 2 + phase)),
    );
    final radius = size.shortestSide * radiusFactor * (0.9 + 0.14 * math.sin(turn * 2 + phase));
    final path = Path();
    const steps = 56;
    for (var i = 0; i <= steps; i++) {
      final angle = i / steps * math.pi * 2;
      // 时间系数取整数，t 从 1 回到 0 时形状与位置相同，循环不会跳。
      final wobble = 1 +
          0.22 * math.sin(angle * 3 + turn * 2 + phase) +
          0.12 * math.sin(angle * 5 - turn + phase) +
          0.07 * math.sin(angle * 2 + turn * 3);
      final point = center +
          Offset(
            math.cos(angle) * radius * wobble,
            math.sin(angle) * radius * wobble * 0.86,
          );
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    path.close();
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [
          color.withValues(alpha: alpha),
          color.withValues(alpha: alpha * 0.35),
          color.withValues(alpha: 0),
        ],
        stops: const [0, 0.55, 1],
      ).createShader(Rect.fromCircle(center: center, radius: radius * 1.35));
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant FolioFlowLightPainter oldDelegate) => oldDelegate.t != t;
}

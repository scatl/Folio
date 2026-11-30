import 'dart:math' as math;
import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:folio/login/login_page_ui_state.dart';
import 'package:folio/login/login_page_view_model.dart';
import 'package:folio/session/session_view_model.dart';
import 'package:folio/theme/folio_theme.dart';
import 'package:folio/widget/folio_widgets.dart';

part 'poster_stage.dart';

const _labelStyle = TextStyle(
  color: FolioColors.inkMuted,
  fontSize: 11,
  letterSpacing: 1.6,
  fontWeight: FontWeight.w700,
);

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage>
    with TickerProviderStateMixin {
  late final TextEditingController _server;
  late final TextEditingController _username;
  late final TextEditingController _password;
  late final AnimationController _enter;
  late final AnimationController _flow;
  late final AnimationController _advance;
  late final AnimationController _probe;
  late final Animation<double> _eyebrow;
  late final Animation<double> _brand;
  late final Animation<double> _underline;
  late final Animation<double> _blurb;
  late final Animation<double> _fields;
  late final Animation<double> _action;
  bool _showPassword = false;
  bool _motionReady = false;
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    final session = ref.read(sessionProvider);
    _server = TextEditingController(text: session.serverUrl);
    _username = TextEditingController(text: session.username);
    _password = TextEditingController();
    _enter = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _flow = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 18000),
    );
    _advance = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 980),
      reverseDuration: const Duration(milliseconds: 680),
    );
    _probe = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
    _eyebrow = CurvedAnimation(
      parent: _enter,
      curve: const Interval(0.0, 0.42, curve: Curves.easeOutCubic),
    );
    _brand = CurvedAnimation(
      parent: _enter,
      curve: const Interval(0.08, 0.55, curve: Curves.easeOutCubic),
    );
    _underline = CurvedAnimation(
      parent: _enter,
      curve: const Interval(0.22, 0.68, curve: Curves.easeOutCubic),
    );
    _blurb = CurvedAnimation(
      parent: _enter,
      curve: const Interval(0.28, 0.68, curve: Curves.easeOutCubic),
    );
    _fields = CurvedAnimation(
      parent: _enter,
      curve: const Interval(0.38, 0.82, curve: Curves.easeOutCubic),
    );
    _action = CurvedAnimation(
      parent: _enter,
      curve: const Interval(0.52, 0.95, curve: Curves.easeOutCubic),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (_motionReady) return;
    _motionReady = true;
    if (reduce) {
      _enter.value = 1;
      _flow.value = 0.35;
      return;
    }
    // 等第一帧画完再开始，避免冷启动把入场动画一次跳完。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _closed) return;
      _enter.forward(from: 0);
      _flow.repeat();
    });
  }

  @override
  void dispose() {
    _closed = true;
    _enter.dispose();
    _flow.dispose();
    _advance.dispose();
    _probe.dispose();
    _server.dispose();
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ui = ref.watch(loginPageProvider);
    ref.listen(loginPageProvider, (prev, next) {
      _syncProbeRing(prev?.serverLink, next.serverLink);
      if (next.serverLink != ServerLink.up ||
          prev?.serverLink == ServerLink.up) {
        return;
      }
      _revealCredentials();
    });

    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final showPosters = ui.serverLink == ServerLink.up && ui.posters.isNotEmpty;
    return FolioBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        resizeToAvoidBottomInset: false,
        body: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: Listenable.merge([_flow, _advance]),
                  builder: (context, _) {
                    final cover = showPosters ? _advance.value : 0.0;
                    return Opacity(
                      opacity: 1 - cover,
                      child: CustomPaint(
                        painter: _FlowLightPainter(_flow.value),
                      ),
                    );
                  },
                ),
              ),
            ),
            if (showPosters)
              Positioned.fill(
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _advance,
                    builder: (context, child) =>
                        Opacity(opacity: _advance.value, child: child),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        _PosterStage(urls: ui.posters),
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Color(0xC4080A0E),
                                Color(0x99080A0E),
                                Color(0xE6080A0E),
                              ],
                              stops: [0, 0.45, 1],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            SafeArea(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
                child: CustomScrollView(
                  slivers: [
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(28, 12, 28, 12 + keyboard),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _header(),
                            const SizedBox(height: 36),
                            _steps(ui),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              child: SafeArea(
                child: AnimatedBuilder(
                  animation: _advance,
                  builder: (context, _) {
                    final shown = _span(_advance.value, 0.4, 0.85);
                    if (shown == 0) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.only(left: 12, top: 2),
                      child: IgnorePointer(
                        ignoring: shown < 0.92,
                        child: Opacity(
                          opacity: shown,
                          child: _RoundArrow(
                            icon: Icons.arrow_back_rounded,
                            label: '返回',
                            diameter: 32,
                            onPressed: _back,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _steps(LoginPageUiState ui) {
    return AnimatedBuilder(
      animation: Listenable.merge([_advance, _probe]),
      builder: (context, _) {
        final t = _advance.value;
        final leave = _span(t, 0.0, 0.58);
        final enter = _span(t, 0.24, 1.0);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (leave < 1)
              ClipRect(
                child: Align(
                  alignment: Alignment.topCenter,
                  heightFactor: (1 - leave).clamp(0.0, 1.0),
                  child: Opacity(
                    opacity: (1 - leave).clamp(0.0, 1.0),
                    child: _addressStep(ui),
                  ),
                ),
              ),
            if (enter > 0)
              ClipRect(
                child: Align(
                  alignment: Alignment.topCenter,
                  heightFactor: enter.clamp(0.0, 1.0),
                  child: IgnorePointer(
                    ignoring: enter < 0.92,
                    child: _credentialStep(ui, enter),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _header() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _rise(
          _eyebrow,
          const Text(
            'SELF-HOSTED LIBRARY',
            style: TextStyle(
              color: FolioColors.teal,
              fontSize: 11,
              letterSpacing: 1.8,
              fontWeight: FontWeight.w700,
            ),
          ),
          slide: 12,
        ),
        const SizedBox(height: 12),
        _rise(
          _brand,
          Text('Folio', style: folioDisplay(size: 60)),
          slide: 22,
        ),
        AnimatedBuilder(
          animation: _underline,
          builder: (context, _) {
            final t = Curves.easeOutCubic.transform(_underline.value);
            return Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Align(
                alignment: Alignment.centerLeft,
                child: SizedBox(
                  width: 72 * t,
                  height: 2,
                  child: const DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.all(Radius.circular(99)),
                      gradient: LinearGradient(
                        colors: [FolioColors.copper, FolioColors.teal],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 16),
        _rise(
          _blurb,
          const Text(
            '进入你的私人影库。海报、刮削与整理都在这里。',
            style: TextStyle(
              color: FolioColors.inkMuted,
              height: 1.5,
              fontSize: 15,
            ),
          ),
        ),
      ],
    );
  }

  Widget _addressStep(LoginPageUiState ui) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _rise(
          _fields,
          AbsorbPointer(
            absorbing: ui.serverLink == ServerLink.checking,
            child: _LineField(
              controller: _server,
              error: ui.serverLink == ServerLink.down ? ui.error : null,
              hint: '服务器地址，例如 192.168.1.8:32700',
              keyboardType: TextInputType.url,
              textInputAction: TextInputAction.done,
              onChanged: (_) {
                setState(() {});
                ref.read(loginPageProvider.notifier).noteServerEdited();
              },
              onSubmitted: (_) => _continue(),
            ),
          ),
          slide: 18,
        ),
        const SizedBox(height: 28),
        _rise(
          _action,
          Align(
            child: _RoundArrow(
              icon: Icons.arrow_forward_rounded,
              label: ui.serverLink == ServerLink.checking ? '正在连接' : '继续',
              probe: ui.serverLink == ServerLink.checking ? _probe.value : null,
              onPressed: ui.serverLink == ServerLink.checking ? null : _continue,
            ),
          ),
          slide: 14,
        ),
      ],
    );
  }

  Widget _credentialStep(LoginPageUiState ui, double t) {
    final filled =
        _username.text.trim().isNotEmpty && _password.text.isNotEmpty;
    final canSubmit = filled && !ui.submitting;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _serverLine(),
          _stepIn(
            _span(t, 0.0, 0.62),
            _LineField(
              label: '用户名',
              controller: _username,
              error: ui.serverLink == ServerLink.down ? null : ui.error,
              textInputAction: TextInputAction.next,
              onChanged: (_) {
                setState(() {});
                ref.read(loginPageProvider.notifier).dismissError();
              },
            ),
          ),
          const SizedBox(height: 30),
          _stepIn(
            _span(t, 0.16, 0.78),
              _LineField(
                label: '密码',
                controller: _password,
                maskCharacters: true,
                obscureText: !_showPassword,
              textInputAction: TextInputAction.done,
              onChanged: (_) {
                setState(() {});
                ref.read(loginPageProvider.notifier).dismissError();
              },
              onSubmitted: (_) {
                if (canSubmit) _submit();
              },
              trailing: TextButton(
                onPressed: () => setState(() => _showPassword = !_showPassword),
                style: TextButton.styleFrom(
                  foregroundColor: FolioColors.inkMuted,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  _showPassword ? '隐藏' : '显示',
                  style: const TextStyle(fontSize: 13),
                ),
              ),
            ),
          ),
          const SizedBox(height: 26),
          _stepIn(
            _span(t, 0.3, 1),
            _EnterButton(
              ready: filled,
              busy: ui.submitting,
              onPressed: _submit,
            ),
          ),
        ],
      ),
    );
  }

  Widget _serverLine() {
    final address = _server.text.trim();
    if (address.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: Text(
        address,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: FolioColors.inkFaint, fontSize: 13),
      ),
    );
  }

  Widget _rise(Animation<double> animation, Widget child, {double slide = 16}) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) {
        final t = animation.value.clamp(0.0, 1.0);
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, slide * (1 - t)),
            child: child,
          ),
        );
      },
      child: child,
    );
  }

  Widget _stepIn(double t, Widget child) {
    return Opacity(
      opacity: t.clamp(0.0, 1.0),
      child: Transform.translate(offset: Offset(0, 8 * (1 - t)), child: child),
    );
  }

  double _span(double t, double begin, double end) {
    if (t <= begin) return 0;
    if (t >= end) return 1;
    return Curves.easeOutCubic.transform((t - begin) / (end - begin));
  }

  void _syncProbeRing(ServerLink? previous, ServerLink next) {
    final checking = next == ServerLink.checking;
    if (checking == (previous == ServerLink.checking)) return;
    if (!checking) {
      _probe.stop();
      _probe.value = 0;
      return;
    }
    if (MediaQuery.disableAnimationsOf(context)) return;
    _probe.repeat();
  }

  void _revealCredentials() {
    if (MediaQuery.disableAnimationsOf(context)) {
      _advance.value = 1;
    } else {
      _advance.forward();
    }
  }

  void _continue() {
    FocusManager.instance.primaryFocus?.unfocus();
    final link = ref.read(loginPageProvider).serverLink;
    if (link == ServerLink.checking || _advance.status == AnimationStatus.completed) {
      return;
    }
    ref.read(loginPageProvider.notifier).probe(_server.text);
  }

  void _back() {
    FocusManager.instance.primaryFocus?.unfocus();
    if (ref.read(loginPageProvider).serverLink == ServerLink.checking) return;
    if (_advance.value == 0) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _advance.value = 0;
    } else {
      _advance.reverse();
    }
  }

  void _submit() {
    ref
        .read(loginPageProvider.notifier)
        .submit(
          server: _server.text,
          username: _username.text,
          password: _password.text,
        );
  }
}

class _FlowLightPainter extends CustomPainter {
  const _FlowLightPainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final turn = t * math.pi * 2;
    canvas.saveLayer(
      Offset.zero & size,
      Paint()..imageFilter = ImageFilter.blur(sigmaX: 36, sigmaY: 36),
    );
    _pool(
      canvas,
      size,
      turn,
      0.12,
      0.18,
      0.16,
      0.10,
      0.58,
      FolioColors.teal,
      0.55,
      0.2,
    );
    _pool(
      canvas,
      size,
      turn,
      0.88,
      0.78,
      0.14,
      0.12,
      0.64,
      FolioColors.copper,
      0.50,
      1.7,
    );
    _pool(
      canvas,
      size,
      turn,
      0.48,
      0.42,
      0.18,
      0.14,
      0.46,
      const Color(0xFF2E6F78),
      0.42,
      3.1,
    );
    _pool(
      canvas,
      size,
      turn,
      0.22,
      0.86,
      0.12,
      0.08,
      0.40,
      const Color(0xFFC4895A),
      0.36,
      4.4,
    );
    _pool(
      canvas,
      size,
      turn,
      0.72,
      0.16,
      0.10,
      0.11,
      0.34,
      const Color(0xFF7E5A3A),
      0.28,
      5.2,
    );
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
    final radius =
        size.shortestSide *
        radiusFactor *
        (0.9 + 0.14 * math.sin(turn * 2 + phase));
    final path = Path();
    const steps = 56;
    for (var i = 0; i <= steps; i++) {
      final angle = i / steps * math.pi * 2;
      // 时间系数取整数，t 从 1 回到 0 时形状与位置相同，循环不会跳。
      final wobble =
          1 +
          0.22 * math.sin(angle * 3 + turn * 2 + phase) +
          0.12 * math.sin(angle * 5 - turn + phase) +
          0.07 * math.sin(angle * 2 + turn * 3);
      final point =
          center +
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
  bool shouldRepaint(covariant _FlowLightPainter oldDelegate) =>
      oldDelegate.t != t;
}

class _RoundArrow extends StatelessWidget {
  const _RoundArrow({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.probe,
    this.diameter = 52,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final double? probe;
  final double diameter;

  @override
  Widget build(BuildContext context) {
    final spinning = probe != null;
    final color = onPressed == null && !spinning
        ? FolioColors.inkFaint
        : FolioColors.copper;
    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: label,
      child: GestureDetector(
        onTap: onPressed,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          width: diameter,
          height: diameter,
          child: CustomPaint(
            foregroundPainter: spinning ? _ProbeRingPainter(probe!) : null,
            child: Container(
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: color.withValues(alpha: 0.85)),
              ),
              child: Icon(icon, size: diameter * 0.46, color: color),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProbeRingPainter extends CustomPainter {
  const _ProbeRingPainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final start = -math.pi / 2 + t * math.pi * 4;
    const sweep = math.pi * 0.9;
    final rect = (Offset.zero & size).deflate(1);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..color = FolioColors.copper;
    canvas.drawArc(rect, start, sweep, false, paint);
  }

  @override
  bool shouldRepaint(covariant _ProbeRingPainter oldDelegate) =>
      oldDelegate.t != t;
}

class _LineField extends StatefulWidget {
  const _LineField({
    this.label,
    required this.controller,
    this.error,
    this.hint,
    this.obscureText = false,
    this.maskCharacters = false,
    this.trailing,
    this.keyboardType,
    this.textInputAction,
    this.onChanged,
    this.onSubmitted,
  });

  final String? label;
  final TextEditingController controller;
  final String? error;
  final String? hint;
  final bool obscureText;
  final bool maskCharacters;
  final Widget? trailing;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  State<_LineField> createState() => _LineFieldState();
}

class _LineFieldState extends State<_LineField>
    with TickerProviderStateMixin {
  late final FocusNode _focus;
  late final AnimationController _line;
  late final AnimationController _ring;
  late final AnimationController _mask;
  bool _masking = false;
  bool _maskToHidden = true;
  int _maskGen = 0;
  List<({String char, double charWidth, double dotWidth})>? _glyphs;

  @override
  void initState() {
    super.initState();
    _focus = FocusNode()..addListener(_onFocus);
    _line = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 460),
    );
    _ring = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    );
    _mask = AnimationController(vsync: this, value: 1);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.disableAnimationsOf(context);
    _line.duration = reduce ? Duration.zero : const Duration(milliseconds: 460);
    if (reduce) _ring.stop();
  }

  @override
  void didUpdateWidget(covariant _LineField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.maskCharacters || widget.obscureText == oldWidget.obscureText) return;
    _beginMask(widget.obscureText);
  }

  void _beginMask(bool toHidden) {
    final generation = ++_maskGen;
    final glyphs = widget.controller.text.characters.toList();
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (glyphs.isEmpty || reduce) {
      _mask.stop();
      _masking = false;
      _glyphs = null;
      _mask.value = 1;
      return;
    }
    if (_masking) {
      final motion = toHidden == _maskToHidden ? _mask.forward() : _mask.reverse();
      motion.then(
        (_) => _finishMask(generation),
        onError: (_) {},
      );
      return;
    }
    _maskToHidden = toHidden;
    _glyphs = _measureGlyphs(glyphs);
    _masking = true;
    final ms = (220 + 28 * (glyphs.length - 1)).clamp(220, 460);
    _mask.duration = Duration(milliseconds: ms);
    _mask.forward(from: 0).then(
      (_) => _finishMask(generation),
      onError: (_) {},
    );
  }

  void _finishMask(int generation) {
    if (!mounted || generation != _maskGen || !_masking) return;
    final status = _mask.status;
    if (status != AnimationStatus.completed && status != AnimationStatus.dismissed) {
      return;
    }
    setState(() {
      _masking = false;
      _glyphs = null;
    });
  }

  List<({String char, double charWidth, double dotWidth})> _measureGlyphs(
    List<String> glyphs,
  ) {
    final style = _fieldTextStyle(hide: false);
    final scaler = MediaQuery.textScalerOf(context);
    final dotWidth = _measureText('•', style, scaler);
    return [
      for (final char in glyphs)
        (
          char: char,
          charWidth: _measureText(char, style, scaler),
          dotWidth: dotWidth,
        ),
    ];
  }

  double _measureText(String text, TextStyle style, TextScaler scaler) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    return painter.width;
  }

  void _onFocus() {
    if (!mounted) return;
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (_focus.hasFocus) {
      _line.forward();
      if (!reduce) _ring.repeat();
    } else {
      _line.reverse();
      _ring.stop();
    }
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocus);
    _focus.dispose();
    _line.dispose();
    _ring.dispose();
    _mask.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.label != null) ...[
          Text(widget.label!, style: _labelStyle),
          const SizedBox(height: 8),
        ],
        AnimatedBuilder(
          animation: Listenable.merge([_line, _ring]),
          builder: (context, child) {
            final t = Curves.easeOutCubic.transform(_line.value);
            final idle = Color.lerp(FolioColors.lineStrong, const Color(0xFFF2EFE8), 0.24)!;
            final warm = Color.lerp(idle, FolioColors.copper, 0.66)!;
            final cool = Color.lerp(idle, FolioColors.teal, 0.48)!;
            return DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: SweepGradient(
                  transform: GradientRotation(_ring.value * math.pi * 2),
                  colors: [
                    Color.lerp(idle, warm, t)!,
                    Color.lerp(idle, cool, t)!,
                    Color.lerp(idle, warm, t * 0.22)!,
                    Color.lerp(idle, warm, t)!,
                  ],
                ),
                boxShadow: [
                  BoxShadow(
                    color: FolioColors.copper.withValues(alpha: 0.2 * t),
                    blurRadius: 10 * t,
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.all(1.6),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xF212151C),
                    borderRadius: BorderRadius.circular(14.4),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                    child: child,
                  ),
                ),
              ),
            );
          },
          child: Row(
            children: [
              Expanded(
                child: Stack(
                  alignment: Alignment.centerLeft,
                  children: [
                    TextField(
                      controller: widget.controller,
                      focusNode: _focus,
                      obscureText: widget.maskCharacters ? widget.obscureText && !_masking : widget.obscureText,
                      obscuringCharacter: '•',
                      showCursor: !_masking,
                      autocorrect: false,
                      enableSuggestions: false,
                      keyboardType: widget.keyboardType,
                      textInputAction: widget.textInputAction,
                      cursorColor: FolioColors.copper,
                      style: _fieldTextStyle(hide: widget.maskCharacters && _masking),
                      decoration: InputDecoration(
                        isCollapsed: true,
                        isDense: true,
                        filled: false,
                        hintText: widget.hint,
                        hintStyle: TextStyle(
                          color: FolioColors.inkFaint,
                          fontSize: 16,
                          fontFamily: folioSystemFont(),
                        ),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        disabledBorder: InputBorder.none,
                        errorBorder: InputBorder.none,
                        focusedErrorBorder: InputBorder.none,
                        contentPadding: EdgeInsets.zero,
                      ),
                      onChanged: widget.onChanged,
                      onSubmitted: widget.onSubmitted,
                    ),
                    if (widget.maskCharacters && _masking)
                      IgnorePointer(
                        child: AnimatedBuilder(
                          animation: _mask,
                          builder: (context, _) => _secretRow(),
                        ),
                      ),
                  ],
                ),
              ),
              ?widget.trailing,
            ],
          ),
        ),
        SizedBox(
          width: double.infinity,
          height: 0,
          child: OverflowBox(
            alignment: Alignment.topLeft,
            minHeight: 0,
            maxHeight: 24,
            child: Padding(
              padding: const EdgeInsets.only(top: 8, left: 4),
              child: IgnorePointer(
                child: AnimatedOpacity(
                  opacity: widget.error == null ? 0 : 1,
                  duration: reduce ? Duration.zero : const Duration(milliseconds: 160),
                  child: Text(
                    widget.error ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: FolioColors.danger,
                      fontSize: 12,
                      height: 1.2,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  TextStyle _fieldTextStyle({required bool hide}) {
    return TextStyle(
      color: hide ? const Color(0x00000000) : FolioColors.ink,
      fontSize: 16,
      height: 1.2,
      fontFamily: folioSystemFont(),
    );
  }

  Widget _secretRow() {
    final glyphs = _glyphs;
    if (glyphs == null || glyphs.isEmpty) return const SizedBox.shrink();
    final style = _fieldTextStyle(hide: false);
    final count = glyphs.length;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < count; i++)
          _glyphSlot(glyphs[i], _glyphBullet(i, count), style),
      ],
    );
  }

  double _glyphBullet(int index, int count) {
    const fade = 0.5;
    final travel = count <= 1 ? 0.0 : 1 - fade;
    final start = count <= 1 ? 0.0 : index / (count - 1) * travel;
    final span = count <= 1 ? 1.0 : fade;
    final local = ((_mask.value - start) / span).clamp(0.0, 1.0);
    final eased = Curves.easeInOutCubic.transform(local);
    return _maskToHidden ? eased : 1 - eased;
  }

  Widget _glyphSlot(
    ({String char, double charWidth, double dotWidth}) glyph,
    double bullet,
    TextStyle style,
  ) {
    final width = glyph.charWidth + (glyph.dotWidth - glyph.charWidth) * bullet;
    return SizedBox(
      width: width,
      child: ClipRect(
        child: Stack(
          alignment: Alignment.center,
          children: [
            Opacity(
              opacity: (1 - bullet).clamp(0.0, 1.0),
              child: Text(
                glyph.char,
                style: style,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.clip,
              ),
            ),
            Opacity(
              opacity: bullet.clamp(0.0, 1.0),
              child: Text(
                '•',
                style: style,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.clip,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EnterButton extends StatefulWidget {
  const _EnterButton({
    required this.ready,
    required this.busy,
    required this.onPressed,
  });

  final bool ready;
  final bool busy;
  final VoidCallback onPressed;

  @override
  State<_EnterButton> createState() => _EnterButtonState();
}

class _EnterButtonState extends State<_EnterButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _sweep;

  @override
  void initState() {
    super.initState();
    _sweep = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sweep.duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 700);
    if (widget.ready &&
        _sweep.value == 0 &&
        MediaQuery.disableAnimationsOf(context)) {
      _sweep.value = 1;
    }
  }

  @override
  void didUpdateWidget(covariant _EnterButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.ready == oldWidget.ready) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _sweep.value = widget.ready ? 1 : 0;
      return;
    }
    if (widget.ready) {
      _sweep.forward();
    } else {
      _sweep.reverse();
    }
  }

  @override
  void dispose() {
    _sweep.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.ready && !widget.busy;
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.busy ? '正在进入' : '进入影库',
      child: GestureDetector(
        onTap: enabled ? widget.onPressed : null,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          height: 52,
          width: double.infinity,
          child: AnimatedBuilder(
            animation: _sweep,
            builder: (context, _) {
              final sweep = Curves.easeOutCubic.transform(_sweep.value);
              final inkT = ((sweep - 0.35) / 0.65).clamp(0.0, 1.0);
              final color = Color.lerp(
                FolioColors.inkFaint,
                const Color(0xFF1A1208),
                inkT,
              )!;
              return Stack(
                fit: StackFit.expand,
                children: [
                  if (sweep > 0)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: sweep,
                        heightFactor: 1,
                        child: const DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.all(
                              Radius.circular(999),
                            ),
                            gradient: LinearGradient(
                              colors: [
                                Color(0xFFE3BF96),
                                FolioColors.copper,
                                Color(0xFFC08A58),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  Center(
                    child: Text(
                      widget.busy ? '正在进入…' : '进入影库',
                      style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                        fontFamily: folioSystemFont(),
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
}

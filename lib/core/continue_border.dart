import 'package:flutter/material.dart';
import 'theme.dart';

class LedContinueBorder extends StatelessWidget {
  const LedContinueBorder({
    super.key,
    required this.enabled,
    required this.child,
  });

  final bool enabled;
  final Widget child;

  static bool motionAllowed(BuildContext context) =>
      !MediaQuery.disableAnimationsOf(context) &&
      TickerMode.valuesOf(context).enabled &&
      ModalRoute.isCurrentOf(context) != false;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.passthrough,
    children: [
      DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: ShapeDecoration(
          shape: StadiumBorder(
            side: BorderSide(color: enabled ? accent : muted, width: 2),
          ),
        ),
        child: child,
      ),
      if (enabled && motionAllowed(context))
        const Positioned.fill(
          child: IgnorePointer(child: RepaintBoundary(child: _Trace())),
        ),
    ],
  );
}

class _Trace extends StatefulWidget {
  const _Trace();

  @override
  State<_Trace> createState() => _TraceState();
}

class _TraceState extends State<_Trace> with SingleTickerProviderStateMixin {
  late final AnimationController _turn;
  late final _TracePainter _painter;

  @override
  void initState() {
    super.initState();
    _turn = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1550),
    )..repeat();
    _painter = _TracePainter(_turn);
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _painter);
}

class _TracePainter extends CustomPainter {
  _TracePainter(this.turn) : super(repaint: turn);

  final Animation<double> turn;
  final _paint = Paint()
    ..strokeWidth = 2
    ..strokeCap = StrokeCap.round;
  static final _shades = List.generate(
    256,
    (i) => Color.lerp(accent, Colors.white, i / 255)!,
  );
  Size? _size;
  late List<Offset> _points;

  void _measure(Size size) {
    final rect = (Offset.zero & size).deflate(1);
    final path = const StadiumBorder().getOuterPath(rect);
    final metric = path.computeMetrics().first;
    final count = (metric.length / 2).ceil();
    _points = List.generate(
      count,
      (i) => metric.getTangentForOffset(metric.length * i / count)!.position,
    );
    _size = size;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.shortestSide <= 2) return;
    if (size != _size) _measure(size);
    final count = _points.length;
    final head = turn.value;
    // Wrap distance, not the contour: a short soft front and a long fading tail.
    for (var i = 0; i < count; i++) {
      final behind = (head - i / count) % 1.0;
      if (behind >= .5) continue;
      final light = behind < .04 ? behind / .04 : (.5 - behind) / .46;
      _paint.color = _shades[(light * 255).round()];
      canvas.drawLine(_points[i], _points[(i + 1) % count], _paint);
    }
  }

  @override
  bool shouldRepaint(_TracePainter oldDelegate) => oldDelegate.turn != turn;
}

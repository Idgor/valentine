import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/ui.dart';

/// The child fills this box exactly: no letterbox/pillarbox pixels are sampled.
class SelectionView extends StatefulWidget {
  const SelectionView({
    super.key,
    required this.child,
    required this.ratio,
    required this.area,
    required this.onChanged,
  });
  final Widget child;
  final double ratio;
  final Rect area;
  final ValueChanged<Rect> onChanged;

  @override
  State<SelectionView> createState() => _SelectionViewState();
}

class _SelectionViewState extends State<SelectionView> {
  late Rect _start;
  late Offset _anchor;
  Offset? _corner;

  void _begin(ScaleStartDetails event, Size size) {
    _start = widget.area;
    _anchor = event.localFocalPoint;
    _corner = null;
    var closest = 34.0;
    for (final point in [
      _start.topLeft,
      _start.topRight,
      _start.bottomLeft,
      _start.bottomRight,
    ]) {
      final distance =
          (point.scale(size.width, size.height) - _anchor).distance;
      if (distance < closest) {
        closest = distance;
        _corner = point;
      }
    }
  }

  void _change(ScaleUpdateDetails event, Size size) {
    final shift = event.localFocalPoint - _anchor;
    final dx = shift.dx / size.width;
    final dy = shift.dy / size.height;
    final corner = _corner;
    const min = .14;
    if (corner != null && event.pointerCount == 1) {
      final left = corner.dx == _start.left;
      final top = corner.dy == _start.top;
      widget.onChanged(
        Rect.fromLTRB(
          left ? (corner.dx + dx).clamp(0, _start.right - min) : _start.left,
          top ? (corner.dy + dy).clamp(0, _start.bottom - min) : _start.top,
          left ? _start.right : (corner.dx + dx).clamp(_start.left + min, 1),
          top ? _start.bottom : (corner.dy + dy).clamp(_start.top + min, 1),
        ),
      );
      return;
    }
    final w = (_start.width * event.scale).clamp(min, 1.0);
    final h = (_start.height * event.scale).clamp(min, 1.0);
    widget.onChanged(
      Rect.fromLTWH(
        (_start.center.dx + dx - w / 2).clamp(0, 1 - w),
        (_start.center.dy + dy - h / 2).clamp(0, 1 - h),
        w,
        h,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Center(
    child: AspectRatio(
      aspectRatio: widget.ratio,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.biggest;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onScaleStart: (details) => _begin(details, size),
            onScaleUpdate: (details) => _change(details, size),
            child: CustomPaint(
              foregroundPainter: _SelectionPainter(widget.area),
              child: widget.child,
            ),
          );
        },
      ),
    ),
  );
}

class _SelectionPainter extends CustomPainter {
  const _SelectionPainter(this.area);
  final Rect area;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTRB(
      area.left * size.width,
      area.top * size.height,
      area.right * size.width,
      area.bottom * size.height,
    );
    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = Colors.white;
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size)
        ..addRect(rect),
      Paint()..color = Colors.black45,
    );
    canvas.drawRect(rect.deflate(1), outline);
    final radius = math.min(7.0, rect.shortestSide / 5);
    for (final corner in [
      rect.topLeft,
      rect.topRight,
      rect.bottomLeft,
      rect.bottomRight,
    ]) {
      canvas.drawCircle(corner, radius, Paint()..color = accent);
      canvas.drawCircle(corner, radius, outline);
    }
  }

  @override
  bool shouldRepaint(_SelectionPainter oldDelegate) => oldDelegate.area != area;
}

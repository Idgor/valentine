import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/ui.dart';

class ColorWheel extends StatefulWidget {
  const ColorWheel({
    super.key,
    required this.diameter,
    required this.color,
    required this.power,
    required this.canPick,
    required this.onColor,
    required this.onPower,
  });
  final double diameter;
  final Color color;
  final bool power;
  final bool Function() canPick;
  final ValueChanged<Color> onColor;
  final VoidCallback onPower;
  @override
  State<ColorWheel> createState() => _ColorWheelState();
}

class _ColorWheelState extends State<ColorWheel> {
  bool tracking = false;
  double get radius => widget.diameter / 2;
  double get inner => radius * .335;
  double get range => radius - inner;
  Offset get center => Offset(radius, radius);
  void start(Offset position) {
    tracking = (position - center).distance <= radius && widget.canPick();
    update(position);
  }

  void update(Offset position) {
    if (!tracking) return;
    final p = position - center;
    final hue = (p.direction * 180 / math.pi + 90) % 360;
    widget.onColor(
      HSVColor.fromAHSV(
        1,
        hue,
        ((p.distance - inner) / range).clamp(0, 1),
        1,
      ).toColor(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hsv = HSVColor.fromColor(widget.color);
    final marker =
        center +
        Offset.fromDirection(
          (hsv.hue - 90) * math.pi / 180,
          inner + 9 + hsv.saturation * (range - 16),
        );
    final on = widget.power;
    return SizedBox.square(
      dimension: widget.diameter,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: GestureDetector(
              onTapUp: (event) => start(event.localPosition),
              onPanStart: (event) => start(event.localPosition),
              onPanUpdate: (event) => update(event.localPosition),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: widget.color.withValues(alpha: on ? .25 : .08),
                      blurRadius: 50,
                      spreadRadius: 2,
                    ),
                  ],
                  gradient: const SweepGradient(
                    transform: GradientRotation(-math.pi / 2),
                    colors: [
                      Color(0xFFFF0000),
                      Color(0xFFFFFF00),
                      Color(0xFF00FF00),
                      Color(0xFF00FFFF),
                      Color(0xFF0000FF),
                      Color(0xFFFF00FF),
                      Color(0xFFFF0000),
                    ],
                  ),
                ),
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [Colors.white, Color(0x00FFFFFF)],
                      stops: [.335, 1],
                    ),
                  ),
                ),
              ),
            ),
          ),
          Container(
            width: inner * 2,
            height: inner * 2,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF333643), canvas],
              ),
              border: Border.all(
                color: Colors.white.withValues(alpha: .65),
                width: 2.5,
              ),
              boxShadow: const [
                BoxShadow(
                  blurRadius: 18,
                  color: Colors.black38,
                  offset: Offset(0, 6),
                ),
              ],
            ),
            child: IconButton(
              tooltip: on ? 'Turn off' : 'Turn on',
              onPressed: widget.onPower,
              icon: Icon(
                Icons.power_settings_new_rounded,
                size: radius * .3,
                color: on ? widget.color : Colors.white,
              ),
            ),
          ),
          Positioned(
            left: marker.dx - 13,
            top: marker.dy - 13,
            child: IgnorePointer(
              child: Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: widget.color,
                  border: Border.all(color: Colors.white, width: 3),
                  boxShadow: const [
                    BoxShadow(color: Colors.black45, blurRadius: 6),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

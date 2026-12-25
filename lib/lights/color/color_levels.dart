import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';

import '../../core/ui.dart';

typedef ColorChange =
    void Function({Color? color, double? brightness, double? temperature});

class ColorLevels extends StatelessWidget {
  const ColorLevels({
    super.key,
    required this.color,
    required this.brightness,
    required this.temperature,
    required this.canChange,
    required this.onChange,
  });
  final Color color;
  final double brightness;
  final double temperature;
  final bool Function() canChange;
  final ColorChange onChange;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(18, 17, 18, 7),
      child: Column(
        children: [
          _Level(
            title: 'Temperature',
            icon: CupertinoIcons.thermometer,
            value: temperature,
            colors: const [
              Color(0xFF5DB8FF),
              Color(0xFFFCF6E7),
              Color(0xFFFF9233),
            ],
            canChange: canChange,
            onChanged: (value) => onChange(
              color: Color.lerp(
                const Color(0xFF8ECFFF),
                const Color(0xFFFFAB4A),
                value,
              ),
              temperature: value,
            ),
          ),
          const Divider(height: 1),
          const SizedBox(height: 13),
          _Level(
            title: 'Light intensity',
            icon: CupertinoIcons.sun_max_fill,
            value: brightness,
            colors: [color.withValues(alpha: 0), color],
            canChange: canChange,
            onChanged: (value) => onChange(brightness: value),
          ),
        ],
      ),
    ),
  );
}

class _Level extends StatelessWidget {
  const _Level({
    required this.title,
    required this.icon,
    required this.value,
    required this.colors,
    required this.canChange,
    required this.onChanged,
  });
  final String title;
  final IconData icon;
  final double value;
  final List<Color> colors;
  final bool Function() canChange;
  final ValueChanged<double> onChanged;
  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Icon(icon, size: 18, color: muted),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                title,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            Text(
              '${(value * 100).round()}%',
              style: const TextStyle(
                color: muted,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        SizedBox(
          height: 46,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                height: 10,
                margin: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(6),
                  color: const Color(0xFF37394B),
                  gradient: LinearGradient(colors: colors),
                ),
              ),
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 0,
                  thumbColor: Colors.white,
                  overlayShape: const RoundSliderOverlayShape(
                    overlayRadius: 12,
                  ),
                ),
                child: Slider(
                  value: value,
                  semanticFormatterCallback: (x) => '${(x * 100).round()}%',
                  onChangeStart: (_) => canChange(),
                  onChanged: (v) {
                    if (ModalRoute.of(context)!.isCurrent) onChanged(v);
                  },
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

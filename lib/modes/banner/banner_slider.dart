import 'package:flutter/material.dart';

import '../../core/ui.dart';

class BannerSlider extends StatelessWidget {
  const BannerSlider({
    super.key,
    required this.title,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.start,
    required this.end,
    required this.onChanged,
  });

  final String title;
  final int value;
  final int min;
  final int max;
  final int divisions;
  final Widget start;
  final Widget end;
  final ValueChanged<int>? onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Opacity(
          opacity: onChanged == null ? .48 : 1,
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(title, style: theme.textTheme.titleMedium),
                  ),
                  Text(
                    '$value',
                    style: const TextStyle(
                      color: muted,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  _mark(start),
                  Expanded(
                    child: SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 4,
                        trackShape: const RectangularSliderTrackShape(),
                        inactiveTrackColor: theme.colorScheme.outlineVariant,
                        thumbColor: Colors.white,
                        thumbShape: const RoundSliderThumbShape(
                          enabledThumbRadius: 8,
                        ),
                        tickMarkShape: SliderTickMarkShape.noTickMark,
                        showValueIndicator: ShowValueIndicator.onDrag,
                      ),
                      child: Slider(
                        min: min.toDouble(),
                        max: max.toDouble(),
                        divisions: divisions,
                        value: value.toDouble(),
                        label: '$value',
                        semanticFormatterCallback: (v) =>
                            '$title: ${v.round()}',
                        onChanged: onChanged == null
                            ? null
                            : (v) => onChanged!(v.round()),
                      ),
                    ),
                  ),
                  _mark(end),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _mark(Widget child) => ExcludeSemantics(
    child: SizedBox(
      width: 24,
      child: Center(
        child: IconTheme.merge(
          data: const IconThemeData(size: 22),
          child: child,
        ),
      ),
    ),
  );
}

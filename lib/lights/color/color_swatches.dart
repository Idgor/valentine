import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';

import '../../core/ui.dart';
import '../models.dart';

class ColorSwatches extends StatelessWidget {
  const ColorSwatches({
    super.key,
    required this.color,
    required this.onSelect,
    required this.onCustom,
  });
  final Color color;
  final ValueChanged<Color> onSelect;
  final VoidCallback? onCustom;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      for (final swatch in basicColors)
        Flexible(
          child: Semantics(
            button: true,
            selected: color == swatch,
            label: 'Color ${basicColors.indexOf(swatch) + 1}',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onSelect(swatch),
              child: Container(
                width: 44,
                height: 48,
                alignment: Alignment.center,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: 38,
                  height: 38,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: color == swatch
                          ? Colors.white
                          : Colors.transparent,
                      width: 1.8,
                    ),
                  ),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: swatch,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      if (onCustom != null) ...[
        const SizedBox(height: 24, child: VerticalDivider(width: 10)),
        IconButton.filledTonal(
          tooltip: 'Choose color',
          style: IconButton.styleFrom(
            backgroundColor: panel,
            foregroundColor: Colors.white,
          ),
          onPressed: onCustom,
          icon: const Icon(CupertinoIcons.eyedropper, size: 21),
        ),
      ],
    ],
  );
}

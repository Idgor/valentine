import 'package:flutter/material.dart';

import '../../core/ui.dart';

class PalettePreview extends StatelessWidget {
  const PalettePreview({super.key, required this.colors, required this.onEdit});

  final List<Color> colors;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (colors.isNotEmpty) ...[
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final color in colors)
              CircleAvatar(radius: 18, backgroundColor: color),
          ],
        ),
        const SizedBox(height: 10),
      ],
      FilledButton.tonalIcon(
        onPressed: onEdit,
        icon: const Icon(Icons.palette_outlined),
        label: Text(
          colors.isEmpty ? 'Create Color Palette' : 'Edit Color Palette',
        ),
      ),
    ],
  );
}

class PaletteColors extends StatelessWidget {
  const PaletteColors({
    super.key,
    required this.colors,
    required this.busy,
    required this.onRemove,
    this.onAdd,
  });

  final List<Color> colors;
  final bool busy;
  final ValueChanged<int> onRemove;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Heading('Palette'),
      const SizedBox(height: 12),
      Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (var i = 0; i < colors.length; i++)
            IconButton.filled(
              tooltip: 'Remove color ${i + 1}',
              style: IconButton.styleFrom(
                backgroundColor: colors[i],
                minimumSize: const Size.square(56),
                side: const BorderSide(color: Colors.white24),
              ),
              icon: Icon(
                Icons.close,
                color: colors[i].computeLuminance() > .35
                    ? Colors.black
                    : Colors.white,
              ),
              onPressed: () => onRemove(i),
            ),
          if (onAdd != null)
            IconButton.outlined(
              tooltip: 'Add color',
              constraints: const BoxConstraints.tightFor(width: 56, height: 56),
              onPressed: onAdd,
              icon: const Icon(Icons.add),
            ),
        ],
      ),
      if (colors.isEmpty && !busy)
        Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Text(
            onAdd == null
                ? 'Choose a photo with at least two distinct colors.'
                : 'Tap + to add a color.',
            style: const TextStyle(color: muted),
          ),
        ),
    ],
  );
}

import 'package:flutter/material.dart';

import '../../core/ui.dart';
import '../../modes/modes.dart';
import 'reaction.dart';

class ColorSettings extends StatefulWidget {
  const ColorSettings(this.colors, this.onSave, {super.key});
  final MusicColors colors;
  final void Function(List<Color>?, LightMode?) onSave;

  @override
  State<ColorSettings> createState() => _ColorSettingsState();
}

class _ColorSettingsState extends State<ColorSettings> {
  late final manual = [...widget.colors.manual];
  late LightMode? selected = widget.colors.mode;
  late bool useMode = selected != null;

  Future<void> _pick([int? index]) async {
    final color = await pickColor(
      context,
      index == null ? accent : manual[index],
    );
    if (color == null || !mounted) return;
    setState(() {
      if (index == null) {
        manual.add(color);
      } else {
        manual[index] = color;
      }
    });
  }

  Future<void> _select() async {
    final next = await push<LightMode>(context, _SelectMode(selected));
    if (next != null && mounted) setState(() => selected = next);
  }

  void _save() {
    widget.onSave(useMode ? null : manual, useMode ? selected : null);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Color Settings')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('Manual colors')),
              ButtonSegment(value: true, label: Text('Modes')),
            ],
            showSelectedIcon: false,
            selected: {useMode},
            onSelectionChanged: (value) =>
                setState(() => useMode = value.first),
          ),
          const SizedBox(height: 24),
          if (useMode) ...[
            if (selected != null)
              ListTile(
                title: Text(selected!.name),
                trailing: ColorDots(selected!.colors),
              ),
            OutlinedButton(
              onPressed: _select,
              child: Text(
                selected == null ? 'Select mode' : 'Select another mode',
              ),
            ),
          ] else ...[
            const Text(
              'Choose at least two colors for color sync.',
              style: TextStyle(color: muted),
            ),
            for (int i = 0; i < manual.length; i++)
              ListTile(
                onTap: () => _pick(i),
                leading: CircleAvatar(backgroundColor: manual[i]),
                title: Text('Color ${i + 1}'),
                trailing: IconButton(
                  tooltip: 'Remove color',
                  onPressed: () => setState(() => manual.removeAt(i)),
                  icon: const Icon(Icons.remove_circle_outline),
                ),
              ),
            OutlinedButton.icon(
              onPressed: _pick,
              icon: const Icon(Icons.add),
              label: const Text('Add color'),
            ),
          ],
          const SizedBox(height: 24),
          FilledButton(
            onPressed: useMode && selected == null ? null : _save,
            child: const Text('Save'),
          ),
        ],
      ),
    ),
  );
}

class _SelectMode extends StatefulWidget {
  const _SelectMode(this.current);
  final LightMode? current;
  @override
  State<_SelectMode> createState() => _SelectModeState();
}

class _SelectModeState extends State<_SelectMode> {
  late LightMode? choice = widget.current;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Select mode')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          ModePicker(
            selectedId: choice?.id,
            onSelect: (mode) => setState(() => choice = mode),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: choice == null
                ? null
                : () => Navigator.pop(context, choice),
            child: const Text('Continue'),
          ),
        ],
      ),
    ),
  );
}

class ColorDots extends StatelessWidget {
  const ColorDots(this.colors, {super.key});
  final List<Color> colors;
  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (colors.isEmpty)
          const Icon(Icons.palette_outlined, size: 15, color: muted),
        for (final color in colors.take(5))
          Container(
            width: 13,
            height: 13,
            margin: const EdgeInsets.only(right: 4),
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
      ],
    ),
  );
}

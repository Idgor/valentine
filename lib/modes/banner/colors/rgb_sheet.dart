import 'package:flutter/material.dart';

import '../../../core/ui.dart';

Future<Color?> showRgbSheet(
  BuildContext context,
  String label,
  Color initial,
) => showModalBottomSheet<Color>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  useSafeArea: true,
  builder: (_) => _RgbSheet(label, initial),
);

class _RgbSheet extends StatefulWidget {
  const _RgbSheet(this.label, this.initial);

  final String label;
  final Color initial;

  @override
  State<_RgbSheet> createState() => _RgbSheetState();
}

class _RgbSheetState extends State<_RgbSheet> {
  static const _palette = [
    Color(0xFF000000),
    Color(0xFF1E1F23),
    Color(0xFFFFFFFF),
    Color(0xFF007AFF),
    Color(0xFFF9D537),
    Color(0xFFF08C11),
    Color(0xFF26F011),
    Color(0xFF100DFC),
    Color(0xFFCE29B5),
    Color(0xFFF21238),
    Color(0xFF00FFFF),
    Color(0xFF9741DA),
  ];

  late Color _color = widget.initial;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Heading(widget.label),
          Container(
            height: 48,
            decoration: BoxDecoration(
              color: _color,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white24),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [for (final color in _palette) _swatch(color)],
            ),
          ),
          _channel('Red', _color.r, (v) => _color.withValues(red: v)),
          _channel('Green', _color.g, (v) => _color.withValues(green: v)),
          _channel('Blue', _color.b, (v) => _color.withValues(blue: v)),
          FilledButton(
            onPressed: () => Navigator.pop(context, _color),
            child: const Text('Done'),
          ),
        ],
      ),
    ),
  );

  Widget _swatch(Color color) {
    final selected = _color.toARGB32() == color.toARGB32();
    return Semantics(
      button: true,
      selected: selected,
      label:
          '#${color.toARGB32().toRadixString(16).substring(2).toUpperCase()}',
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () => setState(() => _color = color),
        child: Container(
          height: 36,
          width: 36,
          margin: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color,
            border: Border.all(color: Colors.white24),
          ),
          child: selected
              ? Icon(
                  Icons.check_rounded,
                  color: color.computeLuminance() > .4
                      ? Colors.black
                      : Colors.white,
                )
              : null,
        ),
      ),
    );
  }

  Widget _channel(
    String name,
    double component,
    Color Function(double) update,
  ) {
    final value = (component * 255).round();
    return Row(
      children: [
        SizedBox(width: 56, child: Text(name)),
        Expanded(
          child: Slider(
            value: value.toDouble(),
            max: 255,
            divisions: 255,
            semanticFormatterCallback: (v) => '$name: ${v.round()}',
            onChanged: (v) => setState(() => _color = update(v.round() / 255)),
          ),
        ),
        SizedBox(width: 32, child: Text('$value', textAlign: TextAlign.end)),
      ],
    );
  }
}

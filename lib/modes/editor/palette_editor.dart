import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/ui.dart';
import 'editing_guard.dart';
import 'palette_colors.dart';
import 'photo.dart';

Future<List<Color>?> editPalette(
  BuildContext context,
  List<Color> current,
) async {
  final photo = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Heading('Create Color Palette'),
            const SizedBox(height: 16),
            ListTile(
              leading: const Icon(Icons.palette_outlined),
              title: const Text('Select colors manually'),
              onTap: () => Navigator.pop(sheet, false),
            ),
            ListTile(
              leading: const Icon(Icons.image_outlined),
              title: const Text('Choose your mood'),
              subtitle: const Text('Find colors in a photo'),
              onTap: () => Navigator.pop(sheet, true),
            ),
          ],
        ),
      ),
    ),
  );
  if (!context.mounted || photo == null) return null;
  return push<List<Color>>(
    context,
    _PaletteEditor(photo: photo, current: current),
  );
}

class _PaletteEditor extends StatefulWidget {
  const _PaletteEditor({required this.photo, required this.current});
  final bool photo;
  final List<Color> current;

  @override
  State<_PaletteEditor> createState() => _PaletteEditorState();
}

class _PaletteEditorState extends State<_PaletteEditor> {
  late final List<Color> _initial = widget.photo ? [] : widget.current;
  late final _colors = [..._initial];
  File? _photo;
  bool _busy = false;
  bool _failed = false;

  Future<void> _extract() async {
    final file = await choosePhoto(context);
    if (!mounted || file == null) return;
    setState(() {
      _busy = true;
      _failed = false;
      _photo = file;
      _colors.clear();
    });
    try {
      final result = await photoColors(file);
      if (mounted) setState(() => _colors.addAll(result));
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _add() async {
    final color = await pickColor(context, _colors.lastOrNull ?? accent);
    if (mounted && color != null) setState(() => _colors.add(color));
  }

  @override
  Widget build(BuildContext context) => EditingGuard<List<Color>>(
    dirty: !listEquals(_initial, _colors),
    child: Scaffold(
      appBar: AppBar(
        title: Text(
          widget.photo ? 'Choose your mood' : 'Select colors manually',
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (widget.photo) ...[
              if (_photo != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: Image.file(
                    _photo!,
                    height: 208,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) =>
                        const Icon(Icons.broken_image_outlined, size: 64),
                  ),
                ),
              const SizedBox(height: 14),
              if (_busy)
                const LinearProgressIndicator()
              else ...[
                if (_failed)
                  const Text(
                    'Could not find distinct colors in this photo.',
                    style: TextStyle(color: muted),
                  ),
                FilledButton.tonalIcon(
                  onPressed: _extract,
                  icon: const Icon(Icons.image_outlined),
                  label: Text(
                    _failed
                        ? 'Try another photo'
                        : _photo == null
                        ? 'Choose photo'
                        : 'Replace photo',
                  ),
                ),
              ],
              const SizedBox(height: 24),
            ],
            PaletteColors(
              colors: _colors,
              busy: _busy,
              onRemove: (i) => setState(() => _colors.removeAt(i)),
              onAdd: widget.photo ? null : _add,
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(20),
        child: FilledButton(
          onPressed: _colors.isEmpty
              ? null
              : () => Navigator.pop(context, _colors),
          child: const Text('Save palette'),
        ),
      ),
    ),
  );
}

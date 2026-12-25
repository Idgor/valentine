import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/ui.dart';
import '../catalog/light_mode.dart';
import '../catalog/mode_store.dart';
import 'cover_picker.dart';
import 'editing_guard.dart';
import 'palette_colors.dart';
import 'palette_editor.dart';
import 'photo.dart';

void editMode(BuildContext context, [LightMode? mode]) {
  push<void>(context, ModeEditor(original: mode));
}

class ModeEditor extends StatefulWidget {
  const ModeEditor({super.key, required this.original});
  final LightMode? original;

  @override
  State<ModeEditor> createState() => _ModeEditorState();
}

class _ModeEditorState extends State<ModeEditor> {
  late String _name = widget.original?.name ?? '';
  late ModeEffect? _effect = widget.original?.effect;
  late List<Color> _colors = widget.original?.colors ?? [];
  late String? _cover = widget.original?.cover;
  File? _photo;
  bool _busy = false;

  bool get _dirty =>
      _name != (widget.original?.name ?? '') ||
      _effect != widget.original?.effect ||
      !listEquals(_colors, widget.original?.colors ?? const <Color>[]) ||
      _cover != widget.original?.cover ||
      _photo != null;

  bool get _ready =>
      !_busy &&
      _name.trim().isNotEmpty &&
      _effect != null &&
      _colors.isNotEmpty;

  Future<void> _save() async {
    if (!_ready) return;
    setState(() => _busy = true);
    try {
      await context.read<Modes>().save(
        original: widget.original,
        name: _name,
        effect: _effect!,
        colors: _colors,
        photo: _photo,
        keepCover: _cover != null,
      );
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      notice(context, 'Unable to save this mode. Check storage and try again.');
    }
  }

  Future<void> _palette() async {
    FocusScope.of(context).unfocus();
    final colors = await editPalette(context, _colors);
    if (mounted && colors != null) setState(() => _colors = colors);
  }

  Future<void> _chooseCover() async {
    FocusScope.of(context).unfocus();
    final photo = await choosePhoto(context);
    if (mounted && photo != null) setState(() => _photo = photo);
  }

  @override
  Widget build(BuildContext context) => EditingGuard<void>(
    dirty: _dirty,
    busy: _busy,
    child: Scaffold(
      appBar: AppBar(
        title: Text(
          widget.original == null ? 'Create custom mode' : 'Edit mode',
        ),
      ),
      body: SafeArea(
        child: IgnorePointer(
          ignoring: _busy,
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.all(20),
            children: [
              CoverPicker(
                colors: _colors,
                cover: _cover,
                photo: _photo,
                onChoose: _chooseCover,
                onReset: () => setState(() {
                  _photo = null;
                  _cover = null;
                }),
              ),
              const SizedBox(height: 24),
              TextFormField(
                initialValue: _name,
                maxLength: 15,
                decoration: const InputDecoration(
                  labelText: 'Mode name',
                  hintText: 'Up to 15 characters',
                ),
                onChanged: (name) => setState(() => _name = name),
              ),
              const SizedBox(height: 16),
              const Heading('Transition'),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final effect in ModeEffect.editable)
                    ChoiceChip(
                      label: Text(effect.label),
                      selected: _effect == effect,
                      onSelected: (_) => setState(() => _effect = effect),
                    ),
                ],
              ),
              const SizedBox(height: 24),
              PalettePreview(colors: _colors, onEdit: _palette),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(20),
        child: FilledButton(
          onPressed: _ready ? _save : null,
          child: Text(_busy ? 'Saving…' : 'Save'),
        ),
      ),
    ),
  );
}

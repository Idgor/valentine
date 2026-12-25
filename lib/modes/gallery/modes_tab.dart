import 'package:flutter/material.dart';

import '../catalog/light_mode.dart';
import '../editor/mode_editor.dart';
import 'banner_card.dart';
import 'mode_picker.dart';

class ModesTab extends StatelessWidget {
  const ModesTab({
    super.key,
    required this.selectedId,
    required this.onSelect,
    required this.playback,
  });
  final String? selectedId;
  final ValueChanged<LightMode> onSelect;
  final Widget playback;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 32, 16, 32),
      children: [
        const BannerCard(),
        const SizedBox(height: 16),
        FilledButton.tonal(
          onPressed: () => editMode(context),
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.add),
              SizedBox(width: 8),
              Flexible(child: Text('Create custom mode')),
            ],
          ),
        ),
        if (selectedId != null) ...[const SizedBox(height: 16), playback],
        const SizedBox(height: 24),
        ModePicker(
          key: const ValueKey('catalog'),
          selectedId: selectedId,
          onSelect: onSelect,
          manage: true,
        ),
      ],
    );
  }
}

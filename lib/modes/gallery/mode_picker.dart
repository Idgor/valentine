import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/ui.dart';
import '../catalog/light_mode.dart';
import '../catalog/mode_store.dart';
import '../editor/mode_editor.dart';
import 'mode_tile.dart';

class ModePicker extends StatelessWidget {
  const ModePicker({
    super.key,
    required this.onSelect,
    this.selectedId,
    this.includeCustom = true,
    this.manage = false,
  });
  final String? selectedId;
  final ValueChanged<LightMode> onSelect;
  final bool includeCustom;
  final bool manage;

  @override
  Widget build(BuildContext context) {
    final all = context.watch<Modes>().all;
    final custom = all.where((item) => item.custom).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _row(
          'Glow modes',
          all.where((item) => item.id.startsWith('glow')).toList(),
        ),
        const SizedBox(height: 24),
        _row(
          'Transitions modes',
          all.where((item) => item.id.startsWith('transition')).toList(),
        ),
        if (includeCustom && (manage || custom.isNotEmpty)) ...[
          const SizedBox(height: 24),
          if (custom.isNotEmpty)
            _row('Custom modes', custom)
          else ...[
            const Heading('Custom modes'),
            const SizedBox(height: 12),
            Card(
              child: ListTile(
                onTap: () => editMode(context),
                leading: const Icon(Icons.add_photo_alternate_outlined),
                title: const Text('Create your first mode'),
                trailing: const Icon(Icons.chevron_right),
              ),
            ),
          ],
        ],
      ],
    );
  }

  Widget _row(String title, List<LightMode> items) => Column(
    children: [
      Heading(title),
      const SizedBox(height: 12),
      SizedBox(
        height: 164,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          separatorBuilder: (_, _) => const SizedBox(width: 12),
          itemCount: items.length,
          itemBuilder: (context, index) {
            final mode = items[index];
            return ModeTile(
              mode: mode,
              selected: mode.id == selectedId,
              manage: manage,
              select: () => onSelect(mode),
            );
          },
        ),
      ),
    ],
  );
}

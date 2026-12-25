import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/ui.dart';
import '../../lights/lights.dart';
import 'group_card.dart';
import 'group_details.dart';
import 'group_editor.dart';

class GroupsList extends StatelessWidget {
  const GroupsList({super.key});
  @override
  Widget build(BuildContext context) {
    final lights = context.watch<Lights>();
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        if (lights.groups.isEmpty)
          const InfoPanel(
            'No groups yet',
            'Control multiple lights together, even across different rooms.',
            Icons.hub_outlined,
          ),
        for (final group in lights.groups.values) ...[
          GroupCard(
            group,
            onOpen: () => push<void>(context, GroupDetails(group)),
          ),
          const SizedBox(height: 16),
        ],
        FilledButton.icon(
          onPressed: () => push<void>(context, const GroupEditor()),
          icon: const Icon(Icons.add),
          label: const Text('Create a group'),
        ),
      ],
    );
  }
}

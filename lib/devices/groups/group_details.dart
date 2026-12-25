import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/ui.dart';
import '../../lights/lights.dart';
import 'group_card.dart';
import 'group_editor.dart';

class GroupDetails extends StatelessWidget {
  const GroupDetails(this.group, {super.key});
  final LightGroup group;
  @override
  Widget build(BuildContext context) {
    final lights = context.watch<Lights>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Group'),
        actions: [
          TextButton(
            onPressed: () => push<void>(context, GroupEditor(group: group)),
            child: const Text('Edit'),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            GroupCard(group),
            const SizedBox(height: 22),
            const Heading('Added devices'),
            const SizedBox(height: 12),
            Card(
              child: Column(
                children: [
                  for (final lamp in lights.members(group))
                    SwitchListTile(
                      title: Text(lamp.name),
                      subtitle: Text(lamp.link.label),
                      secondary: Icon(Icons.lightbulb, color: lamp.color),
                      value: lamp.power,
                      onChanged: (v) => lights.setPower(lamp, v),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            TextButton(
              onPressed: () async {
                final remove = await confirm(
                  context,
                  'Delete group?',
                  'Your lights will remain in All Lights.',
                );
                if (remove && context.mounted) {
                  lights.deleteGroup(group);
                  Navigator.pop(context);
                }
              },
              child: const Text(
                'Delete group',
                style: TextStyle(color: Colors.redAccent),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

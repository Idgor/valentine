import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/ui.dart';
import '../../lights/lights.dart';
import '../discovery/adding_device.dart';

class GroupEditor extends StatefulWidget {
  const GroupEditor({super.key, this.group});
  final LightGroup? group;
  @override
  State<GroupEditor> createState() => _GroupEditorState();
}

class _GroupEditorState extends State<GroupEditor> {
  late final selected = {...?widget.group?.members};
  late String name = widget.group?.name ?? '';
  bool get valid {
    final group = widget.group;
    if (name.trim().isEmpty || selected.isEmpty) return false;
    return group == null ||
        group.name != name.trim() ||
        group.members.length != selected.length ||
        !selected.containsAll(group.members);
  }

  @override
  Widget build(BuildContext context) {
    final lights = context.watch<Lights>();
    final edit = widget.group != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(edit ? 'Edit group' : 'Create a group'),
        actions: [
          IconButton(
            tooltip: 'Add a light',
            onPressed: () => push<void>(context, const AddingDevice()),
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            TextFormField(
              initialValue: name,
              maxLength: 15,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Group name'),
              onChanged: (v) => setState(() => name = v),
            ),
            if (lights.devices.isEmpty)
              InfoPanel(
                'Add a light',
                'You need at least one light to create a group.',
                Icons.lightbulb_outline,
                action: TextButton(
                  onPressed: () => push<void>(context, const AddingDevice()),
                  child: const Text('Add a light'),
                ),
              ),
            for (final added in [true, false])
              if (lights.devices.keys.any(
                (id) => selected.contains(id) == added,
              )) ...[
                const SizedBox(height: 18),
                Heading(added ? 'Added devices' : 'Other devices'),
                const SizedBox(height: 10),
                Card(
                  child: Column(
                    children: [
                      for (final lamp in lights.devices.values.where(
                        (l) => selected.contains(l.id) == added,
                      ))
                        CheckboxListTile(
                          value: added,
                          title: Text(lamp.name),
                          subtitle: Text(lamp.connection),
                          onChanged: (value) => setState(() {
                            if (added) {
                              selected.remove(lamp.id);
                            } else {
                              selected.add(lamp.id);
                            }
                          }),
                        ),
                    ],
                  ),
                ),
              ],
            const SizedBox(height: 30),
            FilledButton(
              onPressed: valid
                  ? () {
                      lights.saveGroup(name, selected.toList(), widget.group);
                      Navigator.pop(context);
                    }
                  : null,
              child: Text(edit ? 'Save' : 'Create'),
            ),
          ],
        ),
      ),
    );
  }
}

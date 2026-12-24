import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/ui.dart';
import '../lights/lights.dart';
import '../modes/modes.dart';
import 'discovery/adding_device.dart';
import 'groups/groups_list.dart';
import 'lamp_row.dart';

class DevicesScreen extends StatelessWidget {
  const DevicesScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final lights = context.watch<Lights>();
    final modes = context.watch<Modes>();
    void add() => push<void>(context, const AddingDevice());
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('My devices'),
          actions: [
            IconButton(
              tooltip: 'Add a light',
              onPressed: add,
              icon: const Icon(Icons.add_rounded),
            ),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: 'All Lights'),
              Tab(text: 'Groups'),
            ],
          ),
        ),
        body: SafeArea(
          child: TabBarView(
            children: [
              ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  if (lights.devices.isEmpty)
                    InfoPanel(
                      'Add your first light',
                      'Look for nearby Bluetooth lights or connect a HomeKit or Matter device.',
                      Icons.lightbulb_outline_rounded,
                      action: FilledButton.icon(
                        onPressed: add,
                        icon: const Icon(Icons.add),
                        label: const Text('Add a light'),
                      ),
                    ),
                  for (final lamp in lights.devices.values)
                    LampRow(lamp, effect: modes.byId(lamp.effect)?.name),
                ],
              ),
              const GroupsList(),
            ],
          ),
        ),
      ),
    );
  }
}

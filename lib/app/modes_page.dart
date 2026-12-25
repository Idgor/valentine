import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/ui.dart';
import '../lights/lights.dart';
import '../lights/effects.dart';
import '../modes/modes.dart';

class ModesPage extends StatelessWidget {
  const ModesPage({super.key});
  @override
  Widget build(BuildContext context) {
    final id = context.select<Lights, String?>((l) => l.selectedEffect);
    final selected = context.watch<Modes>().byId(id);
    final controller = context.watch<Effects>();
    return ModesTab(
      selectedId: selected?.id,
      onSelect: (mode) {
        if (!context.read<Lights>().hasTarget) {
          openDevices(context);
          return;
        }
        controller.select(mode);
      },
      playback: Card(
        child: ListTile(
          leading: IconButton.filled(
            tooltip: controller.playing ? 'Stop' : 'Start',
            onPressed: () {
              if (selected == null) return;
              controller.playing ? controller.stop() : controller.play();
            },
            icon: Icon(
              controller.playing
                  ? Icons.stop_rounded
                  : Icons.play_arrow_rounded,
            ),
          ),
          title: Text(selected?.name ?? ''),
          trailing: DropdownButton<ModeSpeed>(
            value: controller.speed,
            underline: const SizedBox.shrink(),
            items: const [
              DropdownMenuItem(value: ModeSpeed.slowly, child: Text('Slowly')),
              DropdownMenuItem(value: ModeSpeed.normal, child: Text('Normal')),
              DropdownMenuItem(value: ModeSpeed.fast, child: Text('Fast')),
            ],
            onChanged: (v) => controller.setSpeed(v!),
          ),
        ),
      ),
    );
  }
}

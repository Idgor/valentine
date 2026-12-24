import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/ui.dart';
import '../lights/lights.dart';

Future<void> _tryConnect(BuildContext context, Lamp lamp) async {
  final lights = context.read<Lights>();
  if (lamp.link == LinkState.connecting) return;
  do {
    await lights.select(lamp);
    if (!context.mounted || lamp.link != LinkState.error) return;
  } while (await confirm(
        context,
        'Connection Error',
        lamp.error ?? 'Could not connect to ${lamp.name}.',
        action: 'Try again',
      ) &&
      context.mounted);
}

class LampRow extends StatelessWidget {
  const LampRow(this.lamp, {super.key, this.effect});
  final Lamp lamp;
  final String? effect;
  @override
  Widget build(BuildContext context) {
    final lights = context.watch<Lights>();
    final active = lights.single == lamp;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 6,
          ),
          leading: CircleAvatar(
            backgroundColor: lamp.color.withValues(alpha: .12),
            child: Icon(
              lamp.homeKit ? Icons.home_outlined : Icons.lightbulb_rounded,
              color: lamp.color,
            ),
          ),
          title: Text(lamp.name),
          subtitle: Text(
            '${lamp.connection} · ${lamp.link.label}${effect == null ? '' : '\n$effect'}',
            style: TextStyle(
              color: lamp.link == LinkState.error ? Colors.redAccent : muted,
            ),
          ),
          trailing: lamp.link == LinkState.connecting
              ? const SizedBox.square(
                  dimension: 22,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Icon(
                  active
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  color: active ? accent : muted,
                ),
          onTap: () => _tryConnect(context, lamp),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/ui.dart';
import '../../lights/lights.dart';
import '../../modes/modes.dart';
import '../../music/music.dart';
import 'group_panel.dart';

class GroupCard extends StatelessWidget {
  const GroupCard(this.group, {super.key, this.onOpen});
  final LightGroup group;
  final VoidCallback? onOpen;
  @override
  Widget build(BuildContext context) {
    final lights = context.watch<Lights>();
    final members = lights.members(group);
    final music = context.read<Music>();
    final title = context.select<Music, String?>(
      (m) => m.titleFor(group.track),
    );
    final mode = context.watch<Modes>().byId(group.effect);
    final isOn = members.isNotEmpty && members.every((d) => d.power);
    final active = lights.group == group;
    final hasError = members.any((d) => d.link == LinkState.error);
    return Card(
      child: Column(
        children: [
          ListTile(
            leading: Icon(Icons.hub_rounded, color: active ? mint : muted),
            title: Text(group.name),
            subtitle: Text(
              '${members.length} ${members.length == 1 ? 'light' : 'lights'}${active ? ' · Active' : ''}',
            ),
            trailing: onOpen == null
                ? null
                : const Icon(Icons.chevron_right_rounded),
            onTap: onOpen,
          ),
          SwitchListTile(
            title: const Text('Turn on all devices'),
            value: active && isOn,
            onChanged: (value) => lights.powerGroup(group, value),
          ),
          if (hasError)
            ListTile(
              title: const Text(
                'Connection Error',
                style: TextStyle(color: Colors.redAccent),
              ),
              trailing: TextButton(
                onPressed: () => lights.powerGroup(group, true),
                child: const Text('Try again'),
              ),
            ),
          const Divider(height: 1),
          ListTile(
            leading: CircleAvatar(
              radius: 15,
              backgroundColor: members.firstOrNull?.color ?? accent,
            ),
            title: const Text('Whole group color'),
            subtitle: mode == null ? null : Text(mode.name),
            trailing: const Icon(Icons.tune_rounded),
            onTap: () => push<void>(context, GroupPanel(group)),
          ),
          if (title != null)
            ListTile(
              leading: const Icon(Icons.graphic_eq_rounded),
              title: Text(title),
              trailing: const Icon(Icons.play_circle_outline_rounded),
              onTap: () async {
                if (!active || !isOn) await lights.powerGroup(group, true);
                if (context.mounted) {
                  await music.openGroup(
                    context,
                    group.track!,
                    hasPalette: group.hasPalette,
                  );
                }
              },
            ),
        ],
      ),
    );
  }
}

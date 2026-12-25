import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/ui.dart';
import '../../lights/lights.dart';
import '../library/track_cover.dart';
import '../sync/color_settings.dart';
import '../sync/reaction.dart';
import 'controls.dart';
import 'music_actions.dart';

class PlayerPage extends StatefulWidget {
  const PlayerPage(this.actions, {super.key, this.editColors = false});
  final MusicActions actions;
  final bool editColors;
  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage> {
  @override
  void initState() {
    super.initState();
    if (widget.editColors) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.actions.editColors(context);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final actions = widget.actions;
    final s = actions.session;
    final track = s.track;
    if (track == null) return Scaffold(appBar: AppBar());
    return Scaffold(
      appBar: AppBar(
        title: Text(
          s.group != null
              ? 'Group music'
              : s.isMic
              ? 'Sync with mic'
              : 'Now playing',
        ),
        actions: [
          if (track.local)
            IconButton(
              tooltip: 'Delete',
              onPressed: s.busy
                  ? null
                  : () async {
                      if (await actions.delete(context, track) &&
                          context.mounted) {
                        Navigator.pop(context);
                      }
                    },
              icon: const Icon(Icons.delete_outline),
            ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Center(
              child: TrackCover(
                track,
                MediaQuery.sizeOf(context).shortestSide * .5,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              s.isMic ? 'Turn sound into light' : track.title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            Text(
              s.isMic
                  ? (s.playing ? 'Listening' : 'Microphone off')
                  : track.artist,
              textAlign: TextAlign.center,
              style: const TextStyle(color: muted),
            ),
            const SizedBox(height: 18),
            PlaybackProgress(s),
            const SizedBox(height: 12),
            Center(child: PlaybackControls(actions)),
            if (s.error != null)
              Text(
                s.error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.redAccent),
              ),
            if (!context.select<Lights, bool>((l) => l.hasTarget))
              TextButton.icon(
                onPressed: () => openDevices(context),
                icon: const Icon(Icons.lightbulb_outline),
                label: const Text('Connect lights'),
              ),
            const SizedBox(height: 22),
            DropdownButtonFormField<Reaction>(
              initialValue: s.colors.reaction,
              decoration: const InputDecoration(labelText: 'Light reaction'),
              items: [
                for (final choice in Reaction.values)
                  DropdownMenuItem(value: choice, child: Text(choice.label)),
              ],
              onChanged: (value) => actions.saveColors(choice: value),
            ),
            const SizedBox(height: 14),
            ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              tileColor: panel,
              title: const Text('Color Settings'),
              subtitle: Text(s.colors.mode?.name ?? 'Manual colors'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ColorDots(s.colors.colors),
                  const Icon(Icons.chevron_right),
                ],
              ),
              onTap: () => widget.actions.editColors(context),
            ),
          ],
        ),
      ),
    );
  }
}

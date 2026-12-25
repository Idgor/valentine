import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/ui.dart';
import '../music_controller.dart';
import 'track_tile.dart';

class AddFileButton extends StatelessWidget {
  const AddFileButton({super.key});
  @override
  Widget build(BuildContext context) {
    return FilledButton.tonalIcon(
      onPressed: () => context.read<Music>().actions.importFile(context),
      icon: const Icon(Icons.add),
      label: const Text('Add music from files'),
    );
  }
}

class LocalLibrary extends StatelessWidget {
  const LocalLibrary({
    super.key,
    required this.selected,
    required this.onChanged,
  });
  final String? selected;
  final ValueChanged<String?>? onChanged;

  @override
  Widget build(BuildContext context) {
    final music = context.watch<Music>();
    final tracks = music.session.library.tracks;
    return Scaffold(
      appBar: AppBar(title: const Text('Your music')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const AddFileButton(),
            const SizedBox(height: 18),
            if (tracks.isEmpty)
              const InfoPanel(
                'No music yet',
                'Add files from your device.',
                Icons.library_music_outlined,
              ),
            for (final track in tracks)
              TrackTile(
                track,
                onChanged == null ? music.session.track?.id : selected,
                onChanged == null
                    ? null
                    : (id) {
                        onChanged!(id);
                        Navigator.pop(context);
                      },
              ),
          ],
        ),
      ),
    );
  }
}

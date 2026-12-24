import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/ui.dart';
import '../music_controller.dart';
import '../sync/sync_options.dart';
import 'local_library.dart';
import 'track.dart';
import 'track_tile.dart';

class MusicTab extends StatelessWidget {
  const MusicTab({super.key});

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 2,
    child: Column(
      children: [
        const TabBar(
          labelPadding: EdgeInsets.zero,
          tabs: [
            Tab(text: 'Music Collection'),
            Tab(text: 'Sync Options'),
          ],
        ),
        Expanded(
          child: TabBarView(
            children: [
              ListView(
                key: const PageStorageKey('music'),
                padding: const EdgeInsets.all(20),
                children: const [_Collection()],
              ),
              const SyncOptions(),
            ],
          ),
        ),
      ],
    ),
  );
}

class GroupMusicPicker extends StatelessWidget {
  const GroupMusicPicker({
    super.key,
    required this.selectedId,
    required this.onChanged,
  });
  final String? selectedId;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) =>
      _Collection(selectedId: selectedId, onChanged: onChanged);
}

class _Collection extends StatelessWidget {
  const _Collection({this.selectedId, this.onChanged});
  final String? selectedId;
  final ValueChanged<String?>? onChanged;

  @override
  Widget build(BuildContext context) {
    final music = context.watch<Music>();
    final tracks = music.session.library.tracks;
    final current = onChanged == null ? music.session.track?.id : selectedId;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Heading(
          'Your music',
          trailing: TextButton(
            onPressed: () => push<void>(
              context,
              LocalLibrary(selected: current, onChanged: onChanged),
            ),
            child: const Text('View all'),
          ),
        ),
        if (tracks.isEmpty)
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: Text(
              'No tracks yet. Add MP3, AAC or M4A files.',
              style: TextStyle(color: muted),
            ),
          ),
        for (final track in tracks.take(3))
          TrackTile(track, current, onChanged),
        const AddFileButton(),
        const SizedBox(height: 26),
        const Heading('Music Collection'),
        const SizedBox(height: 14),
        for (final track in Track.collection)
          TrackTile(track, current, onChanged),
      ],
    );
  }
}

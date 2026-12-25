import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/ui.dart';
import '../../core/youtube.dart';
import '../library/music_library.dart';
import '../library/track.dart';
import '../library/track_cover.dart';
import '../music_controller.dart';

class SyncOptions extends StatefulWidget {
  const SyncOptions({super.key});
  @override
  State<SyncOptions> createState() => _SyncState();
}

class _SyncState extends State<SyncOptions> with AutomaticKeepAliveClientMixin {
  String link = '';
  @override
  bool get wantKeepAlive => true;

  Future<void> _youtube() async {
    if (link.isEmpty) return;
    FocusScope.of(context).unfocus();
    final music = context.read<Music>();
    final video = await downloadYoutube(context, link, audioOnly: true);
    if (video == null) return;
    final track = Track.youtube(video.title, video.file.path);
    try {
      if (mounted) await music.openTrack(context, track);
    } finally {
      if (music.session.track != track) await discard(video.file);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return ListView(
      padding: const EdgeInsets.all(20),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        const Heading('Sync with mic'),
        const SizedBox(height: 12),
        Material(
          color: panel,
          borderRadius: BorderRadius.circular(20),
          child: ListTile(
            contentPadding: const EdgeInsets.all(16),
            leading: const TrackCover(Track.mic, 50),
            title: const Text('Turn sound into light'),
            subtitle: const Text('React to sound around you.'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () async {
              final music = context.read<Music>();
              if (await music.actions.permission(context) && context.mounted) {
                await music.openTrack(context, Track.mic);
              }
            },
          ),
        ),
        const SizedBox(height: 28),
        const Heading('Sync with video audio'),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: panel,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Sync to the audio of a video up to 7 minutes long.',
                style: TextStyle(color: muted),
              ),
              const SizedBox(height: 16),
              TextField(
                keyboardType: TextInputType.url,
                autocorrect: false,
                decoration: const InputDecoration(
                  hintText: 'Paste a video link',
                  prefixIcon: Icon(Icons.link),
                ),
                onChanged: (text) => setState(() => link = text.trim()),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: link.isEmpty ? null : _youtube,
                icon: const Icon(Icons.graphic_eq),
                label: const Text('Synchronize'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

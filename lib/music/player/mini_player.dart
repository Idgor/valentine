import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/ui.dart';
import '../library/track_cover.dart';
import '../music_controller.dart';
import '../sync/color_settings.dart';
import 'controls.dart';

class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    final music = context.watch<Music>();
    final s = music.session;
    final track = s.track;
    if (track == null || MediaQuery.viewInsetsOf(context).bottom > 0) {
      return const SizedBox.shrink();
    }
    return Material(
      color: panel,
      child: InkWell(
        onTap: () => music.showPlayer(context),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PlaybackProgress(s, compact: true),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
              child: Row(
                children: [
                  TrackCover(track, 42),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.error ?? track.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 5),
                        ColorDots(s.colors.colors),
                      ],
                    ),
                  ),
                  PlaybackControls(music.actions, compact: true),
                  IconButton(
                    onPressed: s.busy ? null : s.close,
                    tooltip: 'Close',
                    icon: const Icon(Icons.close, size: 20),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

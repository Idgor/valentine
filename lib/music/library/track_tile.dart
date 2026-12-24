import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/ui.dart';
import '../music_controller.dart';
import 'track.dart';
import 'track_cover.dart';

class TrackTile extends StatelessWidget {
  const TrackTile(this.track, this.current, this.assign, {super.key});
  final Track track;
  final String? current;
  final ValueChanged<String?>? assign;

  @override
  Widget build(BuildContext context) {
    final music = context.read<Music>();
    final selected = current == track.id;
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Material(
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        color: selected ? accent.withValues(alpha: .20) : panel,
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 3,
          ),
          leading: TrackCover(track, 50),
          title: Text(
            track.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Text(
            track.artist,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: muted),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (selected)
                Icon(
                  assign == null ? Icons.graphic_eq : Icons.check_circle,
                  color: accent,
                ),
              if (track.local)
                IconButton(
                  tooltip: 'Delete',
                  icon: const Icon(Icons.delete_outline, color: muted),
                  onPressed: () async {
                    final deleted = await music.actions.delete(context, track);
                    if (deleted && selected && context.mounted) {
                      assign?.call(null);
                    }
                  },
                ),
            ],
          ),
          onTap: () {
            if (assign == null) {
              music.openTrack(context, track);
            } else {
              assign!(selected ? null : track.id);
            }
          },
        ),
      ),
    );
  }
}

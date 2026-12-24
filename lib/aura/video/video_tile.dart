import 'package:flutter/material.dart';

import '../../core/ui.dart';
import '../library/video.dart';
import 'playback_controls.dart' show timestamp;

class VideoTile extends StatelessWidget {
  const VideoTile({
    super.key,
    required this.video,
    required this.onTap,
    required this.onDelete,
  });

  final AuraVideo video;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: video.busy || video.deleting ? null : onTap,
    onLongPress: video.deleting ? null : onDelete,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: ColoredBox(color: panel, child: _content()),
    ),
  );

  Widget _content() {
    if (video.busy || video.deleting) {
      final progress = video.progress ?? 0;
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(value: progress == 0 ? null : progress),
            const SizedBox(height: 10),
            Text(video.deleting ? 'Deleting…' : '${(progress * 100).round()}%'),
          ],
        ),
      );
    }
    if (!video.ready) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Text(
            video.error ?? 'Tap to process',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.file(
          video.cover,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => const Icon(Icons.movie_outlined),
        ),
        const Center(
          child: CircleAvatar(
            backgroundColor: Colors.black54,
            foregroundColor: Colors.white,
            child: Icon(Icons.play_arrow_rounded),
          ),
        ),
        Positioned(
          right: 8,
          bottom: 8,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.black87,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(timestamp(video.duration!)),
          ),
        ),
      ],
    );
  }
}

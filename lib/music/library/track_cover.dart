import 'package:flutter/material.dart';

import 'track.dart';

class TrackCover extends StatelessWidget {
  const TrackCover(this.track, this.size, {super.key});
  final Track track;
  final double size;

  @override
  Widget build(BuildContext context) {
    final image = track.image;
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * .20),
      child: SizedBox.square(
        dimension: size,
        child: image == null
            ? DecoratedBox(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xff6e5ad8), Color(0xff302e66)],
                  ),
                ),
                child: Icon(switch (track.source) {
                  Source.mic => Icons.mic_none_rounded,
                  Source.youtube => Icons.link_rounded,
                  _ => Icons.music_note_rounded,
                }, size: size * .55),
              )
            : Image.asset(
                image,
                fit: BoxFit.cover,
                cacheWidth: (size * MediaQuery.devicePixelRatioOf(context))
                    .ceil(),
              ),
      ),
    );
  }
}

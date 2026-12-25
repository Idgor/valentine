import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import 'playback.dart';

String timestamp(Duration time) {
  String digits(int n) => n.toString().padLeft(2, '0');
  final hours = time.inHours;
  return '${hours > 0 ? '$hours:' : ''}${digits(time.inMinutes % 60)}:${digits(time.inSeconds % 60)}';
}

class PlaybackControls extends StatelessWidget {
  const PlaybackControls({
    super.key,
    required this.session,
    required this.state,
    required this.drag,
    required this.onDrag,
    required this.onOpen,
  });

  final Playback session;
  final VideoPlayerValue state;
  final double? drag;
  final ValueChanged<double?> onDrag;
  final ValueChanged<int> onOpen;

  @override
  Widget build(BuildContext context) {
    final max = state.duration.inMilliseconds.toDouble();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Slider(
          value: (drag ?? state.position.inMilliseconds.toDouble()).clamp(
            0,
            max,
          ),
          max: max,
          onChanged: onDrag,
          onChangeEnd: (v) {
            onDrag(null);
            session.seek(v);
          },
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              timestamp(
                drag == null
                    ? state.position
                    : Duration(milliseconds: drag!.round()),
              ),
            ),
            if (session.canSkip)
              IconButton(
                tooltip: 'Previous',
                onPressed: () => onOpen(-1),
                icon: const Icon(Icons.skip_previous_rounded),
              ),
            IconButton.filled(
              tooltip: session.finished
                  ? 'Replay'
                  : state.isPlaying
                  ? 'Pause'
                  : 'Play',
              onPressed: session.finished ? () => onOpen(0) : session.toggle,
              icon: Icon(
                session.finished
                    ? Icons.replay_rounded
                    : state.isPlaying
                    ? Icons.pause_rounded
                    : Icons.play_arrow_rounded,
              ),
            ),
            if (session.canSkip)
              IconButton(
                tooltip: 'Next',
                onPressed: () => onOpen(1),
                icon: const Icon(Icons.skip_next_rounded),
              ),
            Text(timestamp(state.duration)),
          ],
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';

import '../sync/rhythm.dart';
import 'music_actions.dart';
import 'playback.dart';

class PlaybackControls extends StatelessWidget {
  const PlaybackControls(this.actions, {super.key, this.compact = false});
  final MusicActions actions;
  final bool compact;
  @override
  Widget build(BuildContext context) {
    final s = actions.session;
    Widget skip(int direction) => IconButton(
      onPressed: s.busy ? null : () => s.skip(direction),
      tooltip: direction < 0 ? 'Previous' : 'Next',
      iconSize: compact ? 22 : 34,
      visualDensity: compact ? VisualDensity.compact : VisualDensity.standard,
      icon: Icon(
        direction < 0 ? Icons.skip_previous_rounded : Icons.skip_next_rounded,
      ),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (s.canSkip) skip(-1),
        IconButton.filled(
          onPressed: s.busy ? null : () => actions.toggle(context),
          tooltip: s.playing ? 'Pause' : 'Start',
          iconSize: compact ? 24 : 44,
          icon: s.busy
              ? const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Icon(
                  s.playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                ),
        ),
        if (s.canSkip) skip(1),
      ],
    );
  }
}

class PlaybackProgress extends StatelessWidget {
  const PlaybackProgress(this.s, {super.key, this.compact = false});
  final Playback s;
  final bool compact;

  String _time(Duration time) =>
      '${time.inMinutes}:${(time.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Pulse>(
    valueListenable: s.pulse,
    builder: (_, pulse, _) {
      final end = s.audio.duration;
      final position = s.audio.position;
      final fraction = end == Duration.zero
          ? 0.0
          : (position.inMilliseconds / end.inMilliseconds).clamp(0.0, 1.0);
      if (s.isMic || compact) {
        return LinearProgressIndicator(
          value: s.isMic ? (s.playing ? pulse.strength : 0) : fraction,
          minHeight: compact ? 2 : 8,
        );
      }
      return Column(
        children: [
          Slider(
            value: fraction,
            onChanged: s.busy ? null : (value) => s.seek(end * value),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [Text(_time(position)), Text(_time(end))],
          ),
        ],
      );
    },
  );
}

import 'dart:async';
import 'dart:io';

import 'package:just_audio/just_audio.dart';

import '../library/music_library.dart';
import '../library/track.dart';
import '../sync/rhythm.dart';

class TrackAudio {
  TrackAudio(
    this.library, {
    required this.onStopped,
    required this.onError,
    required this.onPulse,
  });

  final MusicLibrary library;
  final void Function({required bool completed}) onStopped;
  final void Function() onError;
  final void Function(Pulse) onPulse;
  AudioPlayer? _player;
  Timeline? _timeline;
  Timer? _timer;
  Track? track;

  bool get completed => _player?.processingState == ProcessingState.completed;
  Duration get position => _player?.position ?? Duration.zero;
  Duration get duration => _player?.duration ?? Duration.zero;

  Future<void> load(
    Track next, {
    required bool Function() disposed,
    required void Function(Pulse) onLoaded,
  }) async {
    AudioPlayer? candidate;
    try {
      Timeline? timeline;
      if (next.source != Source.mic) {
        timeline = await library.prepare(next);
        candidate = AudioPlayer();
        if (next.source == Source.collection) {
          await candidate.setAsset(next.asset);
        } else {
          await candidate.setFilePath(library.location(next));
        }
      }
      if (disposed()) throw StateError('Closed');
      await release();
      if (disposed()) throw StateError('Closed');
      _player = candidate;
      if (candidate != null) _listen(candidate);
      _timeline = timeline;
      track = next;
      onLoaded(timeline?.at(Duration.zero) ?? Pulse.quiet);
    } catch (_) {
      await candidate?.dispose();
      rethrow;
    }
  }

  void _listen(AudioPlayer player) {
    player.playerStateStream.listen((state) {
      if (player != _player) return;
      if (state.processingState == ProcessingState.completed) {
        onStopped(completed: true);
      } else if (!state.playing && !player.playing) {
        onStopped(completed: false);
      }
    });
    player.errorStream.listen((_) {
      if (player == _player) onError();
    });
  }

  Future<void> rewind() => _player!.seek(Duration.zero);

  Future<void> seek(Duration position) async {
    final player = _player;
    if (player == null) return;
    try {
      await player.seek(position);
      _tick();
    } catch (_) {
      onError();
    }
  }

  void _tick() {
    final timeline = _timeline;
    if (timeline != null) onPulse(timeline.at(position));
  }

  void play({required bool Function() current}) {
    final player = _player;
    if (player == null) return;
    unawaited(
      player.play().then(
        (_) {
          if (current() && !player.playing) onStopped(completed: false);
        },
        onError: (Object _) {
          if (current()) onError();
        },
      ),
    );
    _timer = Timer.periodic(const Duration(milliseconds: 50), (_) => _tick());
    _tick();
  }

  void cancelTimer() => _timer?.cancel();
  void pause() => unawaited(_player?.pause());

  Future<void> release() async {
    final old = _player;
    _player = null;
    final previous = track;
    track = null;
    _timeline = null;
    await old?.dispose();
    if (previous?.source == Source.youtube) {
      await discard(File(previous!.path!));
    }
  }
}

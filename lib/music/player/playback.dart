import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../lights/lights.dart';
import '../library/music_library.dart';
import '../library/track.dart';
import '../sync/microphone.dart';
import '../sync/reaction.dart';
import '../sync/rhythm.dart';
import 'track_audio.dart';

class Playback extends ChangeNotifier {
  Playback(this.library, this.lights, this.defaults) : colors = defaults {
    _lifecycle = AppLifecycleListener(onPause: pause);
  }

  final MusicLibrary library;
  final Lights lights;
  final MusicColors defaults;
  final mic = Microphone();
  final pulse = ValueNotifier(Pulse.quiet);
  late final AppLifecycleListener _lifecycle;
  MusicColors colors;
  late final audio = TrackAudio(
    library,
    onStopped: _stopped,
    onError: _failed,
    onPulse: _emit,
  );

  Track? get track => audio.track;
  String? group;
  String? error;
  bool playing = false;
  bool busy = false;
  bool _disposed = false;
  int _ticket = 0;

  bool get isMic => track?.source == Source.mic;
  bool get canSkip => group == null && library.queue(track).length > 1;

  void _update() {
    if (!_disposed) notifyListeners();
  }

  Future<void> load(
    Track next, {
    String? groupId,
    bool hasPalette = false,
  }) async {
    if (busy) throw StateError('Unavailable');
    if (track == next && groupId == group) return;
    busy = true;
    pause();
    try {
      await audio.load(
        next,
        disposed: () => _disposed,
        onLoaded: (initialPulse) {
          group = groupId;
          colors = group == null ? defaults : defaults.forGroup(hasPalette);
          pulse.value = initialPulse;
          error = null;
        },
      );
    } finally {
      busy = false;
      _update();
    }
  }

  void _stopped({required bool completed}) {
    if (!playing) return;
    if (!completed || !canSkip || library.queue(track).last == track) {
      return pause();
    }
    unawaited(skip(1));
  }

  void _failed() {
    if (_disposed) return;
    error = isMic
        ? 'Microphone interrupted. Try again.'
        : 'Could not play this track. Try again.';
    pause();
  }

  Future<void> skip(int direction) async {
    if (busy || !canSkip) return;
    final queue = library.queue(track);
    final index = (queue.indexOf(track!) + direction) % queue.length;
    final resume = playing;
    final expected = _ticket + 1;
    try {
      await load(queue[index]);
      if (resume && expected == _ticket) await start();
    } catch (_) {
      error = 'Could not open ${queue[index].title}. Try again.';
      _update();
    }
  }

  Future<void> seek(Duration value) =>
      busy ? Future.value() : audio.seek(value);

  void _emit(Pulse value) {
    if (_disposed) return;
    pulse.value = value;
    if (!playing) return;
    if (!lights.ownsSync(this) ||
        (group != null && lights.activeGroupId != group)) {
      pause();
      return;
    }
    colors.send(lights, this, value);
  }

  Future<void> start() async {
    if (_disposed || busy || playing) return;
    if (track == null || colors.needsColors) return;
    if (group != null && lights.activeGroupId != group) {
      error = 'Activate this group again to continue.';
      _update();
      return;
    }
    final ticket = ++_ticket;
    busy = true;
    error = null;
    _update();
    try {
      if (isMic) {
        if (!await mic.allowed() || ticket != _ticket) return;
        await mic.start(_emit, _failed);
      } else if (audio.completed) {
        await audio.rewind();
      }
      if (ticket != _ticket) return;
      playing = true;
      lights.beginSync(this);
      audio.play(current: () => ticket == _ticket);
    } catch (_) {
      _failed();
    } finally {
      busy = false;
      _update();
    }
  }

  void pause() {
    _ticket++;
    audio.cancelTimer();
    lights.endSync(this);
    if (isMic && (playing || busy)) unawaited(mic.stop());
    playing = false;
    audio.pause();
    _update();
  }

  Future<void> close() async {
    if (busy) return;
    pause();
    busy = true;
    group = null;
    colors = defaults;
    await audio.release();
    busy = false;
    _update();
  }

  @override
  void dispose() {
    _disposed = true;
    _lifecycle.dispose();
    pause();
    mic.dispose();
    pulse.dispose();
    unawaited(audio.release());
    super.dispose();
  }
}

import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:video_player/video_player.dart';

import '../../lights/lights.dart';
import '../library/video.dart';
import '../library/video_library.dart';
import '../sync/frame_region.dart';
import '../sync/image_sync.dart';

class Playback extends ChangeNotifier {
  Playback(this.library, this.video, Lights lights, this._current)
    : sync = ImageSync(lights);
  final VideoLibrary library;
  final bool Function() _current;
  final ImageSync sync;
  AuraVideo video;
  VideoPlayerController? _controller;
  VideoPlayerController? get player => _ready ? _controller : null;
  Rect area = initialFrame;
  String? error;
  int _requested = -1;
  int _generation = 0;
  bool _closed = false;
  bool _loading = false;
  bool _ready = false;

  bool get canSkip => !video.temporary && library.videos.length > 1;
  bool get loading => _loading;
  bool get finished {
    final state = player?.value;
    return state != null &&
        (state.isCompleted || state.position >= state.duration);
  }

  Future<void> load([int delta = 0]) async {
    if (_closed || _loading) return;
    _loading = true;
    try {
      _ready = false;
      final old = _controller;
      old?.removeListener(_tick);
      _controller = null;
      sync.setPlaying(false);
      _requested = -1;
      _generation++;
      error = null;
      if (delta != 0 && canSkip) {
        final list = library.videos;
        video = list[(list.indexOf(video) + delta) % list.length];
      }
      notifyListeners();
      await old?.dispose();
      if (_closed || !_current()) return;
      await library.prepare(video);
      if (_closed || !_current()) return;
      if (!video.ready) {
        _fail(video.error ?? 'Video unavailable.');
        return;
      }
      final next = VideoPlayerController.file(video.source);
      _controller = next;
      await next.initialize();
      if (_closed || !_current()) return;
      await next.play();
      if (_closed || !_current()) return;
      final state = next.value;
      if (state.hasError || !state.isInitialized || !state.isPlaying) {
        _fail('Unable to play this video.');
        return;
      }
      _ready = true;
      next.addListener(_tick);
      _tick();
    } catch (_) {
      _fail('Unable to play this video.');
    } finally {
      _loading = false;
      if (!_closed) notifyListeners();
    }
  }

  Future<void> toggle() async {
    // Only an explicit Replay can start again from the end. Seeking back
    // instead keeps the current session, including while paused.
    if (finished) return;
    await _control((p) => p.value.isPlaying ? p.pause() : p.play());
  }

  Future<void> seek(double ms) =>
      _control((p) => p.seekTo(Duration(milliseconds: ms.round())));

  Future<void> _control(
    Future<void> Function(VideoPlayerController) command,
  ) async {
    final current = player;
    if (_closed ||
        _loading ||
        error != null ||
        current == null ||
        !current.value.isInitialized) {
      return;
    }
    try {
      await command(current);
    } catch (_) {
      if (current == player) _fail('Playback interrupted.');
    }
  }

  void _fail(String message) {
    if (_closed || error != null) return;
    error = message;
    sync.setPlaying(false);
    _ready = false;
    final current = _controller;
    current?.removeListener(_tick);
    if (current != null && current.value.isPlaying) {
      unawaited(current.pause().catchError((Object _) {}));
    }
    notifyListeners();
  }

  void select(Rect rect) {
    area = rect;
    _requested = -1;
    _tick();
  }

  void start() {
    final current = player;
    if (current == null) return;
    sync.start(playing: !finished && current.value.isPlaying);
    _requested = -1;
    _tick();
  }

  void _tick() {
    final state = player?.value;
    if (state == null || _closed) return;
    if (state.hasError) {
      _fail('Playback interrupted.');
      return;
    }
    sync.setPlaying(state.isPlaying && !finished);
    if (sync.sending) {
      final end = video.duration!.inMilliseconds - 1;
      final index =
          state.position.inMilliseconds.clamp(0, end) ~/ FrameCache.interval;
      if (index != _requested) {
        _requested = index;
        unawaited(_frame(index, ++_generation));
      }
    } else {
      _requested = -1;
    }
    notifyListeners();
  }

  Future<void> _frame(int index, int generation) async {
    try {
      final data = await video.cache.read(index);
      if (!_closed && generation == _generation) {
        sync.send(FrameCache.color(data, area));
      }
    } catch (_) {
      if (_closed || generation != _generation) return;
      video.duration = null;
      _fail('Frame data unavailable. Retry to process the video again.');
    }
  }

  Future<void> _release() async {
    try {
      await _controller?.dispose();
    } finally {
      if (video.temporary) await library.remove(video);
    }
  }

  @override
  void dispose() {
    _closed = true;
    _controller?.removeListener(_tick);
    sync.dispose();
    unawaited(_release());
    super.dispose();
  }
}

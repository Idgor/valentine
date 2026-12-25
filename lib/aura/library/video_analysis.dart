import 'dart:async';

import 'package:flutter/services.dart';

import 'video.dart';

class VideoAnalysis {
  VideoAnalysis(this._refresh) {
    _channel.setMethodCallHandler(_message);
  }

  static const _channel = MethodChannel('led_controller/video_analysis');
  static const limit = 5;
  final VoidCallback _refresh;
  final _jobs = <AuraVideo, Future<void>>{};
  bool get full => _jobs.length >= limit;
  bool _closed = false;

  Future<void> _message(MethodCall call) async {
    if (_closed || call.method != 'progress') return;
    final args = call.arguments as Map;
    for (final item in _jobs.keys) {
      if (item.id == args['id'] && !item.deleting) {
        item.progress = (args['percent'] as int) / 100;
        _refresh();
        break;
      }
    }
  }

  Future<void> prepare(AuraVideo video) {
    if (_closed || video.deleting || video.ready) {
      return Future.value();
    }
    if (video.busy) return _jobs[video]!;
    if (full) {
      video.error = 'Five videos in progress. Retry later.';
      _refresh();
      return Future.value();
    }
    video.error = null;
    video.progress = 0;
    final task = _run(video);
    _jobs[video] = task;
    _refresh();
    return task;
  }

  Future<void> _run(AuraVideo video) async {
    try {
      await _channel.invokeMethod<void>('prepare', {
        'id': video.id,
        'source': video.source.path,
        'folder': video.folder.path,
      });
      if (video.deleting) return;
      await video.inspect();
      if (!video.ready) throw const FormatException('Incomplete frames');
    } catch (_) {
      video.error = 'Unable to process video. Check storage and retry.';
    } finally {
      _jobs.remove(video);
      video.progress = null;
      _refresh();
    }
  }

  Future<void> cancel(AuraVideo video) async {
    try {
      await _channel.invokeMethod<void>('cancel', {'id': video.id});
    } on PlatformException {
      // Wait for the worker before touching its output files.
    }
    await _jobs[video];
  }

  void dispose() {
    _closed = true;
    _channel.setMethodCallHandler(null);
    for (final video in _jobs.keys) {
      unawaited(cancel(video));
    }
  }
}

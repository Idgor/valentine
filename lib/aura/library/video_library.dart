import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../core/storage.dart';
import 'video.dart';
import 'video_analysis.dart';
import 'video_store.dart';

class VideoLibrary extends ChangeNotifier {
  VideoLibrary(Storage storage) : _store = VideoStore(storage) {
    _analysis = VideoAnalysis(_refresh);
    restore();
  }

  static const limit = VideoAnalysis.limit;
  final VideoStore _store;
  late final VideoAnalysis _analysis;
  final videos = <AuraVideo>[];
  bool get full => _analysis.full;
  bool loading = true;
  String? error;
  bool _closed = false;

  void _refresh() {
    if (!_closed) notifyListeners();
  }

  Future<void> restore() async {
    loading = true;
    error = null;
    _refresh();
    try {
      final found = await _store.restore();
      videos
        ..clear()
        ..addAll(found..sort((a, b) => b.id.compareTo(a.id)));
    } on IOException {
      error = 'Could not load your videos.';
    } finally {
      loading = false;
      _refresh();
    }
  }

  Future<AuraVideo?> import(File picked, String name) async {
    if (full || _closed) return null;
    final video = await _store.import(picked, name);
    videos.insert(0, video);
    _refresh();
    return video;
  }

  Future<AuraVideo> youtube(File file, String title) async {
    if (_closed) throw StateError('Aura unavailable');
    final folder = await file.parent.createTemp('aura-');
    return AuraVideo(folder, file, title, temporary: true);
  }

  Future<void> prepare(AuraVideo video) => _analysis.prepare(video);

  Future<bool> remove(AuraVideo video) async {
    if (video.deleting) return false;
    video.deleting = true;
    _refresh();
    if (video.busy) await _analysis.cancel(video);
    final removed = await _store.remove(video);
    if (removed) videos.remove(video);
    video.deleting = false;
    _refresh();
    return removed;
  }

  @override
  void dispose() {
    _closed = true;
    _analysis.dispose();
    super.dispose();
  }
}

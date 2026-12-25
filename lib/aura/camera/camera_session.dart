import 'dart:async';
import 'dart:ui';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';

import '../../lights/lights.dart';
import '../sync/frame_region.dart';
import '../sync/image_sync.dart';

class CameraSession extends ChangeNotifier {
  CameraSession(Lights lights, this._current) : sync = ImageSync(lights) {
    sync.addListener(_updateStream);
  }
  final ImageSync sync;
  final bool Function() _current;
  CameraController? camera;
  Rect area = initialFrame;
  bool denied = false;
  String? error;
  Timer? _watchdog;
  final _clock = Stopwatch()..start();
  int _last = -200;
  bool _visible = false;
  bool _closed = false;
  Future<void> _pending = Future.value();

  void _schedule(Future<void> Function() action) {
    _pending = _pending.then((_) => action()).catchError((
      Object failure,
    ) async {
      if (_closed) return;
      denied =
          failure is CameraException && failure.code.startsWith('CameraAccess');
      error = denied
          ? 'Allow camera access in Settings to see a live preview.'
          : 'The camera is unavailable or was interrupted.';
      if (sync.enabled) sync.stop(interruption: true);
      await _release();
      if (!_closed) notifyListeners();
    });
  }

  void resume() {
    _visible = true;
    _schedule(() async {
      if (_closed || !_visible || camera != null) return;
      error = null;
      denied = false;
      notifyListeners();
      final devices = await availableCameras();
      if (_closed || !_visible || !_current()) return;
      final back = devices.firstWhere(
        (d) => d.lensDirection == CameraLensDirection.back,
        orElse: () => devices.first,
      );
      final controller = CameraController(
        back,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.bgra8888,
      );
      camera = controller;
      await controller.initialize();
      if (_closed || !_visible || !_current()) return;
      if (!controller.value.isInitialized || controller.value.hasError) {
        throw StateError('Camera initialization failed');
      }
      controller.addListener(_onCamera);
      notifyListeners();
    });
  }

  void _onCamera() {
    if (_closed || !_visible) return;
    if (camera!.value.hasError) {
      _interrupted();
    } else {
      notifyListeners();
    }
  }

  void _interrupted() {
    error = 'The camera was interrupted.';
    suspend();
    notifyListeners();
  }

  Future<void> suspend() {
    _visible = false;
    _watchdog?.cancel();
    if (sync.enabled) sync.stop(interruption: true);
    _schedule(_release);
    return _pending;
  }

  Future<void> _release() async {
    final controller = camera;
    camera = null;
    if (controller == null) return;
    controller.removeListener(_onCamera);
    if (!_closed) notifyListeners();
    try {
      if (controller.value.isStreamingImages) {
        await controller.stopImageStream();
      }
    } finally {
      await controller.dispose();
    }
  }

  void _updateStream() {
    _watchdog?.cancel();
    _schedule(() async {
      final controller = camera;
      if (_closed || controller == null || !controller.value.isInitialized) {
        return;
      }
      if (_visible && sync.sending) {
        if (!controller.value.isStreamingImages) {
          await controller.startImageStream(_sample);
        }
        if (!_closed && sync.sending && _visible) _arm();
      } else if (controller.value.isStreamingImages) {
        await controller.stopImageStream();
      }
    });
  }

  void _arm() {
    _watchdog?.cancel();
    _watchdog = Timer(const Duration(seconds: 4), _interrupted);
  }

  void _sample(CameraImage frame) {
    final now = _clock.elapsedMilliseconds;
    if (_closed || !_visible || !sync.sending || now - _last < 160) return;
    _last = now;
    if (frame.format.group != ImageFormatGroup.bgra8888 ||
        frame.planes.isEmpty) {
      _interrupted();
      return;
    }
    // On iOS the preview texture and image stream share the oriented buffer.
    final plane = frame.planes.first;
    if (plane.bytes.length < frame.height * plane.bytesPerRow) return;
    _arm();
    sync.send(
      sampleRegion(
        plane.bytes,
        frame.width,
        frame.height,
        plane.bytesPerRow,
        area,
      ),
    );
  }

  @override
  void dispose() {
    _closed = true;
    _watchdog?.cancel();
    sync.dispose();
    _schedule(_release);
    super.dispose();
  }
}

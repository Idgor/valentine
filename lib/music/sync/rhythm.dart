import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/services.dart';

class Pulse {
  final double strength;
  final int beat;
  final int tick;
  const Pulse(this.strength, this.beat, this.tick);
  static const quiet = Pulse(0, 0, 0);
}

/// One 50 ms window at a time for both live and decoded audio. A rising edge
/// must stand out from the local envelope, not just be loud in absolute terms.
class BeatDetector {
  double _mean = 0;
  double _last = 0;
  double _peak = .01;
  double _flash = 0;
  int _tick = 0;
  int _beat = 0;
  int _lastOnset = -4;

  Pulse add(double rms) {
    _peak = max(rms, max(.006, _peak * .985));
    if (_tick - _lastOnset >= 4 &&
        rms > .002 &&
        rms > _mean * 1.13 &&
        rms > _last * 1.08) {
      _beat++;
      _lastOnset = _tick;
      _flash = 1;
    }
    _mean += (rms - _mean) * .14;
    _last = rms;
    final intensity = .62 * rms / _peak + .38 * _flash;
    _flash *= .68;
    return Pulse(intensity, _beat, _tick++);
  }
}

class Timeline {
  final List<Pulse> _pulses;
  Timeline._(this._pulses);
  Pulse at(Duration position) =>
      _pulses[(position.inMilliseconds ~/ 50).clamp(0, _pulses.length - 1)];

  static const _channel = MethodChannel('led_controller/rhythm');

  static Future<Timeline> load(Map<String, String> input, {File? cache}) async {
    Float32List? data;
    if (cache != null && await cache.exists()) {
      final bytes = await cache.readAsBytes();
      if (bytes.isNotEmpty && bytes.length % 4 == 0) {
        final view = Float32List.sublistView(bytes);
        if (view.every((v) => v.isFinite && v >= 0)) data = view;
      }
    }
    if (data == null) {
      data = await _channel.invokeMethod<Float32List>('levels', input);
      if (data == null || data.isEmpty) throw StateError('No audio');
      if (cache != null) {
        await cache.parent.create(recursive: true);
        final pending = File('${cache.path}.part');
        await pending.writeAsBytes(Uint8List.sublistView(data));
        await pending.rename(cache.path);
      }
    }
    final detector = BeatDetector();
    return Timeline._(data.map(detector.add).toList(growable: false));
  }
}

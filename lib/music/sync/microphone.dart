import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:record/record.dart';

import 'rhythm.dart';

/// No microphone data is written to disk.
class Microphone {
  AudioRecorder? _recorder;
  StreamSubscription<Uint8List>? _input;
  StreamSubscription<RecordState>? _state;
  int _generation = 0;

  Future<bool> allowed() => (_recorder ??= AudioRecorder()).hasPermission();

  Future<void> start(
    void Function(Pulse) emit,
    void Function() interrupted,
  ) async {
    final recorder = _recorder!;
    final current = ++_generation;
    final stream = await recorder.startStream(
      const RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: 16000,
        numChannels: 1,
      ),
    );
    if (current != _generation) return;
    var count = 0;
    var power = 0.0;
    final detector = BeatDetector();
    void failed([Object? error]) {
      if (current == _generation) interrupted();
    }

    _state = recorder.onStateChanged().listen((state) {
      if (state != RecordState.record) failed();
    }, onError: failed);
    _input = stream.listen(
      (bytes) {
        if (current != _generation) return;
        final samples = ByteData.sublistView(bytes);
        for (int i = 0; i + 1 < bytes.length; i += 2) {
          final value = samples.getInt16(i, Endian.little) / 32768;
          power += value * value;
          if (++count == 800) {
            emit(detector.add(sqrt(power / count)));
            count = 0;
            power = 0;
          }
        }
      },
      onDone: failed,
      onError: failed,
    );
  }

  Future<void> stop() async {
    _generation++;
    unawaited(_input?.cancel());
    unawaited(_state?.cancel());
    _input = null;
    _state = null;
    await _recorder?.stop();
  }

  void dispose() {
    unawaited(_recorder?.dispose());
  }
}

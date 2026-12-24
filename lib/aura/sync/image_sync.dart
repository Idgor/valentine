import 'package:flutter/material.dart';

import '../../lights/lights.dart';

/// The switch survives pause/seek. Ownership of the light does not.
class ImageSync extends ChangeNotifier {
  ImageSync(this.lights) {
    lights.addListener(_check);
  }
  final Lights lights;
  bool enabled = false;
  bool _active = false;
  bool interrupted = false;
  bool get sending =>
      enabled && _active && lights.hasSingle && lights.ownsSync(this);

  void _check() {
    if (enabled && (!lights.hasSingle || (_active && !lights.ownsSync(this)))) {
      stop(interruption: true);
    }
  }

  void start({bool playing = true}) {
    if (!lights.hasSingle) return;
    enabled = true;
    interrupted = false;
    setPlaying(playing);
    notifyListeners();
  }

  void setPlaying(bool value) {
    if (!enabled || value == _active) return;
    _active = value;
    if (value) {
      lights.beginSync(this);
    } else {
      lights.endSync(this);
    }
  }

  void send(Color color) {
    if (!sending) return;
    final hsv = HSVColor.fromColor(color);
    lights.sync(this, color: hsv.withValue(1).toColor(), brightness: hsv.value);
  }

  void stop({bool interruption = false}) {
    enabled = false;
    interrupted = interruption;
    _active = false;
    if (lights.ownsSync(this)) lights.endSync(this);
    notifyListeners();
  }

  @override
  void dispose() {
    lights.removeListener(_check);
    if (lights.ownsSync(this)) lights.endSync(this);
    super.dispose();
  }
}

import 'dart:async';
import 'package:flutter/foundation.dart';
import '../modes/modes.dart';
import 'lights.dart';

class Effects extends ChangeNotifier {
  Effects(this.lights, this.modes) {
    lights.addListener(_observe);
    modes.addListener(_validate);
  }
  final Lights lights;
  final Modes modes;
  Timer? _timer;
  ModeSpeed speed = ModeSpeed.slowly;
  bool get playing => _timer != null;
  LightMode? get selected => modes.byId(lights.selectedEffect);

  void _validate() {
    if (selected == null && lights.selectedEffect != null) {
      stop();
      lights.effect(null);
    }
    notifyListeners();
  }

  void _observe() {
    if (playing && !lights.ownsSync(this)) stop();
  }

  void select(LightMode mode, {bool toggle = true}) {
    if (!lights.hasTarget) return;
    stop();
    if (toggle && mode.id == selected?.id) {
      lights.effect(null);
      return;
    }
    lights.effect(mode.id);
    speed = ModeSpeed.slowly;
    play();
  }

  void setSpeed(ModeSpeed value) {
    speed = value;
    notifyListeners();
  }

  void play() {
    final mode = selected;
    if (mode == null || playing) return;
    if (!lights.power) lights.toggle();
    lights.beginSync(this);
    final clock = Stopwatch()..start();
    void render() {
      final frame = (selected ?? mode).frame(clock.elapsed, speed);
      lights.sync(this, color: frame.color, brightness: frame.brightness);
    }

    _timer = Timer.periodic(const Duration(milliseconds: 50), (_) => render());
    render();
    notifyListeners();
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    lights.endSync(this);
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    lights.removeListener(_observe);
    modes.removeListener(_validate);
    super.dispose();
  }
}

import 'dart:ui';

enum ModeSpeed { slowly, normal, fast }

enum ModeEffect {
  throbbing('Throbbing', 1000, 500, 333),
  fade('Fade', 3000, 2000, 1000),
  strobe('Flash', 1000, 500, 250),
  smooth('Smooth', 10000, 6000, 3000),
  wave('Wave', 6000, 3000, 2000),
  ripple('Ripple', 3000, 2000, 500),
  throbbingVelvet('Velvet', 1000, 500, 333);

  const ModeEffect(this.label, this._slow, this._normal, this._fast);

  final String label;
  final int _slow;
  final int _normal;
  final int _fast;

  static const editable = [throbbing, fade, strobe, smooth];

  Duration duration(ModeSpeed speed) => Duration(
    milliseconds: switch (speed) {
      ModeSpeed.slowly => _slow,
      ModeSpeed.normal => _normal,
      ModeSpeed.fast => _fast,
    },
  );
}

/// Pure elapsed-time sampling: a late tick does not shift the next pulse.
class LightMode {
  LightMode({
    required this.id,
    required this.name,
    required this.effect,
    required List<Color> colors,
    this.startDark = false,
    this.asset,
    this.cover,
  }) : colors = List.unmodifiable(colors) {
    if (colors.isEmpty) throw ArgumentError('Missing mode colors');
  }

  final String id;
  final String name;
  final ModeEffect effect;
  final List<Color> colors;
  final bool startDark;
  final String? asset;
  final String? cover;
  bool get custom => asset == null;

  Duration duration(ModeSpeed speed) => effect.duration(speed);

  ({Color color, double brightness}) frame(Duration elapsed, ModeSpeed speed) {
    final ms = elapsed.isNegative ? 0 : elapsed.inMilliseconds;
    final period = duration(speed).inMilliseconds;
    final phase = ms % period;
    var index = ms ~/ period;
    final double brightness;
    switch (effect) {
      case ModeEffect.strobe:
        brightness = phase < 100 ? 1 : 0;
      case ModeEffect.throbbingVelvet:
        brightness = 1;
      case ModeEffect.throbbing:
        final third = period ~/ 3;
        brightness = phase >= third && phase < 2 * third ? 0 : 1;
      case ModeEffect.ripple:
        // Hold the peak and the trough for 200 ms each.
        final half = period ~/ 2;
        final leg = half + 200;
        final progress = (ms % leg).clamp(0, half) / half;
        brightness = (ms ~/ leg).isEven ? progress : 1 - progress;
        index = 0;
      case ModeEffect.fade:
      case ModeEffect.wave:
      case ModeEffect.smooth:
        // The palette advances only at a trough, even for a bright start.
        final t = ms + (startDark ? 0 : period ~/ 2);
        index = t ~/ period;
        brightness = 1 - (2 * (t % period) / period - 1).abs();
    }
    return (color: colors[index % colors.length], brightness: brightness);
  }
}

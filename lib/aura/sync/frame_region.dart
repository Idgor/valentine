import 'dart:typed_data';
import 'dart:ui';

const fullFrame = Rect.fromLTWH(0, 0, 1, 1);
const initialFrame = Rect.fromLTWH(.12, .18, .76, .64);

/// Rect coordinates and row order are those of the displayed upright image.
Color sampleRegion(
  Uint8List bgra,
  int width,
  int height,
  int stride,
  Rect area,
) {
  final x0 = (area.left * width).floor().clamp(0, width - 1);
  final y0 = (area.top * height).floor().clamp(0, height - 1);
  final x1 = (area.right * width).ceil().clamp(x0 + 1, width);
  final y1 = (area.bottom * height).ceil().clamp(y0 + 1, height);
  final dx = ((x1 - x0) ~/ 48).clamp(1, width);
  final dy = ((y1 - y0) ~/ 48).clamp(1, height);
  var red = 0;
  var green = 0;
  var blue = 0;
  var count = 0;
  for (var y = y0; y < y1; y += dy) {
    for (var x = x0; x < x1; x += dx) {
      final pixel = stride * y + x * 4;
      blue += bgra[pixel];
      green += bgra[pixel + 1];
      red += bgra[pixel + 2];
      count++;
    }
  }
  return Color.fromARGB(255, red ~/ count, green ~/ count, blue ~/ count);
}

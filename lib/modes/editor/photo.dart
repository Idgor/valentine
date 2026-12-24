import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart'
    show openAppSettings;

import '../../core/ui.dart';

Future<File?> choosePhoto(BuildContext context) async {
  try {
    final selected = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1440,
      maxHeight: 1440,
      imageQuality: 90,
      requestFullMetadata: false,
    );
    return selected == null ? null : File(selected.path);
  } on PlatformException catch (error) {
    if (!context.mounted) return null;
    if (error.code.contains('denied') || error.code.contains('restricted')) {
      if (await confirm(
        context,
        'Photo access needed',
        'Allow access to your photos in Settings.',
        action: 'Settings',
      )) {
        await openAppSettings();
      }
      return null;
    }
  } catch (_) {
    // Other picker errors can be retried with a different asset.
  }
  if (context.mounted) {
    notice(context, 'Could not open this image. Try another photo.');
  }
  return null;
}

Future<List<Color>> photoColors(File photo) async {
  final codec = await ui.instantiateImageCodec(
    await photo.readAsBytes(),
    targetWidth: 96,
    targetHeight: 96,
  );
  try {
    final image = (await codec.getNextFrame()).image;
    try {
      final data = await image.toByteData(
        format: ui.ImageByteFormat.rawStraightRgba,
      );
      if (data == null) throw const FormatException('Missing pixels');
      return _palette(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
    } finally {
      image.dispose();
    }
  } finally {
    codec.dispose();
  }
}

class _Cluster {
  int count = 0;
  int r = 0;
  int g = 0;
  int b = 0;

  Color get color => Color.fromARGB(255, r ~/ count, g ~/ count, b ~/ count);

  bool near(_Cluster other) {
    final dr = r / count - other.r / other.count;
    final dg = g / count - other.g / other.count;
    final db = b / count - other.b / other.count;
    return dr * dr + dg * dg + db * db < 45 * 45;
  }
}

// Merge nearby samples before ranking by area, then reject similar shades.
List<Color> _palette(Uint8List rgba) {
  final bins = <int, _Cluster>{};
  for (var i = 0; i < rgba.length; i += 4) {
    if (rgba[i + 3] < 128) continue;
    final r = rgba[i];
    final g = rgba[i + 1];
    final b = rgba[i + 2];
    final key = ((r >> 4) << 8) | ((g >> 4) << 4) | (b >> 4);
    final bin = bins.putIfAbsent(key, _Cluster.new);
    bin.count++;
    bin.r += r;
    bin.g += g;
    bin.b += b;
  }
  final ranked = bins.values.toList()
    ..sort((a, b) => b.count.compareTo(a.count));
  final picked = <_Cluster>[];
  for (final bin in ranked) {
    if (!picked.any(bin.near)) picked.add(bin);
    if (picked.length == 5) break;
  }
  if (picked.length < 2) {
    throw const FormatException('Not enough distinct shades');
  }
  return picked.map((bin) => bin.color).toList();
}

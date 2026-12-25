import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:path/path.dart' as p;

import '../sync/frame_region.dart';

class AuraVideo {
  AuraVideo(this.folder, this.source, this.title, {this.temporary = false});
  final Directory folder;
  final File source;
  final String title;
  final bool temporary;
  String get id => p.basename(folder.path);
  File get cover => File(p.join(folder.path, 'cover.jpg'));
  late final cache = FrameCache(File(p.join(folder.path, 'frames')));
  Duration? duration;
  String? error;
  double? progress;
  bool deleting = false;
  bool get ready => duration != null;
  bool get busy => progress != null;

  Future<void> inspect() async {
    if (await cover.exists() && await cover.length() > 0) {
      duration = await cache.inspect();
    }
  }
}

/// Versioned binary format from VideoAnalysis.swift. Keep only one small grid
/// in memory, even for long movies. Seeking is O(1) in either direction.
class FrameCache {
  FrameCache(this.file);
  final File file;
  static const _header = 12;
  static const _stride = 24 * 4;
  static const _bytes = _stride * 16;
  static const interval = 200;

  Future<Duration?> inspect() async {
    if (!await file.exists()) return null;
    final stream = await file.open();
    try {
      final header = await stream.read(_header);
      if (header.length != _header ||
          String.fromCharCodes(header, 0, 4) != 'AUR1') {
        return null;
      }
      final ms = ByteData.sublistView(header).getInt64(4, Endian.little);
      if (ms <= 0 || ms > 0x7fffffffffffffff ~/ 1000) return null;
      final expected = _header + ((ms + interval - 1) ~/ interval) * _bytes;
      if (await stream.length() != expected) return null;
      return Duration(milliseconds: ms);
    } finally {
      await stream.close();
    }
  }

  Future<Uint8List> read(int index) async {
    final start = _header + index * _bytes;
    final data = BytesBuilder(copy: false);
    await for (final chunk in file.openRead(start, start + _bytes)) {
      data.add(chunk);
    }
    if (data.length != _bytes) throw const FormatException('Missing frame');
    return data.takeBytes();
  }

  static Color color(Uint8List grid, Rect area) =>
      sampleRegion(grid, 24, 16, _stride, area);
}

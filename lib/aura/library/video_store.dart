import 'dart:io';

import 'package:path/path.dart' as p;

import '../../core/storage.dart';
import 'video.dart';

/// Each imported movie is its own directory. A rename commits the source
/// before analysis starts, so interrupted jobs can be retried on next launch.
class VideoStore {
  VideoStore(Storage storage)
    : _folder = Directory(p.join(storage.root.path, 'aura'));
  final Directory _folder;

  Future<List<AuraVideo>> restore() async {
    await _folder.create(recursive: true);
    final found = <AuraVideo>[];
    await for (final dir in _folder.list(followLinks: false)) {
      if (dir is! Directory) continue;
      final source =
          (await dir
                  .list(followLinks: false)
                  .where(
                    (entry) =>
                        entry is File &&
                        p.basenameWithoutExtension(entry.path) == 'source',
                  )
                  .toList())
              .firstOrNull;
      if (source is! File) continue;
      final title = File(p.join(dir.path, 'title'));
      final video = AuraVideo(
        dir,
        source,
        await title.exists() ? await title.readAsString() : 'My video',
      );
      try {
        await video.inspect();
      } on FileSystemException {
        video.error = 'Could not read frames. Tap to retry.';
      }
      found.add(video);
    }
    return found;
  }

  Future<AuraVideo> import(File picked, String name) async {
    final folder = await _folder.createTemp(
      '${DateTime.now().microsecondsSinceEpoch}-',
    );
    final dest = File(p.join(folder.path, 'source${p.extension(picked.path)}'));
    final title = p.basenameWithoutExtension(name);
    try {
      final copy = await picked.copy(p.join(folder.path, 'importing'));
      await File(p.join(folder.path, 'title')).writeAsString(title);
      await copy.rename(dest.path);
    } catch (_) {
      await _cleanup(folder);
      rethrow;
    }
    return AuraVideo(folder, dest, title);
  }

  Future<bool> remove(AuraVideo video) async {
    if (video.temporary) await _cleanup(video.source);
    return _cleanup(video.folder);
  }

  Future<bool> _cleanup(FileSystemEntity entity) async {
    try {
      if (await entity.exists()) await entity.delete(recursive: true);
      return true;
    } on FileSystemException {
      return false;
    }
  }
}

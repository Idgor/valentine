import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/storage.dart';
import 'light_mode.dart';
import 'presets.dart';

const _key = 'custom_modes';

class Modes extends ChangeNotifier {
  Modes(this._storage) {
    final ids = <String>{};
    _all = List.unmodifiable([
      ...presets,
      ..._storage.readList(_key, _decode).where((item) => ids.add(item.id)),
    ]);
  }

  final Storage _storage;
  late List<LightMode> _all;
  List<LightMode> get all => _all;
  bool _writing = false;

  LightMode? byId(String? id) => all.where((item) => item.id == id).firstOrNull;

  Future<void> save({
    required LightMode? original,
    required String name,
    required ModeEffect effect,
    required List<Color> colors,
    required File? photo,
    required bool keepCover,
  }) async {
    final title = name.trim();
    if (title.isEmpty ||
        title.characters.length > 15 ||
        colors.isEmpty ||
        !ModeEffect.editable.contains(effect)) {
      throw ArgumentError('Invalid custom mode');
    }
    _begin(original);
    String? newFile;
    try {
      if (photo != null) {
        newFile = 'modes/${_storage.newId()}.jpg';
        final file = _storage.file(newFile);
        await file.parent.create(recursive: true);
        await photo.copy(file.path);
      }
      final item = LightMode(
        id: original?.id ?? 'custom-${_storage.newId()}',
        name: title,
        effect: effect,
        colors: colors,
        cover: newFile ?? (keepCover ? original?.cover : null),
      );
      final next = [...all];
      if (original == null) {
        next.add(item);
      } else {
        next[next.indexOf(original)] = item;
      }
      await _commit(next);
      if (original?.cover != item.cover) await _clean(original?.cover);
    } catch (_) {
      await _clean(newFile);
      rethrow;
    } finally {
      _writing = false;
    }
  }

  Future<void> delete(LightMode item) async {
    _begin(item);
    try {
      await _commit([...all]..remove(item));
      await _clean(item.cover);
    } finally {
      _writing = false;
    }
  }

  void _begin(LightMode? item) {
    if (_writing || (item != null && (!item.custom || !all.contains(item)))) {
      throw StateError('Mode is being changed');
    }
    _writing = true;
  }

  Future<void> _commit(List<LightMode> next) async {
    await _storage.writeList(_key, [
      for (final m in next.where((m) => m.custom))
        {
          'id': m.id,
          'name': m.name,
          'effect': m.effect.name,
          'colors': m.colors.map((c) => c.toARGB32()).toList(),
          'cover': m.cover,
        },
    ]);
    _all = List.unmodifiable(next);
    notifyListeners();
  }

  Future<void> _clean(String? path) async {
    if (path == null || all.any((m) => m.cover == path)) return;
    try {
      await _storage.file(path).delete();
    } on FileSystemException {
      // The library is already committed. A missing cover is harmless.
    }
  }
}

LightMode _decode(Map<String, dynamic> json) {
  final id = json['id'] as String;
  final name = json['name'] as String;
  final effect = ModeEffect.values.byName(json['effect'] as String);
  final cover = json['cover'] as String?;
  if (!id.startsWith('custom-') ||
      name.trim().isEmpty ||
      !ModeEffect.editable.contains(effect) ||
      (cover != null && !RegExp(r'^modes/[a-z0-9]+\.jpg$').hasMatch(cover))) {
    throw const FormatException('Invalid mode');
  }
  return LightMode(
    id: id,
    name: name,
    effect: effect,
    cover: cover,
    colors: (json['colors'] as List).cast<int>().map(Color.new).toList(),
  );
}

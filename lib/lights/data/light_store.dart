import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../core/storage.dart';
import '../models.dart';

class LightStore {
  LightStore(this._storage, this._onError) {
    for (final light in _storage.readList('lights', Lamp.fromMap)) {
      devices[light.id] = light;
    }
    for (final group in _storage.readList('groups', LightGroup.fromMap)) {
      group.members.removeWhere((id) => !devices.containsKey(id));
      if (group.members.isNotEmpty) groups[group.id] = group;
    }
    final savedId = _storage.prefs.getString('active');
    single = devices[savedId];
    group = groups[savedId];
  }

  final Storage _storage;
  final VoidCallback _onError;
  final devices = <String, Lamp>{};
  final groups = <String, LightGroup>{};
  Lamp? single;
  LightGroup? group;
  String? storageError;
  Timer? _saveTimer;
  bool _disposed = false;

  String? get activeGroupId => group?.id;
  String? get targetId => single?.id ?? activeGroupId;
  Iterable<Lamp> members(LightGroup group) =>
      group.members.map((id) => devices[id]).whereType<Lamp>();
  Iterable<Lamp> get targets => group == null ? [?single] : members(group!);
  LinkState get status {
    if (targets.any((d) => d.link == LinkState.error)) return LinkState.error;
    if (targets.any((d) => d.link == LinkState.connecting)) {
      return LinkState.connecting;
    }
    if (targetId == null || targets.any((d) => d.link == LinkState.offline)) {
      return LinkState.offline;
    }
    return LinkState.online;
  }

  void saveGroup(String name, List<String> ids, [LightGroup? group]) {
    final target = group ?? LightGroup(_storage.newId(), name, ids);
    target
      ..members = ids
      ..name = name.trim();
    groups[target.id] = target;
  }

  void scheduleSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 180), flush);
  }

  Future<void> _saveLights() => _storage.writeList(
    'lights',
    devices.values.map((lamp) => lamp.toMap()).toList(),
  );

  Future<bool> add(Lamp lamp) async {
    devices[lamp.id] = lamp;
    try {
      await _saveLights();
      return true;
    } catch (_) {
      devices.remove(lamp.id);
      scheduleSave();
      return false;
    }
  }

  Future<void> flush() async {
    _saveTimer?.cancel();
    try {
      await Future.wait([
        _saveLights(),
        _storage.writeList(
          'groups',
          groups.values.map((d) => d.toMap()).toList(),
        ),
        _storage.prefs.setString('active', targetId ?? ''),
      ]);
      storageError = null;
    } catch (_) {
      storageError = 'Could not save your lights. Check available storage.';
      if (!_disposed) _onError();
    }
  }

  void dispose() {
    _disposed = true;
    _saveTimer?.cancel();
  }
}

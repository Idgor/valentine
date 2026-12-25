import 'dart:async';
import 'package:flutter/material.dart';
import '../core/storage.dart';
import 'data/command_queue.dart';
import 'data/light_store.dart';
import 'gateway.dart';
import 'models.dart';

export 'models.dart';

part 'controls.dart';

class Lights extends ChangeNotifier {
  Lights(Storage storage, this.gateway) {
    _store = LightStore(storage, notifyListeners);
    _queue = CommandQueue(gateway, notifyListeners, _changed);
    gateway.listen(onFound: _discoveries.add, onLost: _lost);
  }

  final LightGateway gateway;
  late final LightStore _store;
  late final CommandQueue _queue;
  final _discoveries = StreamController<BleScanResult>.broadcast();
  final _adding = <String>{};
  Timer? _widgetTimer;
  Object? _owner;
  bool _disposed = false;

  Stream<BleScanResult> get discoveries => _discoveries.stream;
  Map<String, Lamp> get devices => _store.devices;
  Map<String, LightGroup> get groups => _store.groups;
  Lamp? get single => _store.single;
  LightGroup? get group => _store.group;
  String? get activeGroupId => _store.activeGroupId;
  String? get targetId => _store.targetId;
  bool get hasSingle => single?.link == LinkState.online;
  bool get hasTarget => targetId != null;
  String get name => single?.name ?? group?.name ?? 'No device selected';
  Iterable<Lamp> members(LightGroup group) => _store.members(group);
  Iterable<Lamp> get targets => _store.targets;
  LinkState get status => _store.status;
  String? get storageError => _store.storageError;
  Future<void> flush() => _store.flush();

  Color get color => targets.firstOrNull?.color ?? basicColors.first;
  double get brightness => targets.firstOrNull?.brightness ?? 1;
  double get temperature => targets.firstOrNull?.temperature ?? .5;
  bool get power => targets.any((d) => d.power);
  String? get selectedEffect => group?.effect ?? single?.effect;

  Future<void> restore() async {
    await checkWidget();
    if (_disposed) return;
    await Future.wait(targets.map(_queue.send));
    _publish();
  }

  Future<void> checkWidget() async {
    final update = await gateway.widgetChange();
    final lamp = single;
    if (lamp == null || lamp.id != update?.id || _disposed) return;
    _owner = null;
    lamp
      ..power = update!.power
      ..color = update.color
      ..brightness = update.brightness
      ..effect = null;
    _changed();
  }

  void _lost(String id) {
    final device = devices[id];
    if (device == null) return;
    device
      ..link = LinkState.error
      ..error = 'Connection lost. Move closer to the light and try again.';
    _queue.discard(id);
    _changed();
  }

  Future<bool> add(Lamp lamp) async {
    if (_adding.contains(lamp.id)) return false;
    if (devices.containsKey(lamp.id)) return true;
    _adding.add(lamp.id);
    var saved = false;
    try {
      lamp.power = true;
      await _queue.send(lamp);
      if (_disposed || lamp.link != LinkState.online) return false;
      saved = await _store.add(lamp);
      if (!saved) {
        lamp.link = LinkState.error;
        lamp.error = 'Could not save this light. Check available storage.';
      }
      if (!_disposed) notifyListeners();
      return saved;
    } finally {
      try {
        if (!saved && !lamp.homeKit) await gateway.disconnect(lamp.id);
      } finally {
        _adding.remove(lamp.id);
      }
    }
  }

  void _activate({Lamp? lamp, LightGroup? group}) {
    if (_owner != null) _restoreBase();
    _owner = null;
    _store.single = lamp;
    _store.group = group;
    _changed();
  }

  void beginSync(Object owner) {
    _owner = owner;
    if (single case final lamp? when !lamp.power) {
      setPower(lamp, true);
    } else {
      notifyListeners();
    }
  }

  bool ownsSync(Object owner) => identical(_owner, owner);
  void sync(Object owner, {Color? color, double? brightness}) {
    if (!ownsSync(owner)) return;
    for (final lamp in targets) {
      if (!lamp.power || lamp.link == LinkState.error) continue;
      _queue.send(lamp, color: color, brightness: brightness);
    }
  }

  void endSync(Object owner) {
    if (!ownsSync(owner)) return;
    _owner = null;
    _restoreBase();
    _changed();
  }

  void _restoreBase() {
    for (final lamp in targets) {
      if (lamp.power && lamp.link == LinkState.online) _queue.send(lamp);
    }
  }

  void _changed() {
    if (_disposed) return;
    notifyListeners();
    _store.scheduleSave();
    _widgetTimer ??= Timer(const Duration(milliseconds: 350), _publish);
  }

  void _publish() {
    _widgetTimer = null;
    gateway.share(single);
  }

  @override
  void dispose() {
    _disposed = true;
    _store.dispose();
    _queue.dispose();
    _widgetTimer?.cancel();
    _discoveries.close();
    gateway.dispose();
    super.dispose();
  }
}

part of 'lights.dart';

extension LightControls on Lights {
  Future<void> select(Lamp lamp) async {
    if (single == lamp && lamp.link == LinkState.online) {
      _activate();
      return;
    }
    _activate(lamp: lamp);
    await setPower(lamp, true);
  }

  Future<void> setPower(Lamp lamp, bool on) {
    lamp.power = on;
    if (!on && single == lamp) _owner = null;
    _changed();
    return _queue.send(lamp);
  }

  Future<void> powerGroup(LightGroup group, bool on) async {
    if (on) {
      _activate(group: group);
    } else if (group == this.group) {
      _activate();
    }
    await Future.wait(members(group).map((lamp) => setPower(lamp, on)));
  }

  void toggle() {
    if (group != null) {
      powerGroup(group!, !power);
    } else if (single != null) {
      setPower(single!, !power);
    }
  }

  void saveGroup(String name, List<String> ids, [LightGroup? group]) {
    _store.saveGroup(name, ids, group);
    _changed();
  }

  void deleteGroup(LightGroup group) {
    if (group == this.group) _activate();
    groups.remove(group.id);
    _changed();
  }

  void assign(LightGroup group, String? track) {
    group.track = track;
    if (track != null) group.effect = null;
    _changed();
  }

  void effect(String? id) {
    group?.effect = id;
    if (id != null) group?.track = null;
    for (final lamp in targets) {
      lamp.effect = id;
    }
    _changed();
  }

  void adjust({
    Color? color,
    double? brightness,
    double? temperature,
    bool? on,
    LightGroup? group,
  }) {
    if (group != null) _activate(group: group);
    _owner = null;
    if (this.group case final g?) {
      g.effect = null;
      if (color != null) g.hasPalette = true;
    }
    for (final lamp in targets) {
      lamp.effect = null;
      lamp.power = on ?? true;
      if (temperature != null) lamp.temperature = temperature;
      if (color != null) lamp.color = color;
      if (brightness != null) lamp.brightness = brightness;
      _queue.send(lamp);
    }
    if (on == false && this.group != null) _activate();
    _changed();
  }
}

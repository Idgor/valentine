import 'package:flutter/material.dart';

import '../../core/storage.dart';
import '../../lights/lights.dart';
import '../../modes/modes.dart';
import 'rhythm.dart';

enum Reaction {
  color('Change Color'),
  brightness('Change Brightness'),
  both('Change Both');

  const Reaction(this.label);
  final String label;
}

class MusicColors {
  final Modes modes;
  final Storage? _storage;
  Reaction reaction;
  List<Color> manual;
  String? modeId;

  MusicColors(
    this.modes,
    this._storage,
    this.reaction,
    this.manual,
    this.modeId,
  );

  factory MusicColors.load(Storage storage, Modes modes) {
    final prefs = storage.prefs;
    final selected = prefs.getString('music.reaction');
    return MusicColors(
      modes,
      storage,
      Reaction.values.where((r) => r.name == selected).firstOrNull ??
          Reaction.both,
      (prefs.getStringList('music.colors') ?? [])
          .map(int.tryParse)
          .whereType<int>()
          .map(Color.new)
          .toList(),
      prefs.getString('music.mode'),
    );
  }

  // Group changes live only as long as the group session, never in its saved settings.
  MusicColors forGroup(bool hasPalette) => MusicColors(
    modes,
    null,
    hasPalette ? Reaction.brightness : Reaction.both,
    manual,
    hasPalette ? null : modeId,
  );

  LightMode? get mode => modes.byId(modeId);

  List<Color> get colors => mode?.colors ?? manual;
  bool get needsColors =>
      reaction != Reaction.brightness && mode == null && manual.length < 2;

  void save({Reaction? choice, List<Color>? palette, LightMode? effect}) {
    final prefs = _storage?.prefs;
    if (choice != null) {
      reaction = choice;
      prefs?.setString('music.reaction', choice.name);
    }
    if (palette != null) {
      manual = List.unmodifiable(palette);
      modeId = null;
      prefs?.remove('music.mode');
      prefs?.setStringList(
        'music.colors',
        palette.map((color) => color.toARGB32().toString()).toList(),
      );
    } else if (effect != null) {
      modeId = effect.id;
      prefs?.setString('music.mode', effect.id);
    }
  }

  void send(Lights lights, Object owner, Pulse pulse) {
    Color? color;
    if (reaction != Reaction.brightness) {
      final selected = mode;
      if (selected != null) {
        // Advance the effect clock faster at detected onsets, also after seeking.
        final elapsed = Duration(
          milliseconds: pulse.tick * 35 + pulse.beat * 240,
        );
        color = selected.frame(elapsed, ModeSpeed.normal).color;
      } else if (manual.length >= 2) {
        color = manual[pulse.beat % manual.length];
      }
    }
    lights.sync(
      owner,
      color: color,
      brightness: reaction == Reaction.color
          ? null
          : .05 + .95 * pulse.strength,
    );
  }
}

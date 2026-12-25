import 'package:flutter/material.dart';

const basicColors = [
  Color(0xFFF9D537),
  Color(0xFFF08C11),
  Color(0xFF26F011),
  Color(0xFF100DFC),
  Color(0xFFCE29B5),
  Color(0xFFF21238),
];

enum LinkState {
  offline('Not connected'),
  connecting('Connecting…'),
  online('Connected'),
  error('Connection Error');

  const LinkState(this.label);
  final String label;
}

class BleScanResult {
  BleScanResult.fromMap(Map data)
    : id = data['id'],
      name = (data['name'] as String? ?? '').trim(),
      family = data['family'],
      systemConnected = data['systemConnected'] == true;

  final String id;
  final String name;
  final String? family;
  final bool systemConnected;

  String get label => name.isNotEmpty ? name : family ?? 'Bluetooth light';
  bool get isLightCandidate =>
      !_adapterName.hasMatch(name) &&
      (systemConnected || family != null || _lightName.hasMatch(name));

  static final _adapterName = RegExp(r'^(OBD|ELM327)', caseSensitive: false);
  static final _lightName = RegExp(
    r'^(M?ELK[-_ ]|BLEDOM|LED[-_ ]?(BLE|NET|STRIP)|BLK|TRIONES|ZENGGE|SENGLED)',
    caseSensitive: false,
  );
}

class Lamp {
  Lamp(this.id, this.name, this.family);
  final String id;
  final String name;
  final String family;
  LinkState link = LinkState.offline;
  String? error;
  bool power = false;
  Color color = basicColors.first;
  double brightness = 1;
  double temperature = .5;
  String? effect;
  bool get homeKit => family == 'HomeKit';
  String get connection => homeKit ? family : 'BLE · $family';

  factory Lamp.fromMap(Map data) =>
      Lamp(data['id'], data['name'], data['family'])
        ..color = Color(data['color'] ?? basicColors.first.toARGB32())
        ..brightness = (data['brightness'] as num? ?? 1).toDouble().clamp(0, 1)
        ..power = data['power'] == true
        ..temperature = (data['temperature'] as num? ?? .5).toDouble().clamp(
          0,
          1,
        )
        ..effect = data['effect'];

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'family': family,
    'color': color.toARGB32(),
    'brightness': brightness,
    'temperature': temperature,
    'power': power,
    'effect': effect,
  };
}

class LightGroup {
  LightGroup(this.id, this.name, this.members);
  final String id;
  String name;
  List<String> members;
  String? track;
  String? effect;
  bool hasPalette = false;

  static String? _legacyTrack(String? id) {
    if (id == null || !id.startsWith('TR')) return id;
    final number = int.tryParse(id.substring(2));
    return switch (number) {
      7 || 20 => null,
      21 => 'TR19',
      final int n when n >= 8 && n <= 19 =>
        'TR${(n - 1).toString().padLeft(2, '0')}',
      _ => id,
    };
  }

  factory LightGroup.fromMap(Map<String, dynamic> data) =>
      LightGroup(data['id'], data['name'], List<String>.from(data['members']))
        ..track = data['trackId'] ?? _legacyTrack(data['track'])
        ..effect = data['effect']
        ..hasPalette = data['hasPalette'] == true;
  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'members': members,
    'trackId': track,
    'effect': effect,
    'hasPalette': hasPalette,
  };
}

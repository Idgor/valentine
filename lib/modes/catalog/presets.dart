import 'dart:ui';

import 'light_mode.dart';

LightMode _mode(
  String id,
  String name,
  String cover,
  ModeEffect effect,
  List<int> rgb, {
  bool dark = false,
}) => LightMode(
  id: id,
  name: name,
  asset: 'assets/modes/$cover.png',
  effect: effect,
  colors: [for (final value in rgb) Color(0xff000000 | value)],
  startDark: dark,
);

final presets = List<LightMode>.unmodifiable([
  _mode('glow1', 'Holiday mood', 'holiday', ModeEffect.throbbing, [0xD00000]),
  _mode('glow2', 'Moonlight Flow', 'moonlit_flow', ModeEffect.wave, [
    0xA9CCE3,
    0x34495E,
    0x5DADE2,
  ], dark: true),
  _mode('glow3', 'Restless sea', 'sea', ModeEffect.throbbing, [0x1646F1]),
  _mode('glow4', 'Sunny day', 'sunny', ModeEffect.throbbing, [0xF49226]),
  _mode('glow5', 'Neon Rush', 'neon_rush', ModeEffect.strobe, [
    0x00FF3C,
    0x8A2BE2,
  ]),
  _mode('glow6', 'Glass Touch', 'glass_touch', ModeEffect.ripple, [0xE6E6FA]),
  _mode('glow7', 'Night party', 'night', ModeEffect.throbbing, [0x560098]),
  _mode('glow8', 'Electric Echo', 'electric_echo', ModeEffect.strobe, [
    0xF4D03F,
  ]),
  _mode('glow9', 'Romantic night', 'romantic', ModeEffect.fade, [0xD00000]),
  _mode('glow10', 'Silent smooth', 'silent', ModeEffect.fade, [0x1646F1]),
  _mode('glow11', 'Desert Mirage', 'desert_migrate', ModeEffect.wave, [
    0xF9E79F,
    0xEDBB99,
    0xDC7633,
  ]),
  _mode('glow12', 'Sunset sky', 'sunset', ModeEffect.fade, [0xF49226]),
  _mode('glow13', 'Night sky', 'night-sky', ModeEffect.fade, [0x560098]),
  _mode('glow14', 'Coral reef', 'coral_reef', ModeEffect.wave, [
    0xFF7F50,
    0x40E0D0,
    0x1E90FF,
  ]),
  _mode('glow15', 'Cyber Pop', 'cyber_pop', ModeEffect.strobe, [
    0xFF1493,
    0x00FFFF,
    0x32CD32,
  ]),
  _mode('transition1', 'Ethereal Dreams', 'ethereal', ModeEffect.fade, [
    0x6868BD,
    0xABE9E5,
    0x78A4E9,
  ]),
  _mode('transition2', 'Sad Melody', 'sad', ModeEffect.fade, [
    0x00376D,
    0x1869A3,
    0x97C7E5,
  ]),
  _mode('transition3', 'Velvet Shadows', 'velvet', ModeEffect.throbbingVelvet, [
    0x7A0D07,
    0xD73528,
  ]),
  _mode('transition4', 'Dancing Flames', 'dancing', ModeEffect.throbbing, [
    0xFFF732,
    0xE7461E,
    0x930B00,
    0x1A0763,
  ]),
  _mode('transition5', 'Distant Echoes', 'distant', ModeEffect.fade, [
    0x23A7C9,
    0x204E57,
  ], dark: true),
  _mode('transition6', 'Gentle Breeze', 'gentle', ModeEffect.fade, [
    0xA0DEEB,
    0xDEF8E9,
  ], dark: true),
  _mode('transition7', 'Starlit Dreams', 'starlit', ModeEffect.throbbing, [
    0x022D65,
    0x540096,
    0x001DB7,
    0xB700B0,
  ]),
  _mode('transition8', 'Eternal Sunshine', 'eternal', ModeEffect.fade, [
    0xFFC42B,
    0xE86F00,
  ], dark: true),
  _mode('transition9', 'Prism Drift', 'prism_drift', ModeEffect.fade, [
    0xFF6FB7,
    0x6FA8FF,
    0x6FFF8B,
  ], dark: true),
  _mode('transition10', 'Mystic Aurora', 'mystic_aurora', ModeEffect.fade, [
    0x7B68EE,
    0x00FA9A,
    0x40E0D0,
  ], dark: true),
]);

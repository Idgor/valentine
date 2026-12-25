import 'dart:ui';

import '../../core/storage.dart';

enum BannerFont {
  doto('Doto'),
  allertaStencil('Allerta Stencil'),
  wallpoet('Wallpoet'),
  exo('Exo'),
  copse('Copse');

  const BannerFont(this.family);
  final String family;
}

class BannerSettings {
  const BannerSettings({
    this.text = '',
    this.textColor = const Color(0xFF007AFF),
    this.backgroundColor = const Color(0xFF1E1F23),
    this.font = BannerFont.doto,
    this.size = 80,
    this.speed = 5,
    this.mirror = false,
  });

  static final lineBreaks = RegExp(r'[\r\n\u0085\u2028\u2029]');

  final String text;
  final Color textColor;
  final Color backgroundColor;
  final BannerFont font;
  final int size;
  final int speed;
  final bool mirror;

  bool get empty => text.trim().isEmpty;
  int get pointsPerSecond => 20 + 10 * speed.clamp(1, 10).toInt();
  double get fontSize =>
      size <= 80 ? 50 + (size - 50) * 46 / 30 : 96 + (size - 80) * 49 / 20;

  BannerSettings copyWith({
    String? text,
    Color? textColor,
    Color? backgroundColor,
    BannerFont? font,
    int? size,
    int? speed,
    bool? mirror,
  }) => BannerSettings(
    text: text ?? this.text,
    textColor: textColor ?? this.textColor,
    backgroundColor: backgroundColor ?? this.backgroundColor,
    font: font ?? this.font,
    size: size ?? this.size,
    speed: speed ?? this.speed,
    mirror: mirror ?? this.mirror,
  );

  Map<String, dynamic> toJson() => {
    'text': text,
    'textColor': textColor.toARGB32(),
    'backgroundColor': backgroundColor.toARGB32(),
    'font': font.name,
    'size': size,
    'speed': speed,
    'mirror': mirror,
  };

  factory BannerSettings.decode(Map<String, dynamic> data) {
    if (data
        case {
          'text': String text,
          'textColor': int fg && >= 0 && <= 0xffffffff,
          'backgroundColor': int bg && >= 0 && <= 0xffffffff,
          'font': String font,
          'size': int size && >= 50 && <= 100,
          'speed': int speed && >= 0 && <= 10,
          'mirror': bool mirror,
        }
        when text.trim().isNotEmpty &&
            !lineBreaks.hasMatch(text) &&
            size % 10 == 0) {
      return BannerSettings(
        text: text,
        textColor: Color(fg),
        backgroundColor: Color(bg),
        font: BannerFont.values.byName(font),
        size: size,
        speed: speed,
        mirror: mirror,
      );
    }
    throw const FormatException('Invalid banner');
  }
}

class BannerHistory {
  const BannerHistory(this._storage);
  final Storage _storage;
  static const _key = 'led_banner_history';

  List<BannerSettings> read() => _storage.readList(_key, BannerSettings.decode);
  Future<void> clear() => _write(const []);
  Future<void> add(BannerSettings item) => _write([item, ...read()]);

  Future<void> _write(List<BannerSettings> entries) async {
    try {
      await _storage.writeList(_key, [
        for (final entry in entries) entry.toJson(),
      ]);
    } catch (_) {
      await _storage.prefs.reload();
      rethrow;
    }
  }
}

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';

import '../../core/ui.dart';
import 'banner_display.dart';
import 'banner_settings.dart';
import 'banner_slider.dart';
import 'colors/banner_color_tile.dart';

class BannerControls extends StatelessWidget {
  const BannerControls({
    super.key,
    required this.layout,
    required this.onChanged,
  });

  final BannerLayout layout;
  final ValueChanged<BannerSettings> onChanged;

  @override
  Widget build(BuildContext context) {
    final item = layout.settings;
    final canScroll = item.empty || layout.scroll;
    final label = Theme.of(context).textTheme.titleMedium;
    return CardTheme(
      data: CardTheme.of(context).copyWith(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          BannerSlider(
            title: 'Text Size',
            value: item.size,
            min: 50,
            max: 100,
            divisions: 5,
            start: const Text('T', style: TextStyle(fontSize: 12)),
            end: const Text('T', style: TextStyle(fontSize: 20)),
            onChanged: (size) => onChanged(item.copyWith(size: size)),
          ),
          BannerSlider(
            title: 'Scroll Speed',
            value: item.speed,
            min: 0,
            max: 10,
            divisions: 10,
            start: const Icon(CupertinoIcons.tortoise),
            end: const Icon(CupertinoIcons.hare),
            onChanged: canScroll
                ? (speed) => onChanged(item.copyWith(speed: speed))
                : null,
          ),
          BannerColorTile(
            label: 'Text Color',
            color: item.textColor,
            onChanged: (color) => onChanged(item.copyWith(textColor: color)),
          ),
          BannerColorTile(
            label: 'Background Color',
            color: item.backgroundColor,
            onChanged: (color) =>
                onChanged(item.copyWith(backgroundColor: color)),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 12,
                children: [
                  Text('Font', style: label),
                  Row(
                    spacing: 8,
                    children: [
                      for (final font in BannerFont.values)
                        Expanded(
                          child: _FontButton(
                            font: font,
                            selected: item.font == font,
                            onTap: () => onChanged(item.copyWith(font: font)),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          Card(
            child: SwitchListTile(
              minTileHeight: 64,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12),
              title: Text('Mirror Text', style: label),
              value: item.mirror,
              onChanged: (mirror) => onChanged(item.copyWith(mirror: mirror)),
            ),
          ),
        ],
      ),
    );
  }
}

class _FontButton extends StatelessWidget {
  const _FontButton({
    required this.font,
    required this.selected,
    required this.onTap,
  });

  final BannerFont font;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: font.family,
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: selected ? accent : scheme.outlineVariant,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 40,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  'Aa',
                  style: bannerStyle(
                    font,
                    20,
                    selected ? scheme.onPrimary : scheme.onSurface,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

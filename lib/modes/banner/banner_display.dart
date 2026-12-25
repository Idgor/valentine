import 'package:flutter/material.dart';

import 'banner_settings.dart';

TextStyle bannerStyle(BannerFont font, double size, Color color) => TextStyle(
  inherit: false,
  fontFamily: font.family,
  fontSize: size,
  color: color,
  height: 1,
  fontVariations: font == BannerFont.doto
      ? const [FontVariation('ROND', 100), FontVariation.weight(800)]
      : null,
);

/// Preview and presentation share a single logical landscape viewport.
class BannerLayout {
  BannerLayout(BuildContext context, this.settings)
    : width = MediaQuery.sizeOf(context).longestSide,
      direction = Directionality.of(context);

  final BannerSettings settings;
  final TextDirection direction;
  final double width;
  late final span = TextSpan(
    text: settings.text,
    style: bannerStyle(settings.font, settings.fontSize, settings.textColor),
  );
  late final textWidth = TextPainter.computeWidth(
    text: span,
    textDirection: direction,
    maxLines: 1,
  );
  bool get scroll => !settings.empty && textWidth > width;
  double get distance => textWidth + width;
  Duration get period => Duration(
    microseconds:
        (distance * Duration.microsecondsPerSecond / settings.pointsPerSecond)
            .round(),
  );
}

class BannerDisplay extends StatelessWidget {
  const BannerDisplay(this.layout, {super.key});
  final BannerLayout layout;

  @override
  Widget build(BuildContext context) {
    final settings = layout.settings;
    if (settings.empty) {
      return ColoredBox(
        color: settings.backgroundColor,
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              'Type your text',
              textScaler: TextScaler.noScaling,
              style: bannerStyle(settings.font, 32, settings.textColor),
            ),
          ),
        ),
      );
    }
    final line = Transform.flip(
      flipX: settings.mirror,
      child: RichText(
        text: layout.span,
        textDirection: layout.direction,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.visible,
      ),
    );
    return ColoredBox(
      color: settings.backgroundColor,
      child: FittedBox(
        fit: BoxFit.contain,
        child: SizedBox(
          width: layout.width,
          height: settings.fontSize * 1.2,
          child: layout.scroll
              ? ClipRect(
                  child: _ScrollLine(
                    key: ValueKey(settings.text),
                    layout: layout,
                    child: line,
                  ),
                )
              : Center(child: line),
        ),
      ),
    );
  }
}

class _ScrollLine extends StatefulWidget {
  const _ScrollLine({super.key, required this.layout, required this.child});
  final BannerLayout layout;
  final Widget child;

  @override
  State<_ScrollLine> createState() => _ScrollLineState();
}

class _ScrollLineState extends State<_ScrollLine>
    with SingleTickerProviderStateMixin {
  late final _position = AnimationController(
    vsync: this,
    value: widget.layout.width / widget.layout.distance,
  )..repeat(period: widget.layout.period);

  @override
  void didUpdateWidget(_ScrollLine oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.layout.period != widget.layout.period) {
      _position.repeat(period: widget.layout.period);
    }
  }

  @override
  void dispose() {
    _position.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => OverflowBox(
    alignment: Alignment.centerLeft,
    minWidth: 0,
    maxWidth: double.infinity,
    minHeight: 0,
    child: AnimatedBuilder(
      animation: _position,
      child: widget.child,
      builder: (_, line) => Transform.translate(
        offset: Offset(
          widget.layout.width - _position.value * widget.layout.distance,
          0,
        ),
        child: line,
      ),
    ),
  );
}

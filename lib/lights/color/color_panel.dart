import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/ui.dart';
import '../lights.dart';
import 'color_levels.dart';
import 'color_swatches.dart';
import 'color_wheel.dart';

class ColorPanel extends StatelessWidget {
  const ColorPanel({
    super.key,
    required this.color,
    required this.brightness,
    required this.temperature,
    required this.on,
    required this.onPower,
    required this.onChange,
    this.isGroup = false,
  });
  final Color color;
  final double brightness;
  final double temperature;
  final bool on;
  final bool isGroup;
  final VoidCallback onPower;
  final ColorChange onChange;

  Future<void> _choose(BuildContext context) async {
    final picked = await pickColor(
      context,
      color.withValues(alpha: brightness),
      alpha: true,
    );
    if (picked != null && context.mounted) {
      onChange(color: picked.withValues(alpha: 1), brightness: picked.a);
    }
  }

  bool _canDrag(BuildContext context) {
    if (!isGroup && !context.read<Lights>().hasTarget) {
      openDevices(context);
      return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final width = math.min(520.0, box.maxWidth - 40);
      final diameter = math.min(
        width - 16,
        (box.maxHeight - 296).clamp(242.0, 382.0),
      );
      return SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: box.maxHeight),
          child: Center(
            child: SizedBox(
              width: width,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 14),
                  ColorWheel(
                    diameter: diameter,
                    color: color,
                    power: on,
                    onPower: onPower,
                    canPick: () => _canDrag(context),
                    onColor: (c) => onChange(color: c),
                  ),
                  const SizedBox(height: 24),
                  ColorSwatches(
                    color: color,
                    onSelect: (value) => onChange(color: value),
                    onCustom: isGroup ? null : () => _choose(context),
                  ),
                  const SizedBox(height: 18),
                  ColorLevels(
                    color: color,
                    temperature: temperature,
                    brightness: brightness,
                    canChange: () => _canDrag(context),
                    onChange: onChange,
                  ),
                  const SizedBox(height: 14),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

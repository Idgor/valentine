import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/ui.dart';
import '../lights.dart';
import 'color_panel.dart';

class ColorTab extends StatelessWidget {
  const ColorTab({super.key});
  @override
  Widget build(BuildContext context) {
    final lights = context.watch<Lights>();
    return ColorPanel(
      color: lights.color,
      brightness: lights.brightness,
      temperature: lights.temperature,
      on: lights.power,
      onPower: () => lights.hasTarget ? lights.toggle() : openDevices(context),
      onChange: ({color, brightness, temperature}) {
        if (!lights.hasTarget) {
          openDevices(context);
          return;
        }
        lights.adjust(
          color: color,
          brightness: brightness,
          temperature: temperature,
        );
      },
    );
  }
}

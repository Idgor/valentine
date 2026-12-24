import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/storage.dart';
import '../../core/ui.dart';

class ModeCover extends StatelessWidget {
  const ModeCover({
    super.key,
    required this.colors,
    this.asset,
    this.cover,
    this.photo,
  });

  final List<Color> colors;
  final String? asset;
  final String? cover;
  final File? photo;

  @override
  Widget build(BuildContext context) {
    if (asset != null) return Image.asset(asset!, fit: BoxFit.cover);
    if (cover != null || photo != null) {
      return Image.file(
        photo ?? context.read<Storage>().file(cover!),
        fit: BoxFit.cover,
        cacheWidth: 640,
        errorBuilder: (_, _, _) => _gradient(),
      );
    }
    return _gradient();
  }

  Widget _gradient() => DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: colors.length > 1
            ? colors
            : [colors.firstOrNull ?? accent, panel],
      ),
    ),
  );
}

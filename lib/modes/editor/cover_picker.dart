import 'dart:io';

import 'package:flutter/material.dart';

import 'mode_cover.dart';

class CoverPicker extends StatelessWidget {
  const CoverPicker({
    super.key,
    required this.colors,
    required this.cover,
    required this.photo,
    required this.onChoose,
    required this.onReset,
  });

  final List<Color> colors;
  final String? cover;
  final File? photo;
  final VoidCallback onChoose;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final hasCover = photo != null || cover != null;
    return Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: SizedBox.square(
            dimension: 108,
            child: ModeCover(colors: colors, cover: cover, photo: photo),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextButton.icon(
                onPressed: onChoose,
                icon: const Icon(Icons.add_photo_alternate_outlined),
                label: Text(hasCover ? 'Replace photo' : 'Choose cover'),
              ),
              if (hasCover)
                TextButton(
                  onPressed: onReset,
                  child: const Text('Use default cover'),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

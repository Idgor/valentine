import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/ui.dart';
import 'banner_display.dart';
import 'banner_settings.dart';

class BannerInput extends StatelessWidget {
  const BannerInput({
    super.key,
    required this.layout,
    required this.controller,
    required this.focus,
    required this.onChanged,
    required this.bottomInset,
  });

  final BannerLayout layout;
  final TextEditingController controller;
  final FocusNode focus;
  final ValueChanged<String> onChanged;
  final double bottomInset;

  @override
  Widget build(BuildContext context) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(
        color: Theme.of(context).colorScheme.outlineVariant,
        width: 2,
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: SizedBox(height: 88, child: BannerDisplay(layout)),
        ),
        const SizedBox(height: 32),
        Text('Banner Text', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 16),
        TextField(
          controller: controller,
          focusNode: focus,
          scrollPadding: EdgeInsets.only(bottom: bottomInset),
          inputFormatters: [
            FilteringTextInputFormatter.deny(BannerSettings.lineBreaks),
          ],
          decoration: InputDecoration(
            hintText: 'Type your text',
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 16,
            ),
            enabledBorder: border,
            focusedBorder: border.copyWith(
              borderSide: const BorderSide(color: accent, width: 2),
            ),
          ),
          onTapOutside: (_) => focus.unfocus(),
          onChanged: onChanged,
        ),
      ],
    );
  }
}

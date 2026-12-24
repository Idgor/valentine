import 'package:flutter/material.dart';

import '../../core/ui.dart';
import '../banner/banner_editor.dart';

class BannerCard extends StatelessWidget {
  const BannerCard({super.key});

  @override
  Widget build(BuildContext context) => Card(
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    child: InkWell(
      onTap: () => push<void>(context, const BannerEditor()),
      child: Ink(
        height: 88,
        decoration: const BoxDecoration(
          image: DecorationImage(
            image: AssetImage('assets/modes/led_banner.png'),
            fit: BoxFit.fitHeight,
            alignment: Alignment.centerRight,
          ),
        ),
        child: Ink(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [panel, panel, Color(0x00191C27)],
              stops: [0, .29, .57],
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.only(left: 16),
            child: Align(
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'LED Banner',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Create glowing LED\nmessages',
                      style: TextStyle(fontSize: 13, height: 1.2, color: muted),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

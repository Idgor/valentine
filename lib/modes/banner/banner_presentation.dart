import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'banner_display.dart';
import 'banner_settings.dart';

class BannerPresentation extends StatefulWidget {
  const BannerPresentation(this.settings, {super.key});
  final BannerSettings settings;

  @override
  State<BannerPresentation> createState() => _BannerPresentationState();
}

class _BannerPresentationState extends State<BannerPresentation> {
  Timer? _hide;

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void dispose() {
    _hide?.cancel();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  void _showStop() {
    _hide?.cancel();
    setState(() {
      _hide = Timer(
        const Duration(seconds: 3),
        () => setState(() => _hide = null),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final portrait = MediaQuery.orientationOf(context) == Orientation.portrait;
    final background = Color.alphaBlend(
      widget.settings.backgroundColor,
      Colors.black,
    );
    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _showStop,
            child: RotatedBox(
              quarterTurns: portrait ? 1 : 0,
              child: BannerDisplay(BannerLayout(context, widget.settings)),
            ),
          ),
          if (_hide != null)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: SafeArea(
                top: false,
                minimum: const EdgeInsets.all(16),
                child: SizedBox(
                  height: 48,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: Size.zero,
                      foregroundColor: Colors.white,
                      backgroundColor: background.computeLuminance() > .5
                          ? Colors.black.withValues(alpha: .5)
                          : Colors.white.withValues(alpha: .25),
                    ),
                    icon: const Icon(Icons.stop_rounded),
                    label: const Text('Stop'),
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

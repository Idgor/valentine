import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/storage.dart';
import 'first_light.dart';
import 'light_story.dart';
import 'shell.dart';

/// First-run decisions are made before mounting the lighting and media tabs.
class LedLaunch extends StatefulWidget {
  const LedLaunch({super.key});

  /// Load the first scene before the native launch screen disappears.
  static Future<void> prepare(BuildContext context, Storage storage) async {
    if (storage.prefs.getBool(FirstLight.completedKey) ?? false) return;
    final room = LedArt.frame(LedArt.room, MediaQuery.sizeOf(context));
    await precacheImage(AssetImage(room), context);
  }

  @override
  State<LedLaunch> createState() => _LedLaunchState();
}

class _LedLaunchState extends State<LedLaunch> {
  late bool _complete;

  @override
  void initState() {
    super.initState();
    _complete =
        context.read<Storage>().prefs.getBool(FirstLight.completedKey) ?? false;
  }

  @override
  Widget build(BuildContext context) {
    if (_complete) return const Shell();
    return FirstLight(onDone: () => setState(() => _complete = true));
  }
}

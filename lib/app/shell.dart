import 'dart:async';
import 'dart:io';
import 'package:app_links/app_links.dart';
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../aura/aura.dart';
import '../core/ui.dart';
import '../lights/color/color_tab.dart';
import '../lights/lights.dart';
import '../music/music.dart';
import '../settings/settings.dart';
import 'device_header.dart';
import 'modes_page.dart';

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int tab = 0;
  late final AppLifecycleListener lifecycle;
  StreamSubscription<Uri>? links;
  @override
  void initState() {
    super.initState();
    final lights = context.read<Lights>();
    lifecycle = AppLifecycleListener(
      onResume: lights.checkWidget,
      onPause: lights.flush,
    );
    if (Platform.isIOS) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        lights.restore();
        links = AppLinks().uriLinkStream.listen(_openLink);
      });
    }
  }

  void _openLink(Uri uri) {
    if (!mounted || uri.scheme != 'ledcontroller') return;
    Navigator.of(context).popUntil((route) => route.isFirst);
    if (uri.host == 'opendevicesscreen') openDevices(context);
    if (uri.host == 'aura') setState(() => tab = 3);
  }

  @override
  void dispose() {
    links?.cancel();
    lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            if (tab != 4) const DeviceHeader(),
            Expanded(
              child: IndexedStack(
                index: tab,
                children: const [
                  ColorTab(),
                  ModesPage(),
                  MusicTab(),
                  AuraTab(),
                  SettingsTab(),
                ],
              ),
            ),
            if (!keyboard) const MiniPlayer(),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        height: 70,
        backgroundColor: const Color(0xFF12141E),
        indicatorColor: accent.withValues(alpha: .15),
        selectedIndex: tab,
        onDestinationSelected: (index) {
          FocusManager.instance.primaryFocus?.unfocus();
          setState(() => tab = index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(CupertinoIcons.color_filter),
            label: 'Color',
          ),
          NavigationDestination(
            icon: Icon(CupertinoIcons.square_stack_3d_up),
            label: 'Modes',
          ),
          NavigationDestination(
            icon: Icon(CupertinoIcons.music_note_2),
            label: 'Music',
          ),
          NavigationDestination(
            icon: Icon(CupertinoIcons.sparkles),
            label: 'Aura',
          ),
          NavigationDestination(
            icon: Icon(CupertinoIcons.gear_alt),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}

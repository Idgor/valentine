import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import '../core/ui.dart';
import '../lights/lights.dart';
import 'support/support_screen.dart';

class Tutorial extends StatefulWidget {
  const Tutorial({super.key, this.guide = false});
  final bool guide;
  @override
  State<Tutorial> createState() => _TutorialState();
}

class _TutorialState extends State<Tutorial> with WidgetsBindingObserver {
  final status = <String, bool>{};
  bool checking = false;
  bool started = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && started) _check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _check() async {
    if (checking) return;
    final gateway = context.read<Lights>().gateway;
    setState(() {
      started = true;
      checking = true;
    });
    for (final channel in ['bluetooth', 'home']) {
      try {
        status[channel] = await gateway.permission(channel);
      } catch (_) {
        status[channel] = false;
      }
      if (!mounted) return;
      setState(() {});
    }
    setState(() => checking = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.guide ? 'Connection guide' : 'Tutorial')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const InfoPanel(
            'Connect your lights',
            'Keep your iPhone close to the light while you pair it for the first time.',
            Icons.lightbulb_outline_rounded,
          ),
          Card(
            child: Column(
              children: [
                for (final (artwork, title, description) in const [
                  (
                    'assets/first_light/guide_power.png',
                    'Power on your light',
                    'Check its power supply and enable pairing mode.',
                  ),
                  (
                    'assets/first_light/guide_bluetooth.png',
                    'Turn on Bluetooth',
                    'Open Settings → Bluetooth. Disconnect other apps that may be controlling the light.',
                  ),
                  (
                    'assets/first_light/guide_home.png',
                    'Allow access',
                    'Enable Bluetooth or Apple Home access. For Matter, have the QR or setup code ready.',
                  ),
                  (
                    'assets/first_light/guide_select.png',
                    'Select your light',
                    'Go to My devices → +. Add a compatible light, then select it in All Lights.',
                  ),
                ])
                  ListTile(
                    leading: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.asset(
                        artwork,
                        width: 48,
                        height: 48,
                        fit: BoxFit.cover,
                        cacheWidth: 144,
                        excludeFromSemantics: true,
                      ),
                    ),
                    title: Text(title),
                    subtitle: Text(description),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          if (!started)
            FilledButton.tonal(
              onPressed: _check,
              child: const Text('Check permissions'),
            )
          else ...[
            if (checking) const LinearProgressIndicator(),
            for (final entry in status.entries)
              ListTile(
                title: Text(entry.key == 'home' ? 'HomeKit' : 'Bluetooth'),
                trailing: Text(
                  entry.value ? 'Allowed' : 'Unavailable',
                  style: TextStyle(color: entry.value ? mint : muted),
                ),
              ),
            TextButton(
              onPressed: openAppSettings,
              child: const Text('Open Settings'),
            ),
            FilledButton(
              onPressed: status.containsValue(true)
                  ? () {
                      if (widget.guide) {
                        Navigator.pop(context);
                      } else {
                        openDevices(context);
                      }
                    }
                  : null,
              child: const Text('Continue'),
            ),
          ],
          TextButton(
            onPressed: () => openSupport(context),
            child: const Text('Write to support'),
          ),
        ],
      ),
    ),
  );
}

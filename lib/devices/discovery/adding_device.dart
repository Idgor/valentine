import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import '../../core/ui.dart';
import '../../lights/lights.dart';
import '../../settings/support/support_screen.dart';
import '../../settings/tutorial.dart';
import '../lamp_row.dart';
import 'discovery.dart';
import 'pairing_screen.dart';

class AddingDevice extends StatelessWidget {
  const AddingDevice({super.key});
  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) => Discovery(context.read<Lights>())..start(),
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Adding device'),
        actions: [
          IconButton(
            tooltip: 'Connection guide',
            onPressed: () => push<void>(context, const Tutorial(guide: true)),
            icon: const Icon(Icons.help_outline_rounded),
          ),
        ],
      ),
      body: const SafeArea(child: _Results()),
    ),
  );
}

class _Results extends StatelessWidget {
  const _Results();
  @override
  Widget build(BuildContext context) {
    final search = context.watch<Discovery>();
    final lights = context.watch<Lights>();
    final available = search.available;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Card(
          child: ListTile(
            leading: const Icon(Icons.home_outlined),
            title: const Text('Add Matter-enabled device'),
            subtitle: const Text('HomeKit or Matter'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => push<void>(context, const PairingScreen()),
          ),
        ),
        const SizedBox(height: 28),
        if (lights.devices.isNotEmpty) ...[
          const Heading('Connected devices'),
          const SizedBox(height: 12),
          for (final device in lights.devices.values) LampRow(device),
          const SizedBox(height: 20),
        ],
        Heading(
          'Available devices',
          trailing: IconButton(
            tooltip: 'Scan again',
            onPressed: search.scanning || search.connecting != null
                ? null
                : search.start,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ),
        if (search.scanning) ...[
          const LinearProgressIndicator(),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Text(
              'Searching for Bluetooth lights…',
              style: TextStyle(color: muted),
            ),
          ),
        ],
        for (final device in available)
          _AvailableLight(device, key: ValueKey(device.id)),
        if (!search.scanning && available.isEmpty) ...[
          InfoPanel(
            'No device found?',
            search.error ??
                'Turn the light on and move your phone closer. Check that Bluetooth is enabled.',
            Icons.bluetooth_searching,
            action: FilledButton.tonal(
              onPressed: search.start,
              child: const Text('Try again'),
            ),
          ),
          if (search.error != null)
            TextButton(
              onPressed: openAppSettings,
              child: const Text('Settings'),
            ),
          TextButton(
            onPressed: () => push<void>(context, const Tutorial()),
            child: const Text('How to connect'),
          ),
          TextButton(
            onPressed: () => openSupport(context),
            child: const Text('Write to support'),
          ),
        ],
      ],
    );
  }
}

class _AvailableLight extends StatelessWidget {
  const _AvailableLight(this.device, {super.key});
  final BleScanResult device;

  @override
  Widget build(BuildContext context) {
    final search = context.watch<Discovery>();
    final busy = search.connecting == device.id;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        child: ListTile(
          leading: const CircleAvatar(
            child: Icon(Icons.lightbulb_outline_rounded),
          ),
          title: Text(device.label),
          subtitle: Text(
            busy
                ? 'Connecting…'
                : device.systemConnected
                ? 'Connected to iPhone'
                : 'Bluetooth',
          ),
          trailing: busy
              ? const SizedBox.square(
                  dimension: 22,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.add_circle_outline),
          onTap: search.connecting == null ? () => _add(context, search) : null,
        ),
      ),
    );
  }

  Future<void> _add(BuildContext context, Discovery search) async {
    final accepted = await confirm(
      context,
      'Add light?',
      'Connect to ${device.label} and turn it on?',
      action: 'Add and turn on',
    );
    if (!accepted || !context.mounted) return;
    final error = await search.add(device);
    if (error != null && context.mounted) notice(context, error);
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import '../../core/ui.dart';
import '../../lights/lights.dart';
import 'discovery.dart';
import 'qr_scanner.dart';

class PairingScreen extends StatefulWidget {
  const PairingScreen({super.key});
  @override
  State<PairingScreen> createState() => _PairingScreenState();
}

class _PairingScreenState extends State<PairingScreen> {
  final code = TextEditingController();
  bool busy = false;
  List<Lamp> available = [];
  String? error;
  @override
  void dispose() {
    code.dispose();
    super.dispose();
  }

  Future<void> _pair([String? payload]) async {
    if (busy) return;
    FocusScope.of(context).unfocus();
    final lights = context.read<Lights>();
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final result = await lights.gateway.homeLights(payload);
      if (!mounted) return;
      if (payload != null && result.length == 1) {
        await _save(result.single);
      } else {
        available = result;
        if (result.isEmpty) {
          error =
              'No lights found yet. Refresh Apple Home lights after pairing.';
        }
      }
    } catch (e) {
      error = readableError(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _save(Lamp lamp) async {
    final lights = context.read<Lights>();
    if (lights.devices.containsKey(lamp.id) || await lights.add(lamp)) {
      if (mounted) Navigator.pop(context);
    } else {
      error = lamp.error ?? 'Connection Error';
    }
  }

  Future<void> _scan() async {
    final result = await push<String>(context, const QrScanner());
    if (result != null && mounted) await _pair(result);
  }

  void _submit() {
    final value = code.text.trim();
    if (!RegExp(r'^(?:\d{11}|\d{21})$').hasMatch(value)) {
      setState(() => error = 'Enter 11 or 21 digits.');
      return;
    }
    _pair(value);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('HomeKit Device')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const InfoPanel(
            'Pair a light',
            'Scan its HomeKit or Matter QR code, or enter the Matter setup code.',
            Icons.home_rounded,
          ),
          FilledButton.icon(
            onPressed: busy ? null : _scan,
            icon: const Icon(Icons.qr_code_scanner),
            label: const Text('Scan QR code'),
          ),
          const SizedBox(height: 24),
          TextField(
            controller: code,
            enabled: !busy,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(21),
            ],
            decoration: InputDecoration(
              labelText: 'Enter setup code',
              helperText: '11 or 21 digits',
              errorText: error,
              errorMaxLines: 5,
            ),
          ),
          const SizedBox(height: 16),
          if (busy)
            const LinearProgressIndicator()
          else ...[
            FilledButton.tonal(
              onPressed: _submit,
              child: const Text('Connect'),
            ),
            TextButton(
              onPressed: () => _pair(''),
              child: const Text('Use Apple setup'),
            ),
            TextButton(
              onPressed: () => _pair(),
              child: const Text('Find lights in Apple Home'),
            ),
            if (error != null)
              TextButton(
                onPressed: openAppSettings,
                child: const Text('Settings'),
              ),
            for (final lamp in available)
              ListTile(
                title: Text(lamp.name),
                trailing: const Icon(Icons.add_circle_outline),
                onTap: () async {
                  setState(() => busy = true);
                  await _save(lamp);
                  if (mounted) setState(() => busy = false);
                },
              ),
          ],
        ],
      ),
    ),
  );
}

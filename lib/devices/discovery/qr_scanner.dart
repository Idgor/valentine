import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../core/ui.dart';

class QrScanner extends StatefulWidget {
  const QrScanner({super.key});
  @override
  State<QrScanner> createState() => _QrScannerState();
}

class _QrScannerState extends State<QrScanner> {
  final camera = MobileScannerController(formats: [BarcodeFormat.qrCode]);
  bool handled = false;
  @override
  void dispose() {
    camera.dispose();
    super.dispose();
  }

  Future<void> _detect(BarcodeCapture capture) async {
    if (handled || !mounted) return;
    final value = capture.barcodes.firstOrNull?.rawValue;
    if (value == null) return;
    handled = true;
    if (value.startsWith('X-HM://') || value.startsWith('MT:')) {
      Navigator.pop(context, value);
      return;
    }
    final retry = await confirm(
      context,
      'Unsupported code',
      'Scan a HomeKit or Matter QR code.',
      action: 'Try again',
    );
    if (!mounted) return;
    if (retry) {
      handled = false;
    } else {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: const CloseButton(),
      title: const Text('Scan QR code'),
      actions: [
        IconButton(
          tooltip: 'Flashlight',
          onPressed: camera.toggleTorch,
          icon: const Icon(Icons.flashlight_on_outlined),
        ),
      ],
    ),
    body: LayoutBuilder(
      builder: (context, box) {
        final rect = Rect.fromCenter(
          center: box.biggest.center(Offset.zero),
          width: box.maxWidth * .7,
          height: box.maxWidth * .7,
        );
        return Stack(
          fit: StackFit.expand,
          children: [
            MobileScanner(
              controller: camera,
              scanWindow: rect,
              onDetect: _detect,
              errorBuilder: (context, error) => Center(
                child: FilledButton(
                  onPressed: openAppSettings,
                  child: const Text('Allow camera in Settings'),
                ),
              ),
            ),
            Positioned.fromRect(
              rect: rect,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.white, width: 3),
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
              ),
            ),
            const Positioned(
              bottom: 64,
              left: 0,
              right: 0,
              child: Text(
                'Place the QR code inside the frame',
                textAlign: TextAlign.center,
                style: TextStyle(shadows: [Shadow(blurRadius: 4)]),
              ),
            ),
          ],
        );
      },
    ),
  );
}

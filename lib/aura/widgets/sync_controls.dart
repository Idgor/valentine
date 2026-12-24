import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/ui.dart';
import '../../lights/lights.dart';
import '../sync/image_sync.dart';

class SyncControls extends StatelessWidget {
  const SyncControls({
    super.key,
    required this.sync,
    required this.reset,
    required this.onStart,
    this.select,
  });
  final ImageSync sync;
  final VoidCallback reset;
  final VoidCallback onStart;
  final Future<void> Function()? select;

  @override
  Widget build(BuildContext context) {
    final hasLamp = context.select<Lights, bool>((lights) => lights.hasSingle);
    return ListenableBuilder(
      listenable: sync,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text(
                'Drag or pinch the frame',
                style: TextStyle(color: muted),
              ),
              TextButton.icon(
                onPressed: reset,
                icon: const Icon(Icons.crop_free_rounded),
                label: const Text('Full screen'),
              ),
            ],
          ),
          if (sync.interrupted)
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text(
                'Light sync was interrupted.',
                style: TextStyle(color: Colors.amber),
              ),
            ),
          FilledButton.icon(
            onPressed: !hasLamp
                ? select ?? () => openDevices(context)
                : sync.enabled
                ? sync.stop
                : onStart,
            icon: Icon(
              !hasLamp
                  ? Icons.lightbulb_outline_rounded
                  : sync.enabled
                  ? Icons.stop_rounded
                  : Icons.auto_awesome_rounded,
            ),
            label: Text(
              !hasLamp
                  ? 'Select LED Device'
                  : sync.enabled
                  ? 'Stop sync'
                  : 'Start sync',
            ),
          ),
        ],
      ),
    );
  }
}

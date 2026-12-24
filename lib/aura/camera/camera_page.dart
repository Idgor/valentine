import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

import '../../core/ui.dart';
import '../../lights/lights.dart';
import '../sync/frame_region.dart';
import '../widgets/selection_view.dart';
import '../widgets/sync_controls.dart';
import 'camera_session.dart';

class CameraPage extends StatefulWidget {
  const CameraPage({super.key});
  @override
  State<CameraPage> createState() => _CameraPageState();
}

class _CameraPageState extends State<CameraPage> with WidgetsBindingObserver {
  late final CameraSession _session;
  bool _choosing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _session = CameraSession(
      context.read<Lights>(),
      () => mounted && ModalRoute.of(context)?.isActive == true,
    )..resume();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_choosing) return;
    if (state == AppLifecycleState.resumed) {
      _session.resume();
    } else if (state != AppLifecycleState.inactive || _session.sync.enabled) {
      _session.suspend();
    }
  }

  Future<void> _choose() async {
    _choosing = true;
    await _session.suspend();
    if (!mounted) return;
    await openDevices(context);
    _choosing = false;
    if (mounted) _session.resume();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _session.dispose();
    super.dispose();
  }

  Widget _body() {
    if (_session.error case final error?) {
      return Center(
        child: InfoPanel(
          'Camera unavailable',
          error,
          Icons.videocam_off_outlined,
          action: Wrap(
            children: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              if (_session.denied)
                FilledButton(
                  onPressed: openAppSettings,
                  child: const Text('Settings'),
                )
              else
                FilledButton(
                  onPressed: _session.resume,
                  child: const Text('Retry'),
                ),
            ],
          ),
        ),
      );
    }
    final controller = _session.camera;
    if (controller == null || !controller.value.isInitialized) {
      return const Center(child: CircularProgressIndicator());
    }
    final value = controller.value;
    final portrait = [
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ].contains(value.deviceOrientation);
    return Column(
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 16),
          child: Text(
            'Aim at the screen and keep your phone still.',
            textAlign: TextAlign.center,
            style: TextStyle(color: muted),
          ),
        ),
        Expanded(
          child: SelectionView(
            ratio: portrait ? 1 / value.aspectRatio : value.aspectRatio,
            area: _session.area,
            onChanged: (area) => setState(() => _session.area = area),
            child: CameraPreview(controller),
          ),
        ),
        SyncControls(
          sync: _session.sync,
          reset: () => setState(() => _session.area = fullFrame),
          onStart: _session.sync.start,
          select: _choose,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Ambilight effect')),
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
        child: ListenableBuilder(
          listenable: _session,
          builder: (context, _) => _body(),
        ),
      ),
    ),
  );
}

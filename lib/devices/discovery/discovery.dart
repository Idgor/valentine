import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../../lights/lights.dart';

String readableError(Object error) =>
    error is PlatformException && error.message != null
    ? error.message!
    : 'Check the device and permissions, then try again.';

class Discovery extends ChangeNotifier {
  Discovery(this.lights) {
    _events = lights.discoveries.listen((result) {
      if (!scanning) return;
      _nearby[result.id] = result;
      notifyListeners();
    });
  }
  final Lights lights;
  final _nearby = <String, BleScanResult>{};
  late final StreamSubscription<BleScanResult> _events;
  Timer? _timer;
  bool _disposed = false;
  String? connecting;
  bool scanning = false;
  String? error;

  Iterable<BleScanResult> get available =>
      _nearby.values.where((device) => !lights.devices.containsKey(device.id));

  Future<String?> add(BleScanResult device) async {
    if (connecting != null || lights.devices.containsKey(device.id)) {
      return null;
    }
    connecting = device.id;
    notifyListeners();
    try {
      final lamp = await lights.gateway.connect(device);
      if (_disposed) {
        await lights.gateway.disconnect(device.id);
        return null;
      }
      if (await lights.add(lamp)) return null;
      return lamp.error ?? 'Could not add the light.';
    } catch (error) {
      return readableError(error);
    } finally {
      connecting = null;
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> start() async {
    if (scanning || connecting != null) return;
    _timer?.cancel();
    scanning = true;
    _nearby.clear();
    error = null;
    notifyListeners();
    try {
      await lights.gateway.scan();
      if (_disposed) return;
      _timer = Timer(const Duration(seconds: 10), () {
        scanning = false;
        notifyListeners();
      });
    } catch (e) {
      if (_disposed) return;
      scanning = false;
      error = readableError(e);
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _events.cancel();
    _timer?.cancel();
    lights.gateway.stopScan();
    super.dispose();
  }
}

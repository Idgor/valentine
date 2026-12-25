import 'package:flutter/services.dart';
import 'models.dart';

class LightGateway {
  static const _channel = MethodChannel('led/lights');
  void listen({
    required void Function(BleScanResult) onFound,
    required void Function(String) onLost,
  }) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'found') {
        final device = BleScanResult.fromMap(call.arguments);
        if (device.isLightCandidate) onFound(device);
      }
      if (call.method == 'lost') onLost(call.arguments);
    });
  }

  void dispose() => _channel.setMethodCallHandler(null);

  Future<void> scan() =>
      _channel.invokeMethod<void>('scan').timeout(const Duration(seconds: 25));
  Future<void> stopScan() => _channel.invokeMethod<void>('stopScan');
  Future<Lamp> connect(BleScanResult device) async {
    final family = await _channel.invokeMethod<String>('connect', device.id);
    if (family == null) throw StateError('Missing light profile');
    return Lamp(device.id, device.label, family);
  }

  Future<bool> permission(String channel) async =>
      await _channel.invokeMethod<bool>(channel) == true;
  Future<List<Lamp>> homeLights([String? code]) async {
    final data = await _channel.invokeListMethod<Map>('homeLights', code);
    return data?.map(Lamp.fromMap).toList() ?? [];
  }

  Future<void> send(Map<String, dynamic> state) => _channel
      .invokeMethod<void>('send', state)
      .timeout(const Duration(seconds: 15));
  Future<void> disconnect(String id) => _channel
      .invokeMethod<void>('disconnect', id)
      .timeout(const Duration(seconds: 3));
  Future<void> share(Lamp? lamp) =>
      _channel.invokeMethod<void>('publish', {'lamp': lamp?.toMap()});
  Future<Lamp?> widgetChange() async {
    final result = await _channel.invokeMapMethod<String, dynamic>(
      'widgetChange',
    );
    return result == null ? null : Lamp.fromMap(result);
  }
}

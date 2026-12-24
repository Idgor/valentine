import 'package:flutter/services.dart';
import '../gateway.dart';
import '../models.dart';

class CommandQueue {
  CommandQueue(this._gateway, this._onConnecting, this._onChanged);

  final LightGateway _gateway;
  final VoidCallback _onConnecting;
  final VoidCallback _onChanged;
  final _sending = <String, Future<void>>{};
  final _pending = <String, Map<String, dynamic>>{};
  bool _disposed = false;

  void discard(String id) => _pending.remove(id);

  Future<void> send(Lamp lamp, {Color? color, double? brightness}) {
    final state = lamp.toMap();
    if (color != null) state['color'] = color.toARGB32();
    if (brightness != null) state['brightness'] = brightness.clamp(0, 1);
    _pending[lamp.id] = state;
    return _sending[lamp.id] ??= _drain(lamp).whenComplete(() {
      _sending.remove(lamp.id);
    });
  }

  // Keep the latest frame per lamp rather than accumulating latency on slow writes.
  Future<void> _drain(Lamp lamp) async {
    if (lamp.link != LinkState.online) {
      lamp.link = LinkState.connecting;
      lamp.error = null;
      _onConnecting();
    }
    try {
      while (!_disposed && _pending.containsKey(lamp.id)) {
        await _gateway.send(_pending.remove(lamp.id)!);
        if (lamp.link == LinkState.connecting) {
          lamp.link = LinkState.online;
          _onChanged();
        }
      }
    } catch (error) {
      _pending.remove(lamp.id);
      lamp.link = LinkState.error;
      lamp.error = error is PlatformException
          ? error.message
          : 'The light did not respond. Check its power and connection.';
      _onChanged();
    }
  }

  void dispose() {
    _disposed = true;
    _pending.clear();
  }
}

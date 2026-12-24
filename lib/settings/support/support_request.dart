import 'dart:io';
import 'package:flutter/services.dart';
import '../../lights/lights.dart';
import '../product.dart';

class SupportRequest {
  const SupportRequest(this.manufacturer, this.model, this.comment);
  final String manufacturer;
  final String model;
  final String comment;

  Future<bool> send({
    required bool consent,
    required Iterable<Lamp> lamps,
  }) async {
    if (Product.supportEmail.isEmpty) {
      throw const FormatException(
        'A support address has not been configured for this build.',
      );
    }
    final text = StringBuffer(
      'Manufacturer: $manufacturer\nDevice model: $model\n\n$comment',
    );
    if (consent) {
      text.writeln('\n\nSystem: ${Platform.operatingSystemVersion}');
      for (final lamp in lamps) {
        text.writeln('${lamp.name} · ${lamp.connection} · ${lamp.link.label}');
      }
    }
    return await const MethodChannel('led/controls').invokeMethod<bool>(
          'support',
          {'to': Product.supportEmail, 'body': text.toString()},
        ) ??
        false;
  }
}

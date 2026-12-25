import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme.dart';

const platform = MethodChannel('led/controls');
final _colorEvents = const EventChannel(
  'native_color_picker_events',
).receiveBroadcastStream();

Stream<Color> pickerChanges(int pickerId) => _colorEvents
    .where(
      (event) =>
          event is Map &&
          event['pickerId'] == pickerId &&
          event['color'] is int,
    )
    .map((event) => Color(event['color'] as int));

Future<T?> push<T>(BuildContext context, Widget screen) =>
    Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => screen));

Future<void> openDevices(BuildContext context) =>
    Navigator.of(context).pushNamed<void>('/devices');

void notice(BuildContext context, String text) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(text), duration: const Duration(seconds: 3)),
    );
}

Future<Color?> pickColor(
  BuildContext context,
  Color initial, {
  bool alpha = false,
  int? pickerId,
}) async {
  try {
    final value = await platform.invokeMethod<int>('pickColor', {
      'color': initial.toARGB32(),
      'alpha': alpha,
      'pickerId': ?pickerId,
    });
    return value == null ? null : Color(value);
  } on MissingPluginException {
    return null;
  } on PlatformException catch (error) {
    if (context.mounted) {
      notice(context, error.message ?? 'Unable to open the color picker.');
    }
    return null;
  }
}

Future<bool> confirm(
  BuildContext context,
  String title,
  String message, {
  String action = 'Delete',
}) async {
  return await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(
                action,
                style: TextStyle(
                  color: action == 'Delete' ? Colors.redAccent : accent,
                ),
              ),
            ),
          ],
        ),
      ) ??
      false;
}

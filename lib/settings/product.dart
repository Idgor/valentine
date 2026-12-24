abstract final class Product {
  static const appName = 'LED Remote';
  static final supportForm = Uri.parse(
    'https://docs.google.com/forms/d/1YrmZHiRr8VEGxIWakS4NVQz7QyJk5K9x-6rI2O658v4/viewform',
  );
  static const supportEmail = String.fromEnvironment(
    'SUPPORT_EMAIL',
    defaultValue: 'hello@monopolapps.com',
  );
  static const storeId = String.fromEnvironment(
    'APP_STORE_ID',
    defaultValue: '6851075823',
  );
  static const storeUnavailable =
      'An App Store link is not available for this build.';

  static Uri? get link => RegExp(r'^[1-9]\d*$').hasMatch(storeId)
      ? Uri.https('apps.apple.com', '/app/id$storeId')
      : null;

  static Uri get storeLookup =>
      Uri.https('itunes.apple.com', '/lookup', {'id': storeId});

  static const terms =
      '$appName is a remote for compatible lights. Keep your lights, home and '
      'phone secure. Only connect devices you own or have permission to control.\n\n'
      'Compatibility depends on the light, firmware and permissions. Do not '
      'rely on this app for emergency or safety-critical lighting. Flashing '
      'lights can trigger seizures or discomfort. Stop the effect immediately '
      'if you feel unwell.\n\n'
      'Use media you own or are authorized to play and process. Linked videos '
      'are subject to the video provider’s terms and may become unavailable. '
      'Keep backups of important content. Deleting a mode, a history '
      'item or an imported file removes the app’s local copy.';

  static const privacy =
      '$appName stores lights, groups, color palettes, imported media, light '
      'patterns and banner history on this device. '
      'The app and its iOS widget share the selected light, its controls and '
      'its availability.\n\n'
      'Permissions and media\n'
      'Bluetooth and Apple Home are used to find, pair and control lights. '
      'Camera access is used to scan setup codes or sample colors. Microphone '
      'input is analyzed locally for light reactions. Selected photos, music '
      'and videos are processed locally. You can change permissions in iOS '
      'Settings. When you open a video link, the third-party video provider '
      'and its media servers receive your request and network information.\n\n'
      'App Store\n'
      'Checking for updates sends the app’s App Store ID to Apple. Ratings '
      'and reviews are handled by Apple.\n\n'
      'Support\n'
      'Support emails include what you enter. The iOS version, light names, '
      'connection types and status are added only if you select Include '
      'diagnostics. You can review or cancel the email before sending it.';
}

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:in_app_review/in_app_review.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/ui.dart';
import 'product.dart';

Future<void> rateApp(BuildContext context) async {
  if (Product.link == null) {
    notice(context, Product.storeUnavailable);
    return;
  }
  try {
    await InAppReview.instance.openStoreListing(appStoreId: Product.storeId);
  } on Exception {
    if (context.mounted) notice(context, 'Could not open the App Store.');
  }
}

Future<void> showAppVersion(BuildContext context) async {
  final PackageInfo info;
  try {
    info = await PackageInfo.fromPlatform();
    if (info.version.isEmpty) throw const FormatException('Missing version');
  } on Exception {
    if (context.mounted) notice(context, 'Could not read the app version.');
    return;
  }
  if (!context.mounted) return;
  final build = info.buildNumber.isEmpty ? '' : ' (${info.buildNumber})';
  await showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      scrollable: true,
      title: const Text('Current version'),
      content: Text('${Product.appName}\n${info.version}$build'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('OK'),
        ),
      ],
    ),
  );
}

Future<void> checkAppUpdate(BuildContext context) async {
  final link = Product.link;
  if (link == null) {
    notice(context, Product.storeUnavailable);
    return;
  }
  final client = http.Client();
  final bool? openStore;
  try {
    final release = _lookupRelease(client);
    openStore = await showDialog<bool>(
      context: context,
      builder: (context) => _UpdateDialog(release: release),
    );
  } finally {
    client.close();
  }
  if (openStore != true || !context.mounted) return;
  try {
    if (await launchUrl(link, mode: LaunchMode.externalApplication)) return;
  } on Exception {
    // The platform can throw instead of returning false.
  }
  if (context.mounted) notice(context, 'Could not open the App Store.');
}

typedef _Release = ({String version, bool hasUpdate});

Future<_Release?> _lookupRelease(http.Client client) async {
  try {
    final info = await PackageInfo.fromPlatform();
    final response = await client
        .get(Product.storeLookup)
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) return null;
    final Object? data = jsonDecode(utf8.decode(response.bodyBytes));
    if (data case {
      'results': [
        {
          'trackId': int id,
          'bundleId': String bundle,
          'version': String version,
        },
      ],
    } when id.toString() == Product.storeId && bundle == info.packageName) {
      return (version: version, hasUpdate: _newerThan(version, info.version));
    }
  } on Exception {
    return null;
  }
  return null;
}

bool _newerThan(String published, String installed) {
  List<int> parts(String version) {
    if (!RegExp(r'^\d+(?:\.\d+){0,2}$').hasMatch(version)) {
      throw const FormatException('Invalid app version');
    }
    return [...version.split('.').map(int.parse), 0, 0];
  }

  final latest = parts(published);
  final current = parts(installed);
  for (var i = 0; i < 3; i++) {
    if (latest[i] != current[i]) return latest[i] > current[i];
  }
  return false;
}

class _UpdateDialog extends StatelessWidget {
  const _UpdateDialog({required this.release});

  final Future<_Release?> release;

  @override
  Widget build(BuildContext context) => FutureBuilder<_Release?>(
    future: release,
    builder: (context, snapshot) {
      final checking = snapshot.connectionState != ConnectionState.done;
      final result = snapshot.data;
      final update = result?.hasUpdate == true;
      final message = switch (result) {
        null when checking => 'Checking the App Store…',
        null => 'Could not check for updates. Please try again later.',
        (hasUpdate: true, :final version) =>
          'Version $version is available on the App Store.',
        _ => 'No newer version is available.',
      };
      return AlertDialog(
        scrollable: true,
        title: const Text('App update'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(checking || update ? 'Cancel' : 'OK'),
          ),
          if (update)
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Update'),
            ),
        ],
      );
    },
  );
}

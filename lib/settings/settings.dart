import 'dart:async';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/ui.dart';
import 'app_store.dart';
import 'documents.dart';
import 'product.dart';
import 'support/support_screen.dart';
import 'tutorial.dart';

class SettingsTab extends StatelessWidget {
  const SettingsTab({super.key});

  Future<void> _openSupportForm(BuildContext context) async {
    bool opened;
    try {
      opened = await launchUrl(Product.supportForm);
    } on Exception {
      opened = false;
    }
    if (!opened && context.mounted) {
      notice(context, 'Could not open the support form.');
    }
  }

  Future<void> _share(BuildContext context) async {
    final link = Product.link;
    if (link == null) {
      notice(context, Product.storeUnavailable);
      return;
    }
    final box = context.findRenderObject();
    final origin = box is RenderBox && box.hasSize && !box.size.isEmpty
        ? box.localToGlobal(Offset.zero) & box.size
        : const Rect.fromLTWH(0, 0, 1, 1);
    try {
      await SharePlus.instance.share(
        ShareParams(uri: link, sharePositionOrigin: origin),
      );
    } catch (_) {
      if (context.mounted) notice(context, 'Could not open the share sheet.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
      children: [
        Text('Settings', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 26),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.info_outline_rounded),
                title: const Text('Current version'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => unawaited(showAppVersion(context)),
              ),
              Builder(
                builder: (context) => ListTile(
                  leading: const Icon(Icons.ios_share_rounded),
                  title: const Text('Share'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => unawaited(_share(context)),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.star_outline_rounded),
                title: const Text('Rate App'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => unawaited(rateApp(context)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.menu_book_outlined),
                title: const Text('Tutorial'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => unawaited(push<void>(context, const Tutorial())),
              ),
              ListTile(
                leading: const Icon(Icons.assignment_outlined),
                title: const Text('Support Form'),
                trailing: const Icon(Icons.open_in_new_rounded),
                onTap: () => unawaited(_openSupportForm(context)),
              ),
              ListTile(
                leading: const Icon(Icons.support_agent_rounded),
                title: const Text('Write to support'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => openSupport(context),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.system_update_alt_rounded),
                title: const Text('App update'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => unawaited(checkAppUpdate(context)),
              ),
              ListTile(
                leading: const Icon(Icons.description_outlined),
                title: const Text('Terms of Use'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => openTerms(context),
              ),
              ListTile(
                leading: const Icon(Icons.shield_outlined),
                title: const Text('Privacy Policy'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => openPrivacy(context),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

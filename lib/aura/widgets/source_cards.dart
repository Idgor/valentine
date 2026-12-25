import 'package:flutter/material.dart';

import '../../core/ui.dart';
import '../aura_navigation.dart';
import '../camera/camera_page.dart';

class SourceCards extends StatelessWidget {
  const SourceCards({
    super.key,
    required this.navigation,
    required this.link,
    required this.loading,
    required this.onSubmit,
  });

  final AuraNavigation navigation;
  final TextEditingController link;
  final bool loading;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      sliver: SliverList.list(
        children: [
          _SourceCard(
            title: 'Ambilight effect',
            artwork: 'assets/first_light/aura_camera.png',
            tint: mint,
            children: [
              const Text(
                'Match your lights to the colors on your TV or monitor.',
                style: TextStyle(color: muted, height: 1.4),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () async {
                  if (navigation.select(context) == null) return;
                  await push<void>(context, const CameraPage());
                },
                icon: const Icon(Icons.videocam_outlined),
                label: const Text('Open camera'),
              ),
            ],
          ),
          _SourceCard(
            title: 'Sync lights with video',
            artwork: 'assets/first_light/aura_video.png',
            tint: const Color(0xffff787d),
            children: [
              TextField(
                controller: link,
                keyboardType: TextInputType.url,
                textInputAction: TextInputAction.go,
                autocorrect: false,
                decoration: const InputDecoration(
                  hintText: 'Paste a video link',
                  prefixIcon: Icon(Icons.link_rounded),
                ),
                onSubmitted: (_) => onSubmit(),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: loading ? null : onSubmit,
                child: const Text('Synchronize'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SourceCard extends StatelessWidget {
  const _SourceCard({
    required this.title,
    required this.artwork,
    required this.tint,
    required this.children,
  });
  final String title;
  final String artwork;
  final Color tint;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    margin: const EdgeInsets.only(bottom: 16),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(22),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color.alphaBlend(tint.withValues(alpha: .12), panel), panel],
        stops: const [0, .7],
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.asset(
                artwork,
                width: 64,
                height: 64,
                fit: BoxFit.cover,
                cacheWidth: 192,
                excludeFromSemantics: true,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(child: Heading(title)),
          ],
        ),
        const SizedBox(height: 12),
        ...children,
      ],
    ),
  );
}

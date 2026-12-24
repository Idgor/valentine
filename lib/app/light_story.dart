import 'package:flutter/material.dart';
import '../core/theme.dart';

/// The same scene masters are framed by the actual window, not the device type.
abstract final class LedArt {
  static const room = 'assets/first_light/room.png';
  static const rhythm = 'assets/first_light/rhythm.png';
  static const spectrum = 'assets/first_light/spectrum.png';

  static String frame(String master, Size viewport) {
    final ratio = viewport.aspectRatio;
    final profile = switch (ratio) {
      >= 1 => 'wide',
      >= .65 => 'pad',
      >= .51 => 'se',
      _ => 'phone',
    };
    return master.replaceFirst('.png', '_$profile.png');
  }
}

/// One edge-to-edge image fades into a consistent surface behind the controls.
class LightStory extends StatelessWidget {
  const LightStory({
    super.key,
    required this.art,
    required this.footer,
    this.overlay,
  });
  final String art;
  final Widget footer;
  final Widget? overlay;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: canvas,
    body: LayoutBuilder(
      builder: (context, box) {
        final sideways = box.maxHeight < 540 && box.maxWidth > box.maxHeight;
        final scene = Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (sideways)
                Image.asset(art, fit: BoxFit.cover, excludeFromSemantics: true),
              if (art == LedArt.spectrum)
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x880B0D14), Colors.transparent],
                      stops: [.18, .65],
                    ),
                  ),
                ),
              if (sideways)
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0x000B0D14), canvas],
                      stops: [.65, 1],
                    ),
                  ),
                ),
              if (overlay case final content?)
                SafeArea(bottom: sideways, right: !sideways, child: content),
            ],
          ),
        );
        final controls = SafeArea(
          left: !sideways,
          top: sideways,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 375),
              child: footer,
            ),
          ),
        );
        if (sideways) {
          final right = MediaQuery.paddingOf(context).right;
          return Row(
            children: [
              scene,
              SizedBox(
                width: (box.maxWidth * .52).clamp(350.0, 403.0) + right,
                child: Center(child: controls),
              ),
            ],
          );
        }
        return Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              LedArt.frame(art, box.biggest),
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
              excludeFromSemantics: true,
            ),
            Column(children: [scene, controls]),
          ],
        );
      },
    ),
  );
}

class StoryCloud extends StatelessWidget {
  const StoryCloud(this.label, {super.key});
  final String label;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const ShapeDecoration(
      color: panel,
      shape: StadiumBorder(side: BorderSide(color: Colors.white10)),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Text(label, style: storyDetail),
      ),
    ),
  );
}

class StoryHeading extends StatelessWidget {
  const StoryHeading(this.title, {super.key});
  final String title;

  @override
  Widget build(BuildContext context) {
    final split = title.indexOf('\n');
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: split < 0 ? title : title.substring(0, split)),
          if (split >= 0)
            TextSpan(
              text: title.substring(split),
              style: const TextStyle(color: accent),
            ),
        ],
      ),
      textAlign: TextAlign.center,
      style: const TextStyle(
        fontSize: 26,
        height: 32 / 26,
        letterSpacing: -.4,
        fontWeight: FontWeight.w800,
        color: Colors.white,
      ),
    );
  }
}

const storyDetail = TextStyle(
  fontSize: 15,
  height: 20 / 15,
  letterSpacing: -.4,
  color: Color(0xFFDBDCEA),
);

class StoryFooter extends StatelessWidget {
  const StoryFooter({
    super.key,
    required this.step,
    required this.stepCount,
    required this.title,
    required this.description,
    required this.pill,
    required this.action,
    required this.links,
  });
  final int step;
  final int stepCount;
  final Widget title, description, pill, action, links;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SizedBox(
        height: 26,
        child: Semantics(
          label: 'Step ${step + 1} of $stepCount',
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(
              stepCount,
              (i) => Container(
                margin: const EdgeInsets.symmetric(horizontal: 3),
                height: 6,
                width: i == step ? 22 : 6,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  color: i == step ? accent : Colors.white30,
                ),
              ),
            ),
          ),
        ),
      ),
      const SizedBox(height: 8),
      ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 64),
        child: Center(child: title),
      ),
      const SizedBox(height: 12),
      ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 40),
        child: Center(child: description),
      ),
      const SizedBox(height: 8),
      ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: pill,
      ),
      const SizedBox(height: 6),
      action,
      links,
    ],
  );
}

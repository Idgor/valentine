import 'dart:async';
import 'dart:developer' as developer;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../core/continue_border.dart';
import '../core/storage.dart';
import '../core/ui.dart';
import '../modes/catalog/presets.dart';
import '../modes/editor/mode_cover.dart';
import '../settings/documents.dart';
import 'light_story.dart';

class FirstLight extends StatefulWidget {
  const FirstLight({super.key, required this.onDone});
  static const completedKey = 'led.firstLight.completed';
  final VoidCallback onDone;

  @override
  State<FirstLight> createState() => _FirstLightState();
}

class _FirstLightState extends State<FirstLight> {
  static const _steps = [
    (
      image: LedArt.room,
      title: 'Control Color\nAnd Brightness',
      copy: 'Pick a color and dim one light\nor a whole room at once',
      hint: 'Control multiple lights as a group',
    ),
    (
      image: LedArt.rhythm,
      title: 'Sync Lights\nWith Music',
      copy:
          'Play a song or use the microphone\nto make lights pulse to the beat',
      hint: 'Choose colors for your music',
    ),
    (
      image: LedArt.spectrum,
      title: 'Explore\nLighting Modes',
      copy: 'Choose a lighting effect and set\nhow fast the colors change',
      hint: 'Swipe to preview lighting modes',
    ),
  ];
  int _step = 0;
  bool _busy = false;

  Future<bool> _save() async {
    final prefs = context.read<Storage>().prefs;
    try {
      if (await prefs.setBool(FirstLight.completedKey, true)) return true;
    } catch (error, stack) {
      developer.log(
        'Could not save first launch',
        error: error,
        stackTrace: stack,
      );
    }
    if (mounted) {
      notice(context, 'Could not save your progress. Please try again.');
    }
    return false;
  }

  Future<void> _advance(int current) async {
    if (_busy || _step != current) return;
    if (current < _steps.length - 1) {
      setState(() => _step++);
      return;
    }
    setState(() => _busy = true);
    final saved = await _save();
    if (!mounted) return;
    if (saved) {
      widget.onDone();
    } else {
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = _step;
    final page = _steps[current];
    return LightStory(
      art: page.image,
      overlay: page.image == LedArt.spectrum ? const _ModePreview() : null,
      footer: StoryFooter(
        step: current,
        stepCount: _steps.length,
        title: StoryHeading(page.title),
        description: Text(
          page.copy,
          textAlign: TextAlign.center,
          style: storyDetail,
        ),
        pill: StoryCloud(page.hint),
        action: _ContinueButton(onTap: _busy ? null : () => _advance(current)),
        links: _DocumentLinks(enabled: !_busy),
      ),
    );
  }
}

Future<void> _tapFeedback() async {
  try {
    await HapticFeedback.lightImpact();
  } on MissingPluginException {
    return;
  } on PlatformException catch (error, stack) {
    developer.log('Haptics unavailable', error: error, stackTrace: stack);
  }
}

class _ContinueButton extends StatelessWidget {
  const _ContinueButton({required this.onTap});
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final advance = onTap;
    return LedContinueBorder(
      enabled: advance != null,
      child: FilledButton(
        style: FilledButton.styleFrom(
          enableFeedback: false,
          minimumSize: const Size(0, 56),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          shape: const StadiumBorder(),
          backgroundColor: canvas,
          foregroundColor: accent,
          disabledBackgroundColor: canvas,
          disabledForegroundColor: muted,
          textStyle: const TextStyle(
            height: 22 / 17,
            letterSpacing: -.4,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        onPressed: advance == null
            ? null
            : () {
                unawaited(_tapFeedback());
                advance();
              },
        child: const Text('Continue'),
      ),
    );
  }
}

class _DocumentLinks extends StatelessWidget {
  const _DocumentLinks({required this.enabled});
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final style = TextButton.styleFrom(
      minimumSize: const Size(48, 44),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      foregroundColor: const Color(0xFFB6B8CD),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      textStyle: const TextStyle(
        fontSize: 13,
        height: 18 / 13,
        letterSpacing: -.4,
      ),
    );
    return Wrap(
      alignment: WrapAlignment.center,
      children: [
        TextButton(
          style: style,
          onPressed: enabled ? () => openTerms(context) : null,
          child: const Text('Terms of Use'),
        ),
        TextButton(
          style: style,
          onPressed: enabled ? () => openPrivacy(context) : null,
          child: const Text('Privacy Policy'),
        ),
      ],
    );
  }
}

class _ModePreview extends StatefulWidget {
  const _ModePreview();

  @override
  State<_ModePreview> createState() => _ModePreviewState();
}

class _ModePreviewState extends State<_ModePreview> {
  static final _modes = presets
      .where(
        (mode) => const {'glow11', 'glow14', 'transition9'}.contains(mode.id),
      )
      .toList(growable: false);
  final _pages = PageController(initialPage: 1, viewportFraction: .68);

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 480),
      child: AspectRatio(
        aspectRatio: 1.45,
        child: PageView.builder(
          controller: _pages,
          allowImplicitScrolling: true,
          itemCount: _modes.length,
          itemBuilder: (context, index) {
            final mode = _modes[index];
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ModeCover(asset: mode.asset, colors: mode.colors),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Colors.transparent, Color(0xF5080910)],
                          stops: [.4, 1],
                        ),
                      ),
                    ),
                    Positioned(
                      left: 16,
                      right: 16,
                      bottom: 16,
                      child: Text(
                        mode.name,
                        style: storyDetail.copyWith(
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    ),
  );
}

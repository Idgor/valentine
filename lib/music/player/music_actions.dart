import 'dart:async';

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart'
    show openAppSettings;

import '../../core/ui.dart';
import '../../modes/modes.dart';
import '../library/track.dart';
import '../sync/color_settings.dart';
import '../sync/reaction.dart';
import 'playback.dart';

class MusicActions {
  MusicActions(this.session, this._notify);

  final Playback session;
  final VoidCallback _notify;
  bool _working = false;

  Future<void> editColors(BuildContext context) => push<void>(
    context,
    ColorSettings(
      session.colors,
      (palette, effect) => saveColors(palette: palette, effect: effect),
    ),
  );

  void saveColors({Reaction? choice, List<Color>? palette, LightMode? effect}) {
    session.colors.save(choice: choice, palette: palette, effect: effect);
    if (session.colors.needsColors && session.playing) session.pause();
    _notify();
  }

  Future<bool> run(
    BuildContext context,
    String label,
    Future<void> Function() action,
  ) async {
    if (_working || session.busy) return false;
    _working = true;
    final navigator = Navigator.of(context);
    final route = DialogRoute<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: AlertDialog(
          content: Row(
            children: [
              const CircularProgressIndicator(),
              const SizedBox(width: 20),
              Expanded(child: Text(label)),
            ],
          ),
        ),
      ),
    );
    unawaited(navigator.push(route));
    try {
      await action();
      return true;
    } catch (error) {
      if (context.mounted) {
        notice(
          context,
          error is FormatException
              ? error.message
              : 'Unable to process this audio. Check the file and try again.',
        );
      }
      return false;
    } finally {
      if (route.isActive) navigator.removeRoute(route);
      _working = false;
      _notify();
    }
  }

  Future<void> importFile(BuildContext context) async {
    await run(context, 'Adding music…', session.library.addFile);
  }

  Future<bool> delete(BuildContext context, Track track) async {
    final accepted = await confirm(
      context,
      'Remove from Your music?',
      'Only the local copy of “${track.title}” will be deleted.',
    );
    if (!accepted || !context.mounted) return false;
    return run(context, 'Removing track…', () async {
      if (session.track == track) await session.close();
      await session.library.remove(track);
    });
  }

  Future<bool> permission(BuildContext context) async {
    try {
      if (await session.mic.allowed()) return true;
      if (!context.mounted) return false;
      final open = await confirm(
        context,
        'Microphone access needed',
        'Allow microphone access in Settings to sync lights with nearby sound.',
        action: 'Settings',
      );
      if (open) await openAppSettings();
    } catch (_) {
      if (context.mounted) {
        notice(context, 'Could not access the microphone. Try again.');
      }
    }
    return false;
  }

  Future<void> toggle(BuildContext context) async {
    if (session.playing) return session.pause();
    final track = session.track;
    if (track == null || session.busy) return;
    if (session.colors.needsColors) {
      final accepted = await confirm(
        context,
        'Choose at least two colors',
        'Add colors or select a mode before starting color sync.',
        action: 'Add colors',
      );
      if (!accepted || !context.mounted) return;
      await editColors(context);
      if (!context.mounted || session.colors.needsColors) return;
    }
    if (session.isMic && !await permission(context)) return;
    if (context.mounted && session.track == track) await session.start();
  }
}

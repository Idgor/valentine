import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/storage.dart';
import '../core/ui.dart';
import '../lights/lights.dart';
import '../modes/modes.dart';
import 'library/music_library.dart';
import 'library/track.dart';
import 'player/music_actions.dart';
import 'player/playback.dart';
import 'player/player_page.dart';
import 'sync/reaction.dart';

class Music extends ChangeNotifier {
  Music(Storage storage, Lights lights, Modes modes)
    : _session = Playback(
        MusicLibrary(storage),
        lights,
        MusicColors.load(storage, modes),
      ) {
    _session.addListener(notifyListeners);
  }

  final Playback _session;
  MusicLibrary get _library => _session.library;
  late final _actions = MusicActions(_session, notifyListeners);

  String? titleFor(String? trackId) => _library.find(trackId)?.title;
  void pause() => _session.pause();

  Future<void> openGroup(
    BuildContext context,
    String trackId, {
    required bool hasPalette,
  }) async {
    final track = _library.find(trackId);
    if (track == null) {
      notice(context, 'This track is no longer in your library.');
      return;
    }
    final group = _session.lights.activeGroupId;
    if (group == null) {
      notice(context, 'Activate the group first.');
      return;
    }
    final current = group == _session.group && track == _session.track;
    if (!hasPalette && !current) {
      final accept = await confirm(
        context,
        'Set colors for this group?',
        'Choose temporary colors to sync all lights with the music. Your saved group will not change.',
        action: 'Set colors',
      );
      if (!accept || !context.mounted) return;
    }
    await openTrack(
      context,
      track,
      group: group,
      hasPalette: hasPalette,
      editColors: !current && !hasPalette,
    );
  }

  @override
  void dispose() {
    _session.removeListener(notifyListeners);
    _session.dispose();
    super.dispose();
  }
}

extension MusicNavigation on Music {
  Playback get session => _session;
  MusicActions get actions => _actions;

  Future<void> openTrack(
    BuildContext context,
    Track track, {
    String? group,
    bool hasPalette = false,
    bool editColors = false,
  }) async {
    if (track != _session.track || group != _session.group) {
      final ready = await actions.run(context, 'Preparing audio…', () async {
        await _session.load(track, groupId: group, hasPalette: hasPalette);
      });
      if (!ready || !context.mounted) return;
    }
    await showPlayer(context, editColors: editColors);
  }

  Future<void> showPlayer(BuildContext context, {bool editColors = false}) =>
      push<void>(
        context,
        Consumer<Music>(
          builder: (_, music, _) =>
              PlayerPage(music.actions, editColors: editColors),
        ),
      );
}

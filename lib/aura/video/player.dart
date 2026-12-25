import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:video_player/video_player.dart';

import '../../core/ui.dart';
import '../../lights/lights.dart';
import '../library/video.dart';
import '../library/video_library.dart';
import '../sync/frame_region.dart';
import '../widgets/selection_view.dart';
import '../widgets/sync_controls.dart';
import 'playback.dart';
import 'playback_controls.dart';

class AuraPlayer extends StatefulWidget {
  const AuraPlayer(this.library, this.video, {super.key});
  final VideoLibrary library;
  final AuraVideo video;
  @override
  State<AuraPlayer> createState() => _AuraPlayerState();
}

class _AuraPlayerState extends State<AuraPlayer> {
  late final Playback _session;
  double? _drag;

  @override
  void initState() {
    super.initState();
    _session = Playback(
      widget.library,
      widget.video,
      context.read<Lights>(),
      () => mounted && ModalRoute.of(context)?.isActive == true,
    );
    scheduleMicrotask(() {
      if (mounted) unawaited(_session.load());
    });
  }

  void _open(int delta) {
    if (!mounted || _session.loading) return;
    if (ModalRoute.of(context)?.isCurrent != true) return;
    _drag = null;
    unawaited(_session.load(delta));
  }

  @override
  void dispose() {
    _session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_session, widget.library]),
    builder: (context, _) => Scaffold(
      appBar: AppBar(
        title: Text(
          _session.video.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
          child: _content(),
        ),
      ),
    ),
  );

  Widget _content() {
    if (_session.error case final message?) {
      return Center(
        child: InfoPanel(
          'Video unavailable',
          message,
          Icons.error_outline_rounded,
          action: Wrap(
            children: [
              TextButton(onPressed: () => _open(0), child: const Text('Retry')),
              if (_session.canSkip)
                TextButton(
                  onPressed: () => _open(1),
                  child: const Text('Next video'),
                ),
            ],
          ),
        ),
      );
    }
    final player = _session.player;
    if (_session.loading || player == null || !player.value.isInitialized) {
      final progress = _session.video.progress;
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(value: progress == 0 ? null : progress),
            const SizedBox(height: 18),
            Text(
              progress == null
                  ? 'Opening video…'
                  : 'Processing video • ${(progress * 100).round()}%',
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
          ],
        ),
      );
    }
    final state = player.value;
    return Column(
      children: [
        Expanded(
          child: SelectionView(
            ratio: state.aspectRatio,
            area: _session.area,
            onChanged: _session.select,
            child: VideoPlayer(player),
          ),
        ),
        PlaybackControls(
          session: _session,
          state: state,
          drag: _drag,
          onDrag: (v) => setState(() => _drag = v),
          onOpen: _open,
        ),
        SyncControls(
          sync: _session.sync,
          reset: () => _session.select(fullFrame),
          onStart: _session.start,
          select: () async {
            if (state.isPlaying) await _session.toggle();
            if (mounted) await openDevices(context);
          },
        ),
      ],
    );
  }
}

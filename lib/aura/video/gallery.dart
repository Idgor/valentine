import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/ui.dart';
import '../aura_navigation.dart';
import '../library/video.dart';
import '../library/video_library.dart';
import 'player.dart';
import 'video_tile.dart';

class VideoGallery extends StatefulWidget {
  const VideoGallery(this.library, {required this.navigation, super.key});
  final VideoLibrary library;
  final AuraNavigation navigation;
  @override
  State<VideoGallery> createState() => _VideoGalleryState();
}

class _VideoGalleryState extends State<VideoGallery> {
  VideoLibrary get library => widget.library;
  bool _picking = false;
  bool _failed = false;

  Future<void> _add() async {
    if (_picking) return;
    if (library.full) {
      notice(context, 'Please wait for a video to finish processing.');
      return;
    }
    final selection = widget.navigation.select(context);
    if (selection == null) return;
    setState(() => _picking = true);
    try {
      final file = await ImagePicker().pickVideo(source: ImageSource.gallery);
      if (file == null || !mounted) return;
      final video = await library.import(File(file.path), file.name);
      _failed = false;
      if (video == null || !mounted) return;
      unawaited(library.prepare(video));
    } catch (_) {
      _failed = true;
      if (mounted && widget.navigation.isCurrent(context, selection)) {
        notice(
          context,
          'Video import failed. Check permissions and free space.',
        );
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _open(AuraVideo item) async {
    if (!mounted || item.deleting || !library.videos.contains(item)) return;
    if (widget.navigation.select(context) == null) return;
    if (!item.ready) {
      unawaited(library.prepare(item));
      return;
    }
    await push<void>(context, AuraPlayer(library, item));
  }

  Future<void> _delete(AuraVideo item) async {
    if (await confirm(
      context,
      'Delete video?',
      'The saved video and its color data will be removed.',
    )) {
      final deleted = await library.remove(item);
      if (!deleted && mounted) {
        notice(context, 'Could not delete this video. Please retry.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: library,
      builder: (context, _) => SliverPadding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 40),
        sliver: SliverMainAxisGroup(
          slivers: [
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Heading('Sync light with your videos'),
                  const SizedBox(height: 8),
                  const Text(
                    'Process up to 5 videos at once. Touch and hold a video to delete it.',
                    style: TextStyle(color: muted, height: 1.4),
                  ),
                  const SizedBox(height: 14),
                  if (library.loading || _picking)
                    const LinearProgressIndicator()
                  else if (library.error case final error?)
                    TextButton(
                      onPressed: library.restore,
                      child: Text('$error Retry'),
                    )
                  else
                    FilledButton.tonalIcon(
                      onPressed: _add,
                      icon: const Icon(Icons.add),
                      label: Text(_failed ? 'Retry adding video' : 'Add video'),
                    ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
            SliverGrid.builder(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 240,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.28,
              ),
              itemCount: library.videos.length,
              itemBuilder: (context, index) {
                final item = library.videos[index];
                return VideoTile(
                  video: item,
                  onTap: () => _open(item),
                  onDelete: () => _delete(item),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

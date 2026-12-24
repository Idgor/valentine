import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/storage.dart';
import '../core/ui.dart';
import '../core/youtube.dart';
import 'aura_navigation.dart';
import 'library/video_library.dart';
import 'video/gallery.dart';
import 'video/player.dart';
import 'widgets/source_cards.dart';

class AuraTab extends StatefulWidget {
  const AuraTab({super.key});
  @override
  State<AuraTab> createState() => _AuraTabState();
}

class _AuraTabState extends State<AuraTab> {
  late final _library = VideoLibrary(context.read<Storage>());
  final _navigation = AuraNavigation();
  final _link = TextEditingController();
  bool _loading = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The shell keeps inactive tabs mounted, even during a download.
    if (!Visibility.of(context)) _navigation.cancelPending();
  }

  @override
  void dispose() {
    _link.dispose();
    _library.dispose();
    super.dispose();
  }

  Future<void> _youtube() async {
    FocusScope.of(context).unfocus();
    if (_loading) return;
    final link = _link.text.trim();
    if (link.isEmpty) {
      notice(context, 'Enter a video link.');
      return;
    }
    if (_library.full) {
      notice(context, 'Please wait for a video to finish processing.');
      return;
    }
    final selection = _navigation.select(context);
    if (selection == null) return;
    setState(() => _loading = true);
    File? file;
    try {
      final download = await downloadYoutube(context, link, audioOnly: false);
      if (download == null) return;
      file = download.file;
      if (!mounted || !_navigation.isCurrent(context, selection)) return;
      final video = await _library.youtube(file, download.title);
      if (!mounted || !_navigation.isCurrent(context, selection)) {
        await _library.remove(video);
        return;
      }
      file = null;
      await push<void>(context, AuraPlayer(_library, video));
    } catch (_) {
      if (mounted && _navigation.isCurrent(context, selection)) {
        notice(context, 'Could not open video. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
      if (file != null && await file.exists()) {
        try {
          await file.delete();
        } on FileSystemException {
          // The downloader stores its output in the system temporary folder.
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) => CustomScrollView(
    slivers: [
      SourceCards(
        navigation: _navigation,
        link: _link,
        loading: _loading,
        onSubmit: _youtube,
      ),
      VideoGallery(_library, navigation: _navigation),
    ],
  );
}

import 'package:flutter/material.dart';
import 'youtube_download.dart';

Future<YoutubeFile?> downloadYoutube(
  BuildContext context,
  String link, {
  required bool audioOnly,
}) async {
  final url = link.trim();
  if (url.isEmpty) return null;
  return showDialog<YoutubeFile>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _Progress(url, audioOnly),
  );
}

class _Progress extends StatefulWidget {
  const _Progress(this.link, this.audioOnly);
  final String link;
  final bool audioOnly;
  @override
  State<_Progress> createState() => _ProgressState();
}

class _ProgressState extends State<_Progress> {
  late YoutubeDownload task;
  String? error;
  double? progress;

  @override
  void initState() {
    super.initState();
    start();
  }

  Future<void> start() async {
    task = YoutubeDownload();
    setState(() {
      error = null;
      progress = null;
    });
    try {
      final media = await task.fetch(widget.link, widget.audioOnly, (value) {
        if (mounted) setState(() => progress = value);
      });
      if (mounted && ModalRoute.of(context)!.isCurrent) {
        Navigator.pop(context, media);
      } else {
        await media.file.delete();
      }
    } catch (e) {
      task.cancel();
      if (mounted) {
        setState(
          () => error = e is VideoLinkException
              ? e.message
              : 'Check your connection or try a different link.',
        );
      }
    }
  }

  @override
  void dispose() {
    task.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(error == null ? 'Loading video' : 'Could not load video'),
    content: error == null
        ? LinearProgressIndicator(value: progress)
        : Text(error!),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      if (error != null)
        TextButton(onPressed: start, child: const Text('Try again')),
    ],
  );
}

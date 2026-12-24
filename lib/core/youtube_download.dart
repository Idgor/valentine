import 'dart:async';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

class YoutubeFile {
  const YoutubeFile(this.title, this.file);
  final String title;
  final File file;
}

/// A validation message safe to show instead of raw provider errors.
final class VideoLinkException implements Exception {
  const VideoLinkException(this.message);
  final String message;
}

class YoutubeDownload {
  static const _muxer = MethodChannel('led/muxer');
  static const timeout = Duration(seconds: 30);
  final _yt = YoutubeExplode();
  bool _cancelled = false;
  String? _joining;

  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    _yt.close();
    if (_joining case final id?) _muxer.invokeMethod<void>('cancel', id);
  }

  void _check() {
    if (_cancelled) throw const HttpException('Cancelled');
  }

  List<StreamInfo> _select(StreamManifest manifest, bool audioOnly) {
    final audio = manifest.audioOnly.where(
      (s) => s.container == StreamContainer.mp4,
    );
    if (audioOnly && audio.isNotEmpty) return [audio.withHighestBitrate()];
    final combined = manifest.muxed.where(
      (s) => s.container == StreamContainer.mp4,
    );
    if (combined.isNotEmpty) return [combined.withHighestBitrate()];
    final video = manifest.videoOnly.where(
      (s) =>
          s.container == StreamContainer.mp4 &&
          s.videoCodec.startsWith('avc1') &&
          s.videoResolution.height <= 1080,
    );
    if (!audioOnly && video.isNotEmpty && audio.isNotEmpty) {
      return [video.bestQuality, audio.withHighestBitrate()];
    }
    throw const VideoLinkException(
      'No compatible stream available. Try a different video.',
    );
  }

  Future<YoutubeFile> fetch(
    String link,
    bool audioOnly,
    void Function(double) progress,
  ) async {
    final id = VideoId.parseVideoId(link.split('?si=').first);
    if (id == null) {
      throw const VideoLinkException('Enter a supported video link.');
    }
    final video = await _yt.videos.get(id).timeout(timeout);
    if (video.isLive || video.duration == null) {
      throw const VideoLinkException('Please choose a recorded video.');
    }
    if (audioOnly && video.duration! > const Duration(minutes: 7)) {
      throw const VideoLinkException(
        'This video is too long. Choose a video up to 7 minutes.',
      );
    }
    final api = _yt.videos.streamsClient;
    final manifest = await api.getManifest(id).timeout(timeout);
    _check();
    final streams = _select(manifest, audioOnly);
    final total = streams.fold<int>(
      0,
      (bytes, track) => bytes + track.size.totalBytes,
    );
    final temp = await getTemporaryDirectory();
    final extension = streams.first is AudioOnlyStreamInfo ? 'm4a' : 'mp4';
    final file = File(
      '${temp.path}/youtube-${DateTime.now().microsecondsSinceEpoch}.$extension',
    );
    final tracks = <File>[];
    var received = 0;
    try {
      for (final stream in streams) {
        _check();
        final part = streams.length == 1
            ? file
            : File('${file.path}.${tracks.isEmpty ? 'mp4' : 'm4a'}');
        if (part != file) tracks.add(part);
        final sink = part.openWrite();
        try {
          await sink.addStream(
            api.get(stream).timeout(timeout).map((chunk) {
              _check();
              received += chunk.length;
              if (total > 0) progress((received / total).clamp(0, 1));
              return chunk;
            }),
          );
        } finally {
          await sink.close();
        }
      }
      _check();
      if (received == 0) throw const HttpException('Download interrupted');
      if (tracks.isNotEmpty) {
        _joining = file.path;
        await _muxer.invokeMethod<void>('join', {
          'video': tracks.first.path,
          'audio': tracks.last.path,
          'output': file.path,
        });
        _check();
      }
      return YoutubeFile(video.title, file);
    } catch (_) {
      if (await file.exists()) await file.delete();
      rethrow;
    } finally {
      _joining = null;
      for (final part in tracks) {
        if (await part.exists()) await part.delete();
      }
      cancel();
    }
  }
}

import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:path/path.dart' as p;

import '../../core/storage.dart';
import '../sync/rhythm.dart';
import 'track.dart';

class MusicLibrary {
  static const _key = 'music.library';
  static const _audio = XTypeGroup(
    label: 'Music',
    extensions: ['mp3', 'm4a', 'aac'],
    uniformTypeIdentifiers: [
      'public.mp3',
      'com.apple.m4a-audio',
      'public.aac-audio',
      'public.audio',
    ],
  );
  final Storage storage;
  late List<Track> tracks = storage.readList(_key, _decode);
  MusicLibrary(this.storage);

  Track _decode(Map<String, dynamic> json) {
    final id = json['id'] as String;
    final path = json['path'] as String;
    if (!RegExp(r'^local-[\w-]+$').hasMatch(id) ||
        !_audio.extensions!.any((ext) => path == 'music/$id.$ext')) {
      throw const FormatException('Invalid library entry');
    }
    return Track.local(id, json['title'] as String, path);
  }

  Track? find(String? id) =>
      tracks.followedBy(Track.collection).where((t) => t.id == id).firstOrNull;

  List<Track> queue(Track? track) {
    final list = switch (track?.source) {
      Source.collection => Track.collection,
      Source.local => tracks,
      _ => const <Track>[],
    };
    return list.toList();
  }

  Future<void> _save(List<Track> next) async {
    await storage.writeList(_key, [
      for (final t in next) {'id': t.id, 'title': t.title, 'path': t.path},
    ]);
    tracks = next;
  }

  File _cache(Track track) {
    final key = track.source == Source.collection
        ? 'afterlight-${track.title}'
        : track.id;
    return storage.file('music/$key.rms1');
  }

  String location(Track track) =>
      track.local ? storage.file(track.path!).path : track.path!;

  Future<Timeline> prepare(Track track) {
    return Timeline.load(
      track.source == Source.collection
          ? {'asset': Uri(path: Uri.encodeFull(track.asset)).path}
          : {'file': location(track)},
      cache: track.source == Source.youtube ? null : _cache(track),
    );
  }

  Future<Track?> addFile() async {
    final input = await openFile(acceptedTypeGroups: [_audio]);
    if (input == null) return null;
    final ext = p.extension(input.name).toLowerCase();
    if (!_audio.extensions!.any((e) => ext == '.$e')) {
      throw const FormatException('Choose an MP3, M4A or AAC file.');
    }
    final id = 'local-${storage.newId()}';
    final track = Track.local(
      id,
      p.basenameWithoutExtension(input.name),
      'music/$id$ext',
    );
    final target = File(location(track));
    await target.parent.create(recursive: true);
    try {
      await File(input.path).copy(target.path);
      await prepare(track);
      await _save([track, ...tracks]);
      return track;
    } catch (_) {
      await _removeFiles(track);
      rethrow;
    }
  }

  Future<void> remove(Track track) async {
    if (!track.local || !tracks.contains(track)) return;
    await _save(tracks.where((t) => t != track).toList());
    await _removeFiles(track);
  }

  Future<void> _removeFiles(Track track) async {
    await discard(File(location(track)));
    await discard(_cache(track));
  }
}

Future<void> discard(File file) async {
  try {
    if (await file.exists()) await file.delete();
  } on FileSystemException {
    // The file may already have been purged from temporary storage.
  }
}

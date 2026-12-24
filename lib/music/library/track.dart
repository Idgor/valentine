enum Source { collection, local, youtube, mic }

class Track {
  final String id;
  final String title;
  final String artist;
  final Source source;
  final String? path;
  final String? image;

  const Track._(
    this.id,
    this.title,
    this.artist,
    this.source, {
    this.path,
    this.image,
  });

  const Track.song(String id, String title, {required int cover})
    : this._(
        id,
        title,
        'LED Remote',
        Source.collection,
        image: 'assets/music/images/img_$cover.png',
      );

  const Track.local(String id, String title, String path)
    : this._(id, title, 'Your music', Source.local, path: path);

  const Track.youtube(String title, String file)
    : this._('youtube', title, 'Video audio', Source.youtube, path: file);

  static const mic = Track._('mic', 'Sync with mic', 'Microphone', Source.mic);
  bool get local => source == Source.local;
  String get asset => 'assets/music/source/$title.mp3';

  static const collection = [
    Track.song('TR01', 'Magnet Bloom', cover: 0),
    Track.song('TR02', 'Slipstream Blue', cover: 1),
    Track.song('TR03', 'Tower of Bass', cover: 2),
    Track.song('TR04', 'Velvet Revolutions', cover: 3),
    Track.song('TR05', 'Filament', cover: 4),
    Track.song('TR06', 'Stereo Storm', cover: 5),
    Track.song('TR07', 'Left Meets Right', cover: 7),
    Track.song('TR08', 'Copper Room', cover: 8),
    Track.song('TR09', 'Heartbeat in Gold', cover: 9),
    Track.song('TR10', 'Crosswired', cover: 10),
    Track.song('TR11', 'Tape Sunrise', cover: 11),
    Track.song('TR12', 'Feather Current', cover: 12),
    Track.song('TR13', 'Redline Waltz', cover: 13),
    Track.song('TR14', 'Pocket Thunder', cover: 14),
    Track.song('TR15', 'Mirrorball Honey', cover: 15),
    Track.song('TR16', 'Twin Eclipses', cover: 16),
    Track.song('TR17', 'Quarter Turn', cover: 17),
    Track.song('TR18', 'Contour Lines', cover: 18),
    Track.song('TR19', 'Wake in Glass', cover: 20),
  ];
}

/// Just enough HLS master-playlist parsing to start playback quickly.
///
/// Handed a master playlist, libavformat (inside mpv) downloads every
/// variant's playlist and probes each one before showing a frame. On streams
/// with many variants that took 4–11 s. Opening only the variant the player
/// would pick anyway — or, when its audio is a separate rendition, a one-
/// variant master — measured 2.5–3.5× faster on the same streams.
class HlsVariant {
  const HlsVariant({
    required this.uri,
    required this.bandwidth,
    required this.infLine,
    this.audioGroup,
  });

  final Uri uri;

  /// Bits per second, from BANDWIDTH.
  final int bandwidth;

  /// The `#EXT-X-STREAM-INF` line, reused when writing a slim master.
  final String infLine;
  final String? audioGroup;
}

class HlsMaster {
  HlsMaster._(this.base, this.variants, this._audio);

  final Uri base;
  final List<HlsVariant> variants;

  /// `#EXT-X-MEDIA:TYPE=AUDIO` lines that carry their own URI, by group.
  final Map<String, List<String>> _audio;

  static final _attr = RegExp(r'([A-Z0-9-]+)=("[^"]*"|[^,]*)');

  static Map<String, String> _attributes(String line) {
    final colon = line.indexOf(':');
    final out = <String, String>{};
    if (colon < 0) return out;
    for (final m in _attr.allMatches(line.substring(colon + 1))) {
      var v = m.group(2)!;
      if (v.length >= 2 && v.startsWith('"') && v.endsWith('"')) {
        v = v.substring(1, v.length - 1);
      }
      out[m.group(1)!] = v;
    }
    return out;
  }

  /// Returns null for a media playlist (segments, no variants).
  static HlsMaster? parse(String text, Uri base) {
    if (!text.contains('#EXT-X-STREAM-INF')) return null;
    final lines = text.split(RegExp(r'\r?\n'));
    final variants = <HlsVariant>[];
    final audio = <String, List<String>>{};

    for (var i = 0; i < lines.length; i++) {
      final line = lines[i].trim();
      if (line.startsWith('#EXT-X-STREAM-INF')) {
        final a = _attributes(line);
        for (var j = i + 1; j < lines.length; j++) {
          final next = lines[j].trim();
          if (next.isEmpty || next.startsWith('#')) continue;
          variants.add(
            HlsVariant(
              uri: base.resolve(next),
              bandwidth: int.tryParse(a['BANDWIDTH'] ?? '') ?? 0,
              infLine: line,
              audioGroup: a['AUDIO'],
            ),
          );
          i = j;
          break;
        }
      } else if (line.startsWith('#EXT-X-MEDIA')) {
        final a = _attributes(line);
        if (a['TYPE'] == 'AUDIO' && a['URI'] != null && a['GROUP-ID'] != null) {
          // Absolute URI so the slim master works from a local file.
          final absolute = line.replaceFirst(
            RegExp(r'URI="[^"]*"'),
            'URI="${base.resolve(a['URI']!)}"',
          );
          (audio[a['GROUP-ID']!] ??= []).add(absolute);
        }
      }
    }
    if (variants.isEmpty) return null;
    return HlsMaster._(base, variants, audio);
  }

  /// The variant mpv picks by default (`hls-bitrate=max`): highest bandwidth.
  HlsVariant get best =>
      variants.reduce((a, b) => b.bandwidth > a.bandwidth ? b : a);

  /// The variant's separate audio rendition (the default one), if any.
  String? audioFor(HlsVariant v) {
    final group = _audio[v.audioGroup];
    if (group == null || group.isEmpty) return null;
    return group.firstWhere(
      (l) => l.contains('DEFAULT=YES'),
      orElse: () => group.first,
    );
  }

  /// A master playlist with only [v] and its audio rendition.
  String slimFor(HlsVariant v) {
    final audio = audioFor(v);
    return ['#EXTM3U', ?audio, v.infLine, v.uri.toString(), ''].join('\n');
  }
}

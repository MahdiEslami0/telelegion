import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:telelegion/models/channel.dart';
import 'package:telelegion/services/hls_playlist.dart';
import 'package:telelegion/services/source_racer.dart';

const _master = '''
#EXTM3U
#EXT-X-MEDIA:TYPE=AUDIO,GROUP-ID="aac",NAME="ar",DEFAULT=NO,URI="audio/ar.m3u8"
#EXT-X-MEDIA:TYPE=AUDIO,GROUP-ID="aac",NAME="fa",DEFAULT=YES,URI="audio/fa.m3u8"
#EXT-X-STREAM-INF:BANDWIDTH=800000,RESOLUTION=640x360,AUDIO="aac"
low/index.m3u8
#EXT-X-I-FRAME-STREAM-INF:BANDWIDTH=90000,URI="iframe.m3u8"
#EXT-X-STREAM-INF:BANDWIDTH=2600000,RESOLUTION=1920x1080,AUDIO="aac"
https://cdn.example.com/hd/index.m3u8
#EXT-X-STREAM-INF:BANDWIDTH=1500000,RESOLUTION=1280x720,AUDIO="aac"
mid/index.m3u8
''';

const _muxed = '''
#EXTM3U
#EXT-X-STREAM-INF:BANDWIDTH=1515800,RESOLUTION=720x576
576p/index.m3u8
#EXT-X-STREAM-INF:BANDWIDTH=900000,RESOLUTION=480x360
360p/index.m3u8
''';

StreamSource _src(String id) =>
    StreamSource(url: 'https://$id.example/live.m3u8', label: id, region: 'x');

Channel _channel(List<StreamSource> sources) =>
    Channel(id: 'c', nameFa: 'c', nameEn: 'c', category: 'x', sources: sources);

SourceProbeResult _result(StreamSource s, {required bool ok}) =>
    SourceProbeResult(source: s, ok: ok, latencyMs: 1, playUrl: s.url);

void main() {
  final base = Uri.parse('https://edge.example.com/live/master.m3u8');

  group('HlsMaster', () {
    test('a media playlist is not a master', () {
      expect(HlsMaster.parse('#EXTM3U\n#EXTINF:6,\nseg1.ts\n', base), isNull);
    });

    test('picks the highest bandwidth, skipping I-frame playlists', () {
      final m = HlsMaster.parse(_master, base)!;
      expect(m.variants, hasLength(3));
      expect(m.best.bandwidth, 2600000);
      expect(m.best.uri.toString(), 'https://cdn.example.com/hd/index.m3u8');
      expect(
        m.variants.first.uri.toString(),
        'https://edge.example.com/live/low/index.m3u8',
      );
    });

    test('slim master keeps one variant and its default audio, absolute', () {
      final m = HlsMaster.parse(_master, base)!;
      final slim = m.slimFor(m.best);
      expect(slim, contains('https://cdn.example.com/hd/index.m3u8'));
      expect(slim, contains('https://edge.example.com/live/audio/fa.m3u8'));
      expect(slim, isNot(contains('audio/ar.m3u8')));
      expect(slim, isNot(contains('low/index.m3u8')));
      expect('#EXT-X-STREAM-INF'.allMatches(slim), hasLength(1));
    });

    test('muxed audio needs no slim master', () {
      final m = HlsMaster.parse(_muxed, base)!;
      expect(m.audioFor(m.best), isNull);
      expect(
        m.best.uri.toString(),
        'https://edge.example.com/live/576p/index.m3u8',
      );
    });
  });

  group('ChannelRace', () {
    test('first playable source wins, even if listed last', () async {
      final a = _src('a'), b = _src('b'), c = _src('c');
      final gates = {
        for (final s in [a, b, c]) s.url: Completer<void>(),
      };
      final race = ChannelRace.withResolver(_channel([a, b, c]), (s) async {
        await gates[s.url]!.future;
        return _result(s, ok: s != b);
      });

      gates[b.url]!.complete(); // fails first
      gates[c.url]!.complete(); // then c answers
      expect((await race.winner)!.source, c);
      expect(race.order, [c, a, b]); // fastest, pending, failed

      gates[a.url]!.complete();
      await race.done;
      expect(race.order, [c, a, b]);
      expect(race.finished, isTrue);
    });

    test('winner is null when every source fails', () async {
      final a = _src('a'), b = _src('b');
      final race = ChannelRace.withResolver(
        _channel([a, b]),
        (s) async => _result(s, ok: false),
      );
      expect(await race.winner, isNull);
      expect(race.order, [a, b]);
    });
  });
}

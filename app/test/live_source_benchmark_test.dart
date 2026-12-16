// Live benchmark of channel start-up, run on demand (needs network + ffprobe):
//
//   LIVE=1 flutter test test/live_source_benchmark_test.dart
//
// For each sampled channel it compares, using ffprobe (the same libavformat
// mpv uses) as the stand-in for "time until the player has its streams":
//   before — open the first source of the old Iran-first order, as is;
//   after  — race all sources (SourceRacer), then open the winner's playUrl.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:telelegion/models/channel.dart';
import 'package:telelegion/services/source_racer.dart';

Future<(int, String)> _probe(String url) async {
  final sw = Stopwatch()..start();
  final r = await Process.run('ffprobe', [
    '-v',
    'error',
    '-user_agent',
    streamHeaders['User-Agent']!,
    '-protocol_whitelist',
    'file,http,https,tcp,tls,crypto',
    '-rw_timeout',
    '10000000',
    '-show_entries',
    'stream=codec_type',
    '-of',
    'csv=p=0',
    url,
  ]).timeout(const Duration(seconds: 40));
  final kinds = (r.stdout as String)
      .split(RegExp(r'\s+'))
      .where((k) => k.isNotEmpty)
      .toSet();
  return (
    sw.elapsedMilliseconds,
    kinds.isEmpty ? 'FAIL' : (kinds.toList()..sort()).join('+'),
  );
}

void main() {
  final live = Platform.environment['LIVE'] != null;

  test(
    'channel start-up: old order vs source race',
    () async {
      final dir = await Directory.systemTemp.createTemp('tl_race');
      SourceRacer.tempDirectory = () async => dir;

      final json = jsonDecode(File('assets/channels.json').readAsStringSync());
      final all = ((json is List ? json : json['channels']) as List)
          .map((e) => Channel.fromJson(e as Map<String, dynamic>))
          .where((c) => !c.category.contains('رادیو'))
          .toList();
      final rnd = Random(
        int.tryParse(Platform.environment['SEED'] ?? '') ?? 11,
      );
      final multi =
          (all.where((c) => c.sources.length > 1).toList()..shuffle(rnd)).take(
            8,
          );
      final single =
          (all.where((c) => c.sources.length == 1).toList()..shuffle(rnd)).take(
            8,
          );

      var beforeTotal = 0, afterTotal = 0, n = 0;
      for (final c in [...multi, ...single]) {
        final quick = [
          ...c.sources.where((s) => s.isIran),
          ...c.sources.where((s) => !s.isIran),
        ];
        final before = await _probe(quick.first.url);

        final sw = Stopwatch()..start();
        final race = SourceRacer.instance.race(c, fresh: true);
        final winner = await race.winner;
        final raceMs = sw.elapsedMilliseconds;
        final after = winner == null
            ? (0, 'FAIL')
            : await _probe(winner.playUrl!);

        final kind = winner?.playUrl == winner?.source.url
            ? 'as-is'
            : (winner?.playUrl?.endsWith('.m3u8') == true &&
                  !winner!.playUrl!.startsWith('http'))
            ? 'slim'
            : 'variant';
        // ignore: avoid_print
        print(
          '${c.nameEn.padRight(24)} n=${c.sources.length} '
          'before=${before.$1}ms ${before.$2.padRight(11)} '
          'after=${raceMs + after.$1}ms (race $raceMs + open ${after.$1}) ${after.$2} [$kind]',
        );
        if (before.$2 != 'FAIL' && after.$2 != 'FAIL') {
          beforeTotal += before.$1;
          afterTotal += raceMs + after.$1;
          n++;
        }
      }
      // ignore: avoid_print
      print(
        'both worked on $n channels: avg before ${beforeTotal ~/ max(n, 1)}ms, '
        'after ${afterTotal ~/ max(n, 1)}ms',
      );
    },
    skip: !live,
    timeout: const Timeout(Duration(minutes: 15)),
  );
}

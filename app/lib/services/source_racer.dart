import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show ValueNotifier, visibleForTesting;
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../models/channel.dart';
import 'hls_playlist.dart';

/// Headers for every stream request. The racer and the player send the same
/// ones so a server treats both alike.
const streamHeaders = {
  'User-Agent': 'Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15',
  'Accept': '*/*',
  'Connection': 'keep-alive',
};

/// Resolves all of a channel's sources at once; the first one that answers
/// with a playable playlist wins and starts playing.
///
/// Each source is read the way the player would: its playlist, and for a
/// master playlist the variant the player would choose. What comes back is
/// the fastest route to the first frame for that source ([SourceProbeResult.
/// playUrl]). Races are kept for a short while, so one started when the
/// pointer rests on a channel (see [prewarm]) is reused when it is opened.
class SourceRacer {
  SourceRacer._();

  static final SourceRacer instance = SourceRacer._();

  final http.Client _client = http.Client(); // keeps connections alive
  final Map<String, ChannelRace> _races = {};

  /// How long a finished race still counts as current.
  static const reuseFor = Duration(seconds: 45);

  /// Per request; a source slower than this isn't worth waiting for.
  static const requestTimeout = Duration(seconds: 6);

  /// Biggest playlist accepted. Anything longer is treated as a direct
  /// stream (an endless radio or TS feed) and handed to the player as is.
  static const _maxPlaylistBytes = 512 * 1024;

  ChannelRace race(Channel channel, {bool fresh = false}) {
    final existing = _races[channel.id];
    if (!fresh && existing != null && existing._reusableFor(channel)) {
      return existing;
    }
    _races.removeWhere(
      (_, r) => DateTime.now().difference(r.started) > reuseFor * 2,
    );
    return _races[channel.id] = ChannelRace._(channel, _resolve);
  }

  /// Starts a race ahead of time, e.g. while a channel card is hovered.
  void prewarm(Channel channel) => race(channel);

  Future<SourceProbeResult> _resolve(StreamSource source) async {
    final sw = Stopwatch()..start();
    SourceProbeResult fail(String error) => SourceProbeResult(
      source: source,
      ok: false,
      latencyMs: sw.elapsedMilliseconds,
      error: error,
    );
    SourceProbeResult ready(String playUrl, {int? bandwidth}) =>
        SourceProbeResult(
          source: source,
          ok: true,
          latencyMs: sw.elapsedMilliseconds,
          bandwidthKbps: bandwidth,
          playUrl: playUrl,
        );

    try {
      final first = await _fetch(Uri.parse(source.url));
      final text = first.text;
      if (text == null) return ready(source.url); // direct stream
      if (!text.contains('#EXTM3U')) return fail('پاسخ نامعتبر');

      final master = HlsMaster.parse(text, first.url);
      if (master == null) {
        return text.contains('#EXTINF')
            ? ready(first.url.toString())
            : fail('پلی‌لیست خالی');
      }

      final variant = master.best;
      final media = await _fetch(variant.uri);
      if (media.text == null || !media.text!.contains('#EXTINF')) {
        return fail('کیفیت در دسترس نیست');
      }
      final bandwidth = variant.bandwidth > 0
          ? variant.bandwidth ~/ 1000
          : null;
      if (master.audioFor(variant) == null) {
        return ready(variant.uri.toString(), bandwidth: bandwidth);
      }
      // Separate audio: a slim master keeps it while skipping the other
      // variants.
      return ready(
        await _writeSlim(source.url, master.slimFor(variant)),
        bandwidth: bandwidth,
      );
    } on TimeoutException {
      return fail('تایم‌اوت');
    } on _HttpStatus catch (e) {
      return fail('HTTP ${e.code}');
    } catch (e) {
      return fail(e is SocketException ? 'خطای شبکه' : e.toString());
    }
  }

  /// Reads a playlist. `text` is null when the body is a media stream.
  Future<({Uri url, String? text})> _fetch(Uri uri) async {
    final abort = Completer<void>();
    final request = http.AbortableRequest(
      'GET',
      uri,
      abortTrigger: abort.future,
    )..headers.addAll(streamHeaders);
    try {
      final response = await _client.send(request).timeout(requestTimeout);
      if (response.statusCode >= 400) throw _HttpStatus(response.statusCode);
      final url = response is http.BaseResponseWithUrl
          ? (response as http.BaseResponseWithUrl).url
          : uri;

      final type = response.headers['content-type'] ?? '';
      final isMedia =
          (type.startsWith('audio/') || type.startsWith('video/')) &&
          !type.contains('mpegurl');
      if (isMedia) return (url: url, text: null);

      final bytes = BytesBuilder(copy: false);
      await for (final chunk in response.stream.timeout(requestTimeout)) {
        bytes.add(chunk);
        if (bytes.length > _maxPlaylistBytes) return (url: url, text: null);
      }
      return (
        url: url,
        text: utf8.decode(bytes.takeBytes(), allowMalformed: true),
      );
    } finally {
      if (!abort.isCompleted) abort.complete(); // frees an unread stream
    }
  }

  /// Where slim playlists are written; tests point it at a plain folder.
  @visibleForTesting
  static Future<Directory> Function() tempDirectory = getTemporaryDirectory;

  Future<String> _writeSlim(String key, String playlist) async {
    final dir = Directory('${(await tempDirectory()).path}/hls');
    await dir.create(recursive: true);
    final name = key.hashCode.toUnsigned(32).toRadixString(16);
    final file = File('${dir.path}/$name.m3u8');
    await file.writeAsString(playlist, flush: true);
    return file.path;
  }
}

class _HttpStatus implements Exception {
  const _HttpStatus(this.code);
  final int code;
}

/// One race over a channel's sources.
class ChannelRace {
  @visibleForTesting
  ChannelRace.withResolver(
    Channel channel,
    Future<SourceProbeResult> Function(StreamSource) resolve,
  ) : this._(channel, resolve);

  ChannelRace._(
    this.channel,
    Future<SourceProbeResult> Function(StreamSource) resolve,
  ) : started = DateTime.now() {
    done = Future.wait([for (final s in channel.sources) resolve(s).then(_add)])
        .then((_) => results);
  }

  final Channel channel;
  final DateTime started;
  final List<SourceProbeResult> _results = [];
  final Completer<SourceProbeResult?> _winner = Completer();

  /// Bumped whenever a source finishes.
  final ValueNotifier<int> changes = ValueNotifier(0);

  /// Completes with every result, in the order they finished.
  late final Future<List<SourceProbeResult>> done;

  /// The first playable source, or null once every source has failed.
  Future<SourceProbeResult?> get winner => _winner.future;

  bool get finished => _results.length == channel.sources.length;

  /// Finished results: playable ones fastest first, then failures.
  List<SourceProbeResult> get results => [
    ..._results.where((r) => r.ok),
    ..._results.where((r) => !r.ok),
  ];

  SourceProbeResult? resultFor(StreamSource s) {
    for (final r in _results) {
      if (r.source.url == s.url) return r;
    }
    return null;
  }

  /// Try order: playable sources by speed, then the ones still pending,
  /// then the failed ones (the player may still manage what a probe didn't).
  List<StreamSource> get order {
    final seen = _results.map((r) => r.source.url).toSet();
    return [
      for (final r in _results)
        if (r.ok) r.source,
      for (final s in channel.sources)
        if (!seen.contains(s.url)) s,
      for (final r in _results)
        if (!r.ok) r.source,
    ];
  }

  void _add(SourceProbeResult r) {
    _results.add(r);
    if (r.ok && !_winner.isCompleted) _winner.complete(r);
    if (finished && !_winner.isCompleted) _winner.complete(null);
    changes.value++;
  }

  bool _reusableFor(Channel c) {
    if (DateTime.now().difference(started) > SourceRacer.reuseFor) {
      // A race still running is always worth joining.
      if (finished) return false;
    }
    // Every source failing may have been a blip: try again.
    if (finished && !_results.any((r) => r.ok)) return false;
    final urls = c.sources.map((s) => s.url).toSet();
    return urls.length == channel.sources.length &&
        channel.sources.every((s) => urls.contains(s.url));
  }
}

import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../config/app_config.dart';
import '../models/channel.dart';

/// Channel list: instant from the last download (or the bundled copy), then
/// refreshed from GitHub in the background.
class ChannelRepository {
  ChannelRepository({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  static const _cacheKey = 'channels_remote_v1';

  List<Channel>? _cache;
  String? _loadedBody;

  /// Never touches the network.
  Future<List<Channel>> loadChannels() async {
    if (_cache != null) return _cache!;
    final prefs = await SharedPreferences.getInstance();
    final downloaded = prefs.getString(_cacheKey);
    if (downloaded != null) {
      try {
        final list = parse(downloaded);
        if (list.isNotEmpty) {
          _loadedBody = downloaded;
          return _cache = list;
        }
      } catch (_) {
        // Corrupt download — fall back to the bundled list.
      }
    }
    final bundled = await rootBundle.loadString('assets/channels.json');
    _loadedBody = bundled;
    return _cache = parse(bundled);
  }

  /// Fetches the published list. Returns it when it differs from what is
  /// loaded, or null when unchanged or unreachable.
  Future<List<Channel>?> refreshFromRemote() async {
    for (final url in AppConfig.channelListUrls) {
      try {
        final res = await _client
            .get(Uri.parse(url), headers: const {'Cache-Control': 'no-cache'})
            .timeout(const Duration(seconds: 8));
        if (res.statusCode != 200) continue;
        final body = utf8.decode(res.bodyBytes);
        final list = parse(body); // throws on malformed JSON → next mirror
        if (list.isEmpty) continue;

        if (body == _loadedBody) return null;
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_cacheKey, body);
        _loadedBody = body;
        _cache = list;
        return list;
      } catch (_) {
        continue;
      }
    }
    return null;
  }

  /// Accepts a bare array of channels, or `{"channels": [...]}` so the
  /// published file can grow metadata later without breaking old apps.
  static List<Channel> parse(String raw) {
    final decoded = jsonDecode(raw);
    final items = decoded is Map<String, dynamic>
        ? decoded['channels'] as List<dynamic>
        : decoded as List<dynamic>;
    return items
        .cast<Map<String, dynamic>>()
        .map(Channel.fromJson)
        .where((c) => c.sources.isNotEmpty)
        .toList();
  }
}

class StreamSource {
  const StreamSource({
    required this.url,
    required this.label,
    required this.region,
  });

  final String url;
  final String label;
  final String region;

  factory StreamSource.fromJson(Map<String, dynamic> json) {
    return StreamSource(
      url: json['url'] as String,
      label: (json['label'] as String?) ?? 'سورس',
      region: (json['region'] as String?) ?? 'unknown',
    );
  }

  bool get isIran => region == 'iran';
}

class Channel {
  const Channel({
    required this.id,
    required this.nameFa,
    required this.nameEn,
    required this.category,
    required this.sources,
    this.logo,
  });

  final String id;
  final String nameFa;
  final String nameEn;
  final String category;
  final List<StreamSource> sources;
  final String? logo;

  factory Channel.fromJson(Map<String, dynamic> json) {
    final raw = (json['sources'] as List<dynamic>? ?? const [])
        .cast<Map<String, dynamic>>()
        .map(StreamSource.fromJson)
        .toList();
    return Channel(
      id: json['id'] as String,
      nameFa: json['nameFa'] as String,
      nameEn: json['nameEn'] as String,
      category: json['category'] as String,
      sources: raw,
      logo: json['logo'] as String?,
    );
  }

  String get displayName => nameFa;
  String get subtitle => nameEn;
}

class SourceProbeResult {
  const SourceProbeResult({
    required this.source,
    required this.ok,
    required this.latencyMs,
    this.bandwidthKbps,
    this.error,
    this.playUrl,
  });

  final StreamSource source;

  /// What to hand the player: the source itself, the variant it would pick,
  /// or a local slim master (see `HlsMaster`).
  final String? playUrl;
  final bool ok;
  final int latencyMs;
  final int? bandwidthKbps;
  final String? error;

  /// Lower is better. Failed sources go to the end.
  double get score {
    if (!ok) return 1e9;
    final latencyScore = latencyMs.toDouble();
    final qualityBonus = bandwidthKbps == null
        ? 0.0
        : -(bandwidthKbps!.clamp(0, 8000) / 20.0);
    final regionBonus = source.isIran ? -40.0 : 0.0;
    return latencyScore + qualityBonus + regionBonus;
  }
}

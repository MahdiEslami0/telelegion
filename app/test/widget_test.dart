import 'package:flutter_test/flutter_test.dart';
import 'package:telelegion/models/channel.dart';

void main() {
  test('SourceProbeResult ranks faster sources first', () {
    final a = SourceProbeResult(
      source: const StreamSource(
        url: 'https://a',
        label: 'a',
        region: 'iran',
      ),
      ok: true,
      latencyMs: 120,
      bandwidthKbps: 2000,
    );
    final b = SourceProbeResult(
      source: const StreamSource(
        url: 'https://b',
        label: 'b',
        region: 'worldwide',
      ),
      ok: true,
      latencyMs: 800,
      bandwidthKbps: 2000,
    );
    final dead = SourceProbeResult(
      source: const StreamSource(
        url: 'https://c',
        label: 'c',
        region: 'iran',
      ),
      ok: false,
      latencyMs: 4000,
      error: 'timeout',
    );

    final list = [b, dead, a]..sort((x, y) => x.score.compareTo(y.score));
    expect(list.first.source.url, 'https://a');
    expect(list.last.ok, isFalse);
  });
}

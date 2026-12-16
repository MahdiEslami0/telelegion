import 'package:flutter_test/flutter_test.dart';
import 'package:telelegion/services/channel_repository.dart';
import 'package:telelegion/services/update_service.dart';

void main() {
  group('UpdateService.compareVersions', () {
    test('orders numerically, not lexically', () {
      expect(UpdateService.compareVersions('1.10.0', '1.9.3'), greaterThan(0));
      expect(UpdateService.compareVersions('1.0.0', '1.0.1'), lessThan(0));
    });
    test('ignores build metadata and missing parts', () {
      expect(UpdateService.compareVersions('1.2.0+7', '1.2.0'), 0);
      expect(UpdateService.compareVersions('2', '2.0.0'), 0);
    });
  });

  group('ChannelRepository.parse', () {
    const channel = '{"id":"a","nameFa":"الف","nameEn":"A","category":"اخبار",'
        '"sources":[{"url":"https://x/y.m3u8"}]}';
    const empty = '{"id":"b","nameFa":"ب","nameEn":"B","category":"اخبار",'
        '"sources":[]}';

    test('accepts a bare array and drops channels without sources', () {
      final list = ChannelRepository.parse('[$channel,$empty]');
      expect(list.map((c) => c.id), ['a']);
    });
    test('accepts the {"channels": [...]} envelope', () {
      final list = ChannelRepository.parse('{"channels":[$channel]}');
      expect(list.single.nameEn, 'A');
    });
    test('rejects malformed JSON so the next mirror is tried', () {
      expect(() => ChannelRepository.parse('<html>blocked</html>'),
          throwsFormatException);
    });
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:xiyuan_mailbox/utils/formatters.dart';

void main() {
  group('formatSize', () {
    test('bytes', () => expect(formatSize(512), '512 B'));
    test('kilobytes', () => expect(formatSize(2048), '2.0 KB'));
    test('megabytes', () => expect(formatSize(3 * 1024 * 1024), '3.0 MB'));
  });

  group('formatDateTime', () {
    test('formats ISO date', () {
      expect(formatDateTime('2026-12-11T09:05:00'), '2026-12-11 09:05');
    });

    test('returns input when unparseable', () {
      expect(formatDateTime('not-a-date'), 'not-a-date');
    });
  });

  group('formatRelative', () {
    test('returns input when unparseable', () {
      expect(formatRelative('nope'), 'nope');
    });

    test('handles recent timestamps', () {
      final now = DateTime.now().subtract(const Duration(minutes: 5)).toIso8601String();
      expect(formatRelative(now), '5 分钟前');
    });
  });
}

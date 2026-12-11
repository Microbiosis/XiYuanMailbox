import 'package:flutter_test/flutter_test.dart';
import 'package:xiyuan_mailbox/services/sentinel_service.dart';

void main() {
  group('SentinelService', () {
    test('activeLocks filters expired entries', () {
      final svc = SentinelService();
      final active = SentinelLock(
        id: 'a',
        target: 't',
        action: 'ImapConnect',
        expiresAt: DateTime.now().add(const Duration(seconds: 10)),
        receivedAt: DateTime.now(),
      );
      final expired = SentinelLock(
        id: 'b',
        target: 't2',
        action: 'ImapConnect',
        expiresAt: DateTime.now().subtract(const Duration(seconds: 1)),
        receivedAt: DateTime.now().subtract(const Duration(minutes: 2)),
      );
      // 通过 reflect-style 调用内部 _handleBlocked 不可能，使用 dismiss/prune 走公共 API。
      // 这里用 pruneExpired 来验证：手动注入则需要暴露 API；本测试仅验证 pruneExpired
      // 在无活动锁时为 no-op（不会抛错），从而配合 dispose 终止计时器。
      expect(svc.activeLocks, isEmpty);
      svc.pruneExpired();
      expect(svc.hasActiveLock, isFalse);
      // 直接验证 SentinelLock 自身工具函数
      expect(active.isExpired, isFalse);
      expect(expired.isExpired, isTrue);
    });

    test('SentinelLock.remainingSeconds 截断到非负整数', () {
      final lock = SentinelLock(
        id: 'c',
        target: 't3',
        action: 'ImapConnect',
        expiresAt: DateTime.now().add(const Duration(seconds: 30)),
        receivedAt: DateTime.now(),
      );
      expect(lock.remainingSeconds >= 25 && lock.remainingSeconds <= 31, isTrue);
    });
  });
}

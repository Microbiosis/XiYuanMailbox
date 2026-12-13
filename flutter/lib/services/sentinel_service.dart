/// Sentinel 安全哨兵服务 — Dart 层事件处理与状态管理
///
/// 订阅 Rust EventBus 推送的 SentinelBlocked / SentinelActivityReported 事件，
/// 维护当前活跃锁定列表，供 UI 层展示顶部 Banner 和 SnackBar 通知。
library;

import 'dart:async';
import 'package:flutter/foundation.dart';
import 'event_stream.dart';

/// 单次锁定记录
class SentinelLock {
  final String id;
  final String target;
  final String action;
  final DateTime expiresAt;
  final DateTime receivedAt;

  SentinelLock({
    required this.id,
    required this.target,
    required this.action,
    required this.expiresAt,
    required this.receivedAt,
  });

  bool get isExpired => DateTime.now().isAfter(expiresAt);

  /// 剩余锁定秒数
  int get remainingSeconds =>
      expiresAt.difference(DateTime.now()).inSeconds.clamp(0, 999999);
}

/// Sentinel 状态与事件处理器
class SentinelService extends ChangeNotifier {
  final List<SentinelLock> _locks = [];
  StreamSubscription<AppEvent>? _subscription;
  final EventStream _eventStream = EventStream.shared();
  Timer? _expiryTimer;

  List<SentinelLock> get activeLocks =>
      _locks.where((l) => !l.isExpired).toList();

  bool get hasActiveLock => activeLocks.isNotEmpty;

  /// 启动事件监听（应在 app 初始化时调用一次）
  void startListening() {
    _subscription?.cancel();
    _subscription = _eventStream.events.listen(_onEvent);
    _eventStream.start();
  }

  /// 停止监听
  void stopListening() {
    _subscription?.cancel();
    _subscription = null;
  }

  /// 手动移除一条锁定（用户点击"了解"后）
  void dismissLock(String id) {
    _locks.removeWhere((l) => l.id == id);
    _scheduleNextExpiry();
    notifyListeners();
  }

  /// 清理所有已过期锁定并刷新计时器。
  /// 暴露为实例方法，便于测试在驱动时钟后手动清理。
  void pruneExpired() {
    final before = _locks.length;
    _locks.removeWhere((l) => l.isExpired);
    if (_locks.length != before) {
      _scheduleNextExpiry();
      notifyListeners();
    } else {
      _scheduleNextExpiry();
    }
  }

  void _onEvent(AppEvent event) {
    switch (event.type) {
      case 'SentinelBlocked':
        _handleBlocked(event.data);
      case 'SentinelActivityReported':
        _handleActivityReported(event.data);
    }
  }

  void _handleBlocked(Map<String, dynamic> data) {
    final target = (data['target'] as String?) ?? 'unknown';
    final action = (data['action'] as String?) ?? 'Unknown';
    final expiresAt = (data['expires_at'] as int?) ?? 0;
    final expires = DateTime.fromMillisecondsSinceEpoch(expiresAt * 1000);

    final lock = SentinelLock(
      id:
          '$target'
          '_'
          '$action'
          '_$expiresAt',
      target: target,
      action: action,
      expiresAt: expires,
      receivedAt: DateTime.now(),
    );

    // 去重：同一目标同一 action 的已存在锁定，替换为最新过期时间
    _locks.removeWhere((l) => l.target == target && l.action == action);
    _locks.add(lock);
    _scheduleNextExpiry();
    notifyListeners();
  }

  void _handleActivityReported(Map<String, dynamic> data) {
    final blocked = data['blocked'] as bool? ?? false;
    if (!blocked) return; // 非锁定事件不处理
    // 已在 SentinelBlocked 中处理 UI 状态，此处可扩展日志或遥测
  }

  /// 按最早过期时间安排一个定时器，到期后自动清理过期锁定。
  void _scheduleNextExpiry() {
    _expiryTimer?.cancel();
    final active = _locks.where((l) => !l.isExpired).toList();
    if (active.isEmpty) {
      _expiryTimer = null;
      return;
    }
    active.sort((a, b) => a.expiresAt.compareTo(b.expiresAt));
    final next = active.first.expiresAt;
    final delay = next.difference(DateTime.now());
    if (delay.isNegative || delay == Duration.zero) {
      // 已过期，立即清理
      _expiryTimer = Timer(Duration.zero, pruneExpired);
    } else {
      // 留 50ms 余量，避免因计时器漂移导致短暂显示 "0 秒"
      final safeDelay = delay + const Duration(milliseconds: 50);
      _expiryTimer = Timer(safeDelay, pruneExpired);
    }
  }

  @override
  void dispose() {
    stopListening();
    _expiryTimer?.cancel();
    _expiryTimer = null;
    _eventStream.release();
    super.dispose();
  }
}

/// 将 action 字符串映射为用户友好的描述（中英文）
String sentinelActionLabel(String action) {
  return switch (action) {
    'ImapConnect' => 'IMAP 登录',
    'SmtpSend' => '邮件发送',
    'VaultUnlock' => '金库解锁',
    'PluginCall' => '插件调用',
    'PasswordAuth' => '密码认证',
    _ => action,
  };
}

/// 格式化锁定提示消息
String sentinelLockMessage(String action, String target, int remainingSeconds) {
  final actionLabel = sentinelActionLabel(action);
  final minutes = (remainingSeconds / 60).ceil();
  if (minutes > 1) {
    return '$actionLabel 操作被锁定：$target 将在 $minutes 分钟后解锁';
  }
  return '$actionLabel 操作被锁定：$target 将在 $remainingSeconds 秒后解锁';
}

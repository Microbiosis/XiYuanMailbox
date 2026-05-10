/// 事件总线 Dart Stream 适配器
///
/// 将 Rust EventBus 的定期轮询（api_event_poll）包装为 Dart Stream，
/// 让 UI 层以声明式方式订阅事件，而不是手动管理 Timer。
///
/// 用法：
/// ```dart
/// final stream = EventStream();
/// stream.events.listen((event) {
///   switch (event.type) {
///     case 'MailReceived': loadInbox();
///     case 'FullResync': fullRefresh();
///   }
/// });
/// ```
library;

import 'dart:async';
import '../bridge/api.dart';

/// 简化的事件数据类型
class AppEvent {
  final String type;
  final Map<String, dynamic> data;

  AppEvent(this.type, this.data);

  @override
  String toString() => 'AppEvent($type, $data)';
}

/// 事件流 — 通过 frb API 定期轮询 Rust EventBus，公开为 Dart Stream
class EventStream {
  Timer? _timer;
  final Duration _interval;

  /// 公开的事件流（广播模式，允许多个监听器）
  final StreamController<AppEvent> _controller =
      StreamController<AppEvent>.broadcast();

  Stream<AppEvent> get events => _controller.stream;
  bool get isActive => _timer != null;

  EventStream({Duration interval = const Duration(seconds: 1)})
      : _interval = interval;

  /// 启动事件轮询
  void start() {
    _timer?.cancel();
    _timer = Timer.periodic(_interval, (_) => _poll());
    // 立即执行第一次拉取
    _poll();
  }

  /// 停止事件轮询
  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> _poll() async {
    try {
      final events = await apiEventPoll();
      for (final raw in events) {
        final map = (raw as dynamic) as Map<String, dynamic>;
        final type = map['type'] as String? ?? '';
        final data = (map['data'] as Map<String, dynamic>?) ?? {};
        _controller.add(AppEvent(type, data));
      }
    } catch (_) {
      // EventBus 未就绪 —— 静默忽略
    }
  }

  /// 释放资源
  void dispose() {
    stop();
    _controller.close();
  }
}

/// 事件总线 Dart Stream 适配器
///
/// 将 Rust EventBus 的推送流（apiEventStream）包装为 Dart Stream，
/// 让 UI 层以声明式方式订阅事件，无需手动管理 Timer。
///
/// V3.4.1: 从拉模式（Timer + apiEventPoll）切换为推模式（StreamSink + apiEventStream），
/// 零轮询延迟，Rust EventBus 发布事件后立即推送到 Dart。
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
import 'dart:convert';
import 'dart:typed_data';
import '../bridge/api.dart';

/// 简化的事件数据类型
class AppEvent {
  final String type;
  final Map<String, dynamic> data;

  AppEvent(this.type, this.data);

  @override
  String toString() => 'AppEvent($type, $data)';
}

/// 事件流 — 通过 frb 推送流消费 Rust EventBus 事件
class EventStream {
  StreamSubscription<Uint8List>? _subscription;

  /// 公开的事件流（广播模式，允许多个监听器）
  final StreamController<AppEvent> _controller =
      StreamController<AppEvent>.broadcast();

  Stream<AppEvent> get events => _controller.stream;
  bool get isActive => _subscription != null;

  /// 启动事件流订阅
  void start() {
    _subscription?.cancel();
    _subscription = apiEventStream().listen(
      (Uint8List bytes) {
        try {
          final decoded = json.decode(utf8.decode(bytes));
          if (decoded is Map<String, dynamic>) {
            final type = decoded['type'] as String?;
            if (type != null) {
              final data =
                  (decoded['data'] as Map<String, dynamic>?) ?? {};
              _controller.add(AppEvent(type, data));
            }
          }
        } catch (_) {
          // 解析失败静默跳过（畸形事件不影响流连续性）
        }
      },
      onError: (_) {
        // 流内部错误静默处理
      },
    );
  }

  /// 停止事件流订阅
  void stop() {
    _subscription?.cancel();
    _subscription = null;
  }

  /// 释放资源
  void dispose() {
    stop();
    _controller.close();
  }
}

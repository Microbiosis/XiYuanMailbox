/// 邮件服务 — 通过 flutter_rust_bridge 生成的 API 与 Rust/Lua 通信
///
/// Lua 在 Rust 沙箱线程内运行：
///   Flutter → frb → Rust → channel → Lua 线程 → exec() → 结果
///
/// Lua 不知道 Flutter 存在 — 这是纯粹的沙箱隔离架构。
library;

import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../bridge/api.dart';

class MailService extends ChangeNotifier {
  List<MailInfo> _inbox = [];
  bool _loading = false;
  String? _error;
  StreamSubscription<String>? _eventSub;

  List<MailInfo> get inbox => _inbox;
  bool get loading => _loading;
  String? get error => _error;

  /// 启动实时事件监听 — Rust EventBus → frb Stream → 自动刷新 UI
  void startEventListening() {
    _eventSub?.cancel();
    _eventSub = apiEventStream().listen(_onEvent);
  }

  void _onEvent(String json) {
    try {
      final event = jsonDecode(json) as Map<String, dynamic>;
      final type = event['type'] as String? ?? '';

      // 邮件相关事件 → 自动刷新收件箱
      switch (type) {
        case 'MailReceived':
        case 'MailDeleted':
        case 'MailUpdated':
        case 'MailSent':
        case 'FolderSyncComplete':
          loadInbox();
        case 'AccountStateChanged':
        case 'FolderSyncStarted':
        case 'SystemShutdown':
        case 'HealthPing':
          break; // 暂不处理，后续扩展
      }
    } catch (_) {
      // 忽略反序列化错误
    }
  }

  /// 停止事件监听（App 进入后台等场景）
  void stopEventListening() {
    _eventSub?.cancel();
    _eventSub = null;
  }

  Future<void> loadInbox() async {
    _loading = true;
    _error = null;
    notifyListeners();

    try {
      _inbox = await apiFetchInbox(folder: 'INBOX', limit: 50, offset: 0);
    } catch (e) {
      _error = e.toString();
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> send({
    required String to,
    required String subject,
    required String body,
    String? cc,
  }) async {
    try {
      await apiSendMail(to: to, subject: subject, body: body, cc: cc);
      await loadInbox();
    } catch (e) {
      _error = e.toString();
      notifyListeners();
    }
  }

  Future<void> delete(String mailId) async {
    try {
      await apiDeleteMail(mailId: mailId);
      _inbox.removeWhere((m) => m.id == mailId);
      notifyListeners();
    } catch (e) {
      _error = e.toString();
      notifyListeners();
    }
  }

  Future<SearchResult> search(String query) async {
    return apiSearchMails(query: query);
  }

  @override
  void dispose() {
    stopEventListening();
    super.dispose();
  }
}

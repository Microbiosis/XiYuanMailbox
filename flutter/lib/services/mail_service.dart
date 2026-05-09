/// 邮件服务 — 通过 flutter_rust_bridge 生成的 API 与 Rust/Lua 通信
///
/// Lua 在 Rust 沙箱线程内运行：
///   Flutter → frb → Rust → channel → Lua 线程 → exec() → 结果
///
/// Lua 不知道 Flutter 存在 — 这是纯粹的沙箱隔离架构。
library;

import 'dart:async';
import 'package:flutter/foundation.dart';
import '../bridge/api.dart';

class MailService extends ChangeNotifier {
  List<MailInfo> _inbox = [];
  bool _loading = false;
  String? _error;
  Timer? _pollTimer;

  List<MailInfo> get inbox => _inbox;
  bool get loading => _loading;
  String? get error => _error;

  /// 启动事件轮询 — 每 2 秒拉取 Rust EventBus 挂起事件（P3 将升级为 frb Stream 推送）
  void startEventListening() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 2), (_) => _pollEvents());
  }

  Future<void> _pollEvents() async {
    try {
      final events = await apiEventPoll();
      for (final event in events) {
        final type = (event as dynamic)['type'] as String? ?? '';

        switch (type) {
          case 'FullResync':
            // 消息丢失 — 全量刷新所有数据
            loadInbox();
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
            break;
        }
      }
    } catch (_) {
      // 忽略轮询错误
    }
  }

  /// 停止事件监听
  void stopEventListening() {
    _pollTimer?.cancel();
    _pollTimer = null;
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

  Future<void> toggleStar(String mailId) async {
    try {
      final newState = await apiToggleStar(mailId: mailId);
      final idx = _inbox.indexWhere((m) => m.id == mailId);
      if (idx >= 0) {
        _inbox[idx] = MailInfo(
          id: _inbox[idx].id,
          messageId: _inbox[idx].messageId,
          from: _inbox[idx].from,
          to: _inbox[idx].to,
          cc: _inbox[idx].cc,
          subject: _inbox[idx].subject,
          body: _inbox[idx].body,
          date: _inbox[idx].date,
          isRead: _inbox[idx].isRead,
          isStarred: newState,
          tags: _inbox[idx].tags,
          attachments: _inbox[idx].attachments,
        );
        notifyListeners();
      }
    } catch (e) {
      _error = e.toString();
      notifyListeners();
    }
  }

  Future<void> toggleRead(String mailId) async {
    try {
      final newState = await apiToggleRead(mailId: mailId);
      final idx = _inbox.indexWhere((m) => m.id == mailId);
      if (idx >= 0) {
        _inbox[idx] = MailInfo(
          id: _inbox[idx].id,
          messageId: _inbox[idx].messageId,
          from: _inbox[idx].from,
          to: _inbox[idx].to,
          cc: _inbox[idx].cc,
          subject: _inbox[idx].subject,
          body: _inbox[idx].body,
          date: _inbox[idx].date,
          isRead: newState,
          isStarred: _inbox[idx].isStarred,
          tags: _inbox[idx].tags,
          attachments: _inbox[idx].attachments,
        );
        notifyListeners();
      }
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

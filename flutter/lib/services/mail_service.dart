/// 邮件服务 — 通过 flutter_rust_bridge 直通轨调用 Rust 存储引擎
///
/// 调用链路 (直通轨，无 Lua 中转):
///   Dart → FRB apiStorage* → api/mod.rs (包装) → api/storage.rs → storage/store.rs (redb)
///
/// 仅发送 (send) 走 Lua 轨 (apiSendMail → VmPool → ext.mail_send)，因为 SMTP 是协议层。
/// Lua 侧通过独立的 ext.storage.* 轨道访问同一存储引擎，两条轨道互不经过。
library;

import 'dart:async';
import 'package:flutter/foundation.dart';
import '../bridge/api.dart';
import 'event_stream.dart';
import 'notification_service.dart';

class MailService extends ChangeNotifier {
  List<MailInfo> _inbox = [];
  bool _loading = false;
  String? _error;

  final EventStream _eventStream = EventStream();

  List<MailInfo> get inbox => _inbox;
  bool get loading => _loading;
  String? get error => _error;

  /// 启动事件流监听
  /// 当检测到邮件相关事件时自动刷新收件箱，并在收到新邮件时弹出系统通知。
  void startEventListening() {
    _eventStream.events.listen((event) {
      switch (event.type) {
        case 'FullResync':
        case 'MailDeleted':
        case 'MailUpdated':
        case 'MailSent':
        case 'FolderSyncComplete':
          loadInbox();
        case 'MailReceived':
          loadInbox();
          _showNewMailNotification(event.data);
        case 'MailDecrypted':
          loadInbox();
        case 'AccountStateChanged':
          loadInbox();
        case 'KeyGenerated':
        case 'KeyImported':
        case 'MailEncrypted':
        case 'OfflineOpReplayed':
          loadInbox();
        case 'FolderSyncStarted':
        case 'SystemShutdown':
        case 'HealthPing':
          break;
      }
    });
    _eventStream.start();
  }

  /// 收到新邮件时弹出系统通知
  void _showNewMailNotification(Map<String, dynamic> data) {
    final from = (data['from'] as String?) ?? '';
    final subject = (data['subject'] as String?) ?? '';
    final count = (data['count'] as int?) ?? 1;
    if (from.isEmpty && subject.isEmpty) return;

    final title = count > 1 ? '收到 $count 封新邮件' : '新邮件';
    final body = from.isNotEmpty ? '$from: $subject' : subject;
    NotificationService.show(title, body);
  }

  /// 停止事件流
  void stopEventListening() {
    _eventStream.stop();
  }

  Future<void> loadInbox() async {
    _loading = true;
    _error = null;
    notifyListeners();

    try {
      _inbox = await apiStorageFetchInbox(folder: 'INBOX', limit: 50, offset: 0);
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
      apiStorageDelete(mailId: mailId);
      _inbox.removeWhere((m) => m.id == mailId);
      notifyListeners();
    } catch (e) {
      _error = e.toString();
      notifyListeners();
    }
  }

  Future<void> toggleStar(String mailId) async {
    try {
      final newState = apiStorageToggleStar(mailId: mailId);
      final idx = _inbox.indexWhere((m) => m.id == mailId);
      if (idx >= 0) {
        _inbox[idx] = _inbox[idx].copyWithStarred(newState);
        notifyListeners();
      }
    } catch (e) {
      _error = e.toString();
      notifyListeners();
    }
  }

  Future<void> toggleRead(String mailId) async {
    try {
      final newState = apiStorageToggleRead(mailId: mailId);
      final idx = _inbox.indexWhere((m) => m.id == mailId);
      if (idx >= 0) {
        _inbox[idx] = _inbox[idx].copyWithRead(newState);
        notifyListeners();
      }
    } catch (e) {
      _error = e.toString();
      notifyListeners();
    }
  }

  Future<SearchResult> search(String query) async {
    return apiStorageSearchQuery(query: query);
  }

  @override
  void dispose() {
    stopEventListening();
    _eventStream.dispose();
    super.dispose();
  }
}

/// MailInfo 不可变更新辅助
extension _MailInfoCopy on MailInfo {
  MailInfo copyWithStarred(bool isStarred) => MailInfo(
        id: id,
        messageId: messageId,
        from: from,
        to: to,
        cc: cc,
        subject: subject,
        body: body,
        date: date,
        isRead: isRead,
        isStarred: isStarred,
        tags: tags,
        attachments: attachments,
        isEncrypted: isEncrypted,
        isSigned: isSigned,
      );

  MailInfo copyWithRead(bool isRead) => MailInfo(
        id: id,
        messageId: messageId,
        from: from,
        to: to,
        cc: cc,
        subject: subject,
        body: body,
        date: date,
        isRead: isRead,
        isStarred: isStarred,
        tags: tags,
        attachments: attachments,
        isEncrypted: isEncrypted,
        isSigned: isSigned,
      );
}

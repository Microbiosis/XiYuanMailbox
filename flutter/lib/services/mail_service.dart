/// 邮件服务 — 通过 flutter_rust_bridge 直通轨调用 Rust 存储引擎
///
/// 调用链路 (直通轨):
///   Dart → FRB apiStorage* → api/mod.rs (包装) → api/storage.rs → storage/store.rs (redb)
///
/// 发送 (send) 走 apiSendMail → protocol/smtp (Rust SMTP 协议层)。
library;

import 'dart:async';
import 'package:flutter/foundation.dart';
import '../bridge/api.dart';
import '../bridge/api/app.dart';
import '../bridge/api/models.dart';
import 'event_stream.dart';
import 'notification_service.dart';

/// SMTP 发送可注入函数 — 默认走 FRB 通轨。
/// 暴露给测试，便于注入失败路径。
typedef SendMailFn =
    Future<SendResult> Function({
      required String to,
      required String subject,
      required String body,
      String? cc,
      bool? encrypt,
    });

Future<SendResult> _defaultSendMail({
  required String to,
  required String subject,
  required String body,
  String? cc,
  bool? encrypt,
}) {
  return apiSendMail(
    to: to,
    subject: subject,
    body: body,
    cc: cc,
    encrypt: encrypt,
  );
}

class MailService extends ChangeNotifier {
  List<MailInfo> _inbox = [];
  bool _loading = false;
  String? _error;

  final EventStream _eventStream = EventStream.shared();
  SendMailFn _sendMail = _defaultSendMail;

  /// 收件箱刷新防抖：短时间内多次事件只触发一次加载
  Timer? _loadDebounce;

  /// 请求代次：丢弃过期的加载结果
  int _loadGeneration = 0;

  List<MailInfo> get inbox => _inbox;
  bool get loading => _loading;
  String? get error => _error;

  /// 测试缝：注入自定义 SMTP 发送函数。
  @visibleForTesting
  void debugSetSendMailFn(SendMailFn fn) {
    _sendMail = fn;
  }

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
        case 'SentinelBlocked':
          _handleSentinelBlocked(event.data);
        case 'SentinelActivityReported':
          // 已在 SentinelService 中处理 UI 状态，此处仅做日志
          break;
      }
    });
    _eventStream.start();
  }

  /// 处理 Sentinel 锁定事件 — 更新 UI 错误状态以便页面展示
  void _handleSentinelBlocked(Map<String, dynamic> data) {
    final action = (data['action'] as String?) ?? 'Unknown';
    final target = (data['target'] as String?) ?? 'unknown';
    final expiresAt = (data['expires_at'] as int?) ?? 0;
    final remaining = DateTime.fromMillisecondsSinceEpoch(
      expiresAt * 1000,
    ).difference(DateTime.now()).inSeconds.clamp(0, 999999);

    final minutes = (remaining / 60).ceil();
    String message;
    switch (action) {
      case 'ImapConnect':
        message = '账户 $target 因多次登录失败被锁定，约 $minutes 分钟后解锁';
      case 'SmtpSend':
        message = '向 $target 发送邮件的速率受限，请 $minutes 分钟后重试';
      case 'VaultUnlock':
        message = '金库密码错误次数过多，已暂时锁定 $minutes 分钟';
      default:
        message = '操作 $action 被锁定：$target（约 $minutes 分钟后解锁）';
    }

    _error = message;
    notifyListeners();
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
    _loadDebounce?.cancel();
    _loadDebounce = Timer(const Duration(milliseconds: 200), _loadInboxNow);
  }

  Future<void> _loadInboxNow() async {
    final generation = ++_loadGeneration;
    _loading = true;
    _error = null;
    notifyListeners();

    try {
      final result = await apiStorageFetchInbox(
        folder: 'INBOX',
        limit: 50,
        offset: 0,
      );
      // 若期间有更新的请求，丢弃本次结果
      if (generation != _loadGeneration) return;
      _inbox = result;
    } catch (e) {
      if (generation != _loadGeneration) return;
      _error = e.toString();
    } finally {
      if (generation == _loadGeneration) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  /// 发送邮件 — 失败时不丢失错误信息（避免 ComposePage 误关）。
  /// 返回 [SendResult]，调用方据此判断是否关闭写信页。
  Future<SendResult> send({
    required String to,
    required String subject,
    required String body,
    String? cc,
  }) async {
    try {
      final result = await _sendMail(
        to: to,
        subject: subject,
        body: body,
        cc: cc,
      );
      if (result.success) {
        // 仅在发送成功时刷新收件箱
        await loadInbox();
        _error = null;
      } else {
        _error = result.message ?? '发送失败';
      }
      notifyListeners();
      return result;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      rethrow;
    }
  }

  Future<void> delete(String mailId) async {
    try {
      await apiStorageDelete(mailId: mailId);
      _inbox.removeWhere((m) => m.id == mailId);
      notifyListeners();
    } catch (e) {
      _error = e.toString();
      notifyListeners();
    }
  }

  Future<void> toggleStar(String mailId) async {
    try {
      final newState = await apiStorageToggleStar(mailId: mailId);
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
      final newState = await apiStorageToggleRead(mailId: mailId);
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
    return await apiStorageSearchQuery(query: query);
  }

  @override
  void dispose() {
    _loadDebounce?.cancel();
    stopEventListening();
    _eventStream.release();
    super.dispose();
  }
}

/// MailInfo 不可变更新辅助
extension _MailInfoCopy on MailInfo {
  MailInfo copyWithStarred(bool isStarred) => _copy(isStarred: isStarred);

  MailInfo copyWithRead(bool isRead) => _copy(isRead: isRead);

  MailInfo _copy({bool? isRead, bool? isStarred}) => MailInfo(
    id: id,
    messageId: messageId,
    from: from,
    to: to,
    cc: cc,
    subject: subject,
    body: body,
    bodyHtml: bodyHtml,
    bodyText: bodyText,
    date: date,
    isRead: isRead ?? this.isRead,
    isStarred: isStarred ?? this.isStarred,
    tags: tags,
    attachments: attachments,
    isEncrypted: isEncrypted,
    isSigned: isSigned,
  );
}

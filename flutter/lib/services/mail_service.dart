/// 邮件服务 — 通过 flutter_rust_bridge 生成的 XiYuanApi 与 Rust/Lua 通信
///
/// Lua 在 Rust 沙箱线程内运行：
///   Flutter → frb → Rust → channel → Lua 线程 → exec() → 结果
///
/// Lua 不知道 Flutter 存在 — 这是纯粹的沙箱隔离架构。

import 'package:flutter/foundation.dart';
import '../models/mail.dart';

// frb 生成后启用:
// import '../bridge/rust_bridge.dart';  // 包含 XiYuanApi 类

class MailService extends ChangeNotifier {
  // final XiYuanApi _api;  // frb 生成的类型安全客户端

  MailService(/* this._api */);

  List<Mail> _inbox = [];
  bool _loading = false;
  String? _error;

  List<Mail> get inbox => _inbox;
  bool get loading => _loading;
  String? get error => _error;

  Future<void> loadInbox() async {
    _loading = true;
    _error = null;
    notifyListeners();

    try {
      // frb 生成后: final mails = await _api.apiFetchInbox(folder: 'INBOX', limit: 50, offset: 0);
      // _inbox = mails.map((m) => Mail.fromApi(m)).toList();
      // 编译期类型检查：如果 Rust api.rs 改了 MailInfo 字段，这里直接报错
    } catch (e) {
      _error = e.toString();
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> send({required String to, required String subject, required String body, String? cc}) async {
    try {
      // final result = await _api.apiSendMail(to: to, subject: subject, body: body, cc: cc);
      await loadInbox();
    } catch (e) {
      _error = e.toString();
      notifyListeners();
    }
  }

  Future<void> delete(String mailId) async {
    try {
      // await _api.apiDeleteMail(mailId: mailId);
      _inbox.removeWhere((m) => m.id == mailId);
      notifyListeners();
    } catch (e) {
      _error = e.toString();
      notifyListeners();
    }
  }

  Future<List<Mail>> search(String query) async {
    // final result = await _api.apiSearchMails(query: query);
    // return result.mails.map((m) => Mail.fromApi(m)).toList();
    return [];
  }
}

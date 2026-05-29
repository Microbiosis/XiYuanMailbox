/// 账户服务 — 通过 frb 直通轨调用 Rust 账户管理 API
///
/// 调用链路:
///   Dart → FRB bridge/api/account.dart → api/mod.rs (包装) → api/account.rs → store.rs + vault.rs
library;

import '../bridge/api/account.dart';

// re-export frb 生成的数据类型
export '../bridge/api/account.dart' show AccountListItem, ConnectionTestResult;

class AccountService {
  /// 保存账户（写入 redb + Vault 加密密码 + TOML 配置 + 设置活跃账户）
  static Future<AccountListItem> save({
    required String name,
    required String email,
    required String password,
    required String imapHost,
    required int imapPort,
    required String smtpHost,
    required int smtpPort,
    String authType = 'password',
  }) =>
      apiAccountSave(
        name: name,
        email: email,
        password: password,
        imapHost: imapHost,
        imapPort: imapPort,
        smtpHost: smtpHost,
        smtpPort: smtpPort,
        authType: authType,
      );

  /// 列出所有账户
  static Future<List<AccountListItem>> list() => apiAccountList();

  /// 删除账户
  static Future<bool> delete(String id) => apiAccountDelete(id: id);

  /// 测试 IMAP/SMTP 连接
  static Future<ConnectionTestResult> testConnection(String id) =>
      apiAccountTestConnection(id: id);

  /// 切换活跃账户
  static Future<bool> setActive(String id) => apiAccountSetActive(id: id);
}

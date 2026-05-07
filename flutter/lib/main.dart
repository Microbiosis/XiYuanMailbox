/// XiYuan Mailbox V3.4.0 "Coral" (珊瑚)
/// 汐源邮箱 — Flutter 桌面客户端
///
/// 架构: Flutter (渲染) ↔ flutter_rust_bridge (类型安全) ↔ Rust (宿主)
///                                                              ├─ mlua ↔ Lua 5.5 (逻辑, 沙箱隔离)
///                                                              └─ tokio  (异步 I/O)

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'app.dart';
import 'services/mail_service.dart';
// frb 生成后启用:
// import 'bridge/rust_bridge.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // flutter_rust_bridge: 自动生成的 XiYuanApi 提供类型安全调用
  // final api = await XiYuanApi.init();
  // await api.apiInit();

  // 邮件服务（通过 frb 生成的 XiYuanApi 与 Rust 通信）
  // Lua 在 Rust 线程内运行，完全不知道 Flutter 存在
  final mailService = MailService();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: mailService),
      ],
      child: const XiYuanApp(),
    ),
  );
}

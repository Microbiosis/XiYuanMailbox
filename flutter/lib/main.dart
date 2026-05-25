/// XiYuan Mailbox V3.5.2 "Pearl" (珍珠)
/// 汐源邮箱 — Flutter 桌面 + 移动端客户端
///
/// 架构: Flutter (渲染) ↔ flutter_rust_bridge (类型安全) ↔ Rust (宿主)
///                                                              ├─ 直通轨: api/storage.rs → redb/tantivy (邮件 CRUD, 搜索)
///                                                              ├─ Lua 轨: VmPool → ext_mail.lua (SMTP 发送, 账户配置)
///                                                              └─ tokio  (异步 I/O)
library;

import 'dart:io' show Platform;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:path_provider/path_provider.dart';
import 'app.dart';
import 'services/mail_service.dart';
import 'services/theme_notifier.dart';
import 'services/locale_notifier.dart';
import 'services/notification_service.dart';
import 'bridge/api.dart';
import 'bridge/frb_generated.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 初始化 flutter_rust_bridge FFI，加载 Rust 动态库
  await RustLib.init();

  // ── 路径适配：移动端沙箱 vs 桌面端本地目录 ──
  String rootPath = '.';
  try {
    if (Platform.isAndroid || Platform.isIOS) {
      // Android: /data/user/0/com.xiyuan.mail/app_flutter
      // iOS: NSDocumentDirectory
      final dir = await getApplicationDocumentsDirectory();
      rootPath = dir.path;
    } else {
      // 桌面端：使用当前目录或 XDG 数据目录
      final dir = await getApplicationSupportDirectory();
      rootPath = dir.path;
    }
  } catch (_) {
    // path_provider 不可用时的降级路径
  }

  // 初始化 Rust 后端（传入数据根路径，内部初始化 VmPool + LuaHost）
  final version = await apiInitWithRoot(rootPath: rootPath);
  debugPrint('[XiYuan] Rust 后端已初始化: $version | 数据路径: $rootPath');

  // 通知服务初始化
  await NotificationService.init();

  // 邮件服务 + 事件流
  final mailService = MailService();
  mailService.startEventListening();

  // 主题状态
  final themeNotifier = ThemeNotifier();

  // 语言状态
  final savedLocale = await LocaleNotifier.loadSaved();
  final localeNotifier = LocaleNotifier(savedLocale);

  // ── 生命周期管理：App 前后台切换时控制 Rust 休眠/唤醒 ──
  final lifecycleObserver = _AppLifecycleObserver(mailService);
  WidgetsBinding.instance.addObserver(lifecycleObserver);

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: mailService),
        ChangeNotifierProvider.value(value: themeNotifier),
        ChangeNotifierProvider.value(value: localeNotifier),
      ],
      child: const XiYuanApp(),
    ),
  );
}

/// 应用生命周期监听器
/// 通过 EventBus 的 SystemShutdown / HealthPing 事件控制 Rust 侧休眠/唤醒
class _AppLifecycleObserver with WidgetsBindingObserver {
  final MailService _mailService;

  _AppLifecycleObserver(this._mailService);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.inactive:
        // 进入后台 → 通知 Rust 准备休眠
        _mailService.stopEventListening();
        debugPrint('[XiYuan] App 进入后台，事件流已暂停');
      case AppLifecycleState.resumed:
        // 回到前台 → 唤醒 Rust 事件流
        _mailService.startEventListening();
        _mailService.loadInbox();
        debugPrint('[XiYuan] App 回到前台，事件流已恢复');
      case AppLifecycleState.detached:
        // App 即将被系统杀死 → 最终清理
        _mailService.stopEventListening();
        debugPrint('[XiYuan] App 已分离，资源已释放');
      case AppLifecycleState.hidden:
        break; // Android 多窗口覆盖，暂不处理
    }
  }
}

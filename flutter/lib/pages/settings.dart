/// 设置页面
library;

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../bridge/api/app.dart';
import '../bridge/api/models.dart';
import '../services/locale_notifier.dart';
import '../services/theme_notifier.dart';
import '../utils/breakpoints.dart';
import 'settings/dialogs/ai_config_dialog.dart';
import 'settings/dialogs/language_picker.dart';
import 'settings/widgets/settings_section.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  AccountInfo? _account;
  bool _loadingAccount = false;
  bool _notificationsEnabled = true;

  @override
  void initState() {
    super.initState();
    _loadAccount();
  }

  Future<void> _loadAccount() async {
    setState(() => _loadingAccount = true);
    try {
      _account = await apiAccountInfo();
    } catch (_) {
      _account = null;
    } finally {
      if (mounted) setState(() => _loadingAccount = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeNotifier = context.watch<ThemeNotifier>();
    final localeNotifier = context.watch<LocaleNotifier>();
    final languageLabel =
        localeNotifier.locale.languageCode == 'zh' ? '简体中文' : 'English';

    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: LayoutBuilder(
        builder: (ctx, constraints) {
          final hPadding = Breakpoints.horizontalPadding(context);
          final compact = constraints.maxWidth < 400;
          return ListView(
            padding: EdgeInsets.symmetric(horizontal: hPadding),
            children: [
              SettingsSection(
                compact: compact,
                title: '账户',
                children: [
                  ListTile(
                    leading: const Icon(LucideIcons.user),
                    title: const Text('账户管理'),
                    subtitle:
                        _loadingAccount
                            ? const Text('加载中...')
                            : _account != null
                            ? Text(
                              '${_account!.name} · ${_account!.email} · ${_account!.provider}',
                            )
                            : const Text('添加 IMAP/SMTP 账户'),
                    trailing: const Icon(LucideIcons.chevronRight),
                    onTap: () => Navigator.pushNamed(context, '/account'),
                  ),
                  ListTile(
                    leading: const Icon(LucideIcons.keyRound),
                    title: const Text('安全与加密'),
                    subtitle: const Text('PGP 密钥管理 · 加密邮件'),
                    trailing: const Icon(LucideIcons.chevronRight),
                    onTap: () => Navigator.pushNamed(context, '/e2ee'),
                  ),
                ],
              ),
              SettingsSection(
                compact: compact,
                title: 'AI 助手',
                children: [
                  ListTile(
                    leading: const Icon(LucideIcons.brain),
                    title: const Text('AI 配置'),
                    subtitle: const Text('Ollama / OpenAI / DeepSeek'),
                    trailing: const Icon(LucideIcons.chevronRight),
                    onTap: () => showAiConfigDialog(context),
                  ),
                ],
              ),
              SettingsSection(
                compact: compact,
                title: '外观与语言',
                children: [
                  SwitchListTile(
                    secondary: const Icon(LucideIcons.moon),
                    title: const Text('深色模式'),
                    value: themeNotifier.isDark,
                    onChanged: (_) => themeNotifier.toggle(),
                  ),
                  ListTile(
                    leading: const Icon(LucideIcons.languages),
                    title: const Text('界面语言'),
                    subtitle: Text(languageLabel),
                    trailing: const Icon(LucideIcons.chevronRight),
                    onTap: () => showLanguagePicker(context, localeNotifier),
                  ),
                ],
              ),
              SettingsSection(
                compact: compact,
                title: '通知',
                children: [
                  SwitchListTile(
                    secondary: const Icon(LucideIcons.bell),
                    title: const Text('桌面通知'),
                    subtitle: const Text('新邮件到达时弹出通知'),
                    value: _notificationsEnabled,
                    onChanged: (v) => setState(() => _notificationsEnabled = v),
                  ),
                ],
              ),
              SettingsSection(
                compact: compact,
                title: '存储',
                children: [
                  const ListTile(
                    leading: Icon(LucideIcons.database),
                    title: Text('数据存储'),
                    subtitle: Text('redb (MVCC) · Tantivy · Maildir · 本地优先'),
                  ),
                  ListTile(
                    leading: const Icon(LucideIcons.hardDrive),
                    title: const Text('缓存管理'),
                    subtitle: const Text('LRU 缓存 · 自动清理'),
                    onTap:
                        () => ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('缓存管理：LRU 策略自动淘汰 · 最大 1000 条目'),
                          ),
                        ),
                  ),
                ],
              ),
              SettingsSection(
                compact: compact,
                title: '插件',
                children: [
                  ListTile(
                    leading: const Icon(LucideIcons.puzzle),
                    title: const Text('插件管理'),
                    subtitle: const Text('审查与安装第三方插件'),
                    trailing: const Icon(LucideIcons.chevronRight),
                    onTap: () => Navigator.pushNamed(context, '/plugins'),
                  ),
                ],
              ),
              SettingsSection(
                compact: compact,
                title: '关于',
                children: const [
                  ListTile(
                    leading: Icon(LucideIcons.info),
                    title: Text('XiYuan Mailbox'),
                    subtitle: Text('V3.5.3 "Pearl" — 潮汐之源\nRust 宿主机 · Flutter'),
                  ),
                  ListTile(
                    leading: Icon(LucideIcons.radio),
                    title: Text('架构'),
                    subtitle: Text('Rust EventBus → frb Stream → Flutter'),
                  ),
                ],
              ),
              const SizedBox(height: 32),
            ],
          );
        },
      ),
    );
  }
}

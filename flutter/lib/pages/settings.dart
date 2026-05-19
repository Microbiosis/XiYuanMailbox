/// 设置页面
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/theme_notifier.dart';
import '../bridge/api.dart';
import '../utils/breakpoints.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  AccountInfo? _account;
  bool _loadingAccount = false;
  bool _notificationsEnabled = true;
  String _language = 'zh_CN';

  @override
  void initState() {
    super.initState();
    _loadAccount();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _notificationsEnabled = prefs.getBool('notifications') ?? true;
        _language = prefs.getString('language') ?? 'zh_CN';
      });
    }
  }

  Future<void> _setNotification(bool v) async {
    setState(() => _notificationsEnabled = v);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('notifications', v);
  }

  Future<void> _setLanguage(String v) async {
    setState(() => _language = v);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('language', v);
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

    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: LayoutBuilder(
        builder: (ctx, constraints) {
          final hPadding = Breakpoints.horizontalPadding(context);
          final compact = constraints.maxWidth < 400;
          return ListView(
            padding: EdgeInsets.symmetric(horizontal: hPadding),
            children: [
              _section(compact, '账户', [
                ListTile(
                  leading: const Icon(Icons.person),
                  title: const Text('账户管理'),
                  subtitle: _loadingAccount
                      ? const Text('加载中...')
                      : _account != null
                          ? Text(
                              '${_account!.name} · ${_account!.email} · ${_account!.provider}')
                          : const Text('添加 IMAP/SMTP 账户'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.pushNamed(context, '/account'),
                ),
                ListTile(
                  leading: const Icon(Icons.key),
                  title: const Text('安全与加密'),
                  subtitle: const Text('E2EE · PGP · TLS 1.2/1.3'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _showSecurityInfo(context),
                ),
              ]),
              _section(compact, '外观与语言', [
                SwitchListTile(
                  secondary: const Icon(Icons.dark_mode),
                  title: const Text('深色模式'),
                  value: themeNotifier.isDark,
                  onChanged: (_) => themeNotifier.toggle(),
                ),
                ListTile(
                  leading: const Icon(Icons.language),
                  title: const Text('界面语言'),
                  subtitle: Text(_language == 'zh_CN' ? '简体中文' : 'English'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _showLanguagePicker(context),
                ),
              ]),
              _section(compact, '通知', [
                SwitchListTile(
                  secondary: const Icon(Icons.notifications),
                  title: const Text('桌面通知'),
                  subtitle: const Text('新邮件到达时弹出通知'),
                  value: _notificationsEnabled,
                  onChanged: (v) => _setNotification(v),
                ),
              ]),
              _section(compact, '存储', [
                const ListTile(
                  leading: Icon(Icons.storage),
                  title: Text('数据存储'),
                  subtitle: Text('SQLite (WAL 模式) · Maildir · 本地优先'),
                ),
                ListTile(
                  leading: const Icon(Icons.cached),
                  title: const Text('缓存管理'),
                  subtitle: const Text('LRU 缓存 · 自动清理'),
                  onTap: () => _showCacheInfo(context),
                ),
              ]),
              _section(compact, '插件', [
                ListTile(
                  leading: const Icon(Icons.extension),
                  title: const Text('插件管理'),
                  subtitle: const Text('审查与安装第三方插件'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.pushNamed(context, '/plugins'),
                ),
              ]),
              _section(compact, '关于', [
                const ListTile(
                  leading: Icon(Icons.info),
                  title: Text('XiYuan Mailbox'),
                  subtitle: Text(
                      'V3.4.0 "Coral" — 潮汐之源\nRust 宿主机 · Lua 5.5 · Flutter'),
                ),
                const ListTile(
                  leading: Icon(Icons.sensors),
                  title: Text('架构'),
                  subtitle: Text('Rust EventBus → frb Stream → Flutter'),
                ),
              ]),
              const SizedBox(height: 32),
            ],
          );
        },
      ),
    );
  }

  void _showSecurityInfo(BuildContext ctx) {
    showDialog<void>(
      context: ctx,
      builder: (ctx) => AlertDialog(
        title: const Text('安全与加密'),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _InfoRow('TLS', 'rustls 0.23 (ring) — TLS 1.2/1.3'),
            SizedBox(height: 8),
            _InfoRow('E2EE', 'PGP + 密码加密 + 密钥交换 (ECDH)'),
            SizedBox(height: 8),
            _InfoRow('存储', 'AES-256-GCM 加密密钥库'),
            SizedBox(height: 8),
            _InfoRow('插件', '四级安全管道 — 沙箱隔离'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('关闭'),
          ),
        ],
      ),
    );
  }

  void _showLanguagePicker(BuildContext ctx) {
    showDialog<void>(
      context: ctx,
      builder: (ctx) => SimpleDialog(
        title: const Text('选择语言'),
        children: [
          ListTile(
            title: const Text('简体中文 (zh_CN)'),
            leading: Icon(
              _language == 'zh_CN'
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
              color: _language == 'zh_CN' ? Colors.blue : null,
            ),
            onTap: () {
              _setLanguage('zh_CN');
              Navigator.pop(ctx);
            },
          ),
          ListTile(
            title: const Text('English (en_US)'),
            leading: Icon(
              _language == 'en_US'
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
              color: _language == 'en_US' ? Colors.blue : null,
            ),
            onTap: () {
              _setLanguage('en_US');
              Navigator.pop(ctx);
            },
          ),
        ],
      ),
    );
  }

  void _showCacheInfo(BuildContext ctx) {
    ScaffoldMessenger.of(ctx).showSnackBar(
      const SnackBar(content: Text('缓存管理：LRU 策略自动淘汰 · 最大 1000 条目')),
    );
  }

  Widget _section(bool compact, String title, List<Widget> children) {
    final edgePad = compact ? 8.0 : 16.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(edgePad, 16, edgePad, 8),
          child: Text(title,
              style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Colors.blue)),
        ),
        ...children,
        const Divider(),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  const _InfoRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
            width: 56,
            child: Text(label,
                style: const TextStyle(
                    fontWeight: FontWeight.bold, color: Colors.blue))),
        Expanded(child: Text(value)),
      ],
    );
  }
}

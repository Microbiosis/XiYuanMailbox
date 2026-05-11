/// 设置页面
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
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
                          : const Text('点击加载账户信息'),
                  onTap: () => Navigator.pushNamed(context, '/account'),
                ),
                ListTile(
                  leading: const Icon(Icons.key),
                  title: const Text('安全与加密'),
                  subtitle: const Text('E2EE · PGP · TLS 1.2/1.3'),
                  trailing: const Icon(Icons.shield, color: Colors.green),
                  onTap: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text('TLS: rustls 0.23 (ring) | 端到端加密待配置')),
                    );
                  },
                ),
              ]),
              _section(compact, '外观', [
                SwitchListTile(
                  secondary: const Icon(Icons.dark_mode),
                  title: const Text('深色模式'),
                  value: themeNotifier.isDark,
                  onChanged: (_) => themeNotifier.toggle(),
                ),
              ]),
              _section(compact, '插件', [
                ListTile(
                  leading: const Icon(Icons.extension),
                  title: const Text('插件管理'),
                  subtitle: const Text('审查与安装第三方插件'),
                  onTap: () => Navigator.pushNamed(context, '/plugins'),
                ),
              ]),
              _section(compact, '事件总线', [
                const ListTile(
                  leading: Icon(Icons.sensors),
                  title: Text('事件流状态'),
                  subtitle: Text('Rust EventBus → frb Stream → 自动刷新'),
                  trailing:
                      Icon(Icons.check_circle, color: Colors.green, size: 20),
                ),
              ]),
              _section(compact, '关于', [
                const ListTile(
                  leading: Icon(Icons.info),
                  title: Text('XiYuan Mailbox'),
                  subtitle:
                      Text('V3.4.0 "Coral"\nRust 宿主机 · Lua 5.5 · Flutter'),
                ),
              ]),
            ],
          );
        },
      ),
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

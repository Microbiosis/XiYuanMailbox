/// 账户配置页面 — IMAP/SMTP 设置向导
library;

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../tokens/design_tokens.dart';
import '../utils/breakpoints.dart';
import '../services/account_service.dart';

class AccountConfigPage extends StatefulWidget {
  const AccountConfigPage({super.key});

  @override
  State<AccountConfigPage> createState() => _AccountConfigPageState();
}

class _AccountConfigPageState extends State<AccountConfigPage> {
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _imapHostCtrl = TextEditingController(text: 'imap.');
  final _imapPortCtrl = TextEditingController(text: '993');
  final _smtpHostCtrl = TextEditingController(text: 'smtp.');
  final _smtpPortCtrl = TextEditingController(text: '465');
  final _passwordCtrl = TextEditingController();
  bool _useTls = true;
  bool _testing = false;
  String? _testResult;

  // 常用邮箱预设
  static const _providers = {
    'Gmail': {
      'imap': 'imap.gmail.com',
      'imap_port': '993',
      'smtp': 'smtp.gmail.com',
      'smtp_port': '465',
    },
    'Outlook': {
      'imap': 'outlook.office365.com',
      'imap_port': '993',
      'smtp': 'smtp.office365.com',
      'smtp_port': '587',
    },
    'QQ邮箱': {
      'imap': 'imap.qq.com',
      'imap_port': '993',
      'smtp': 'smtp.qq.com',
      'smtp_port': '465',
    },
    '163邮箱': {
      'imap': 'imap.163.com',
      'imap_port': '993',
      'smtp': 'smtp.163.com',
      'smtp_port': '465',
    },
    '自定义': {'imap': '', 'imap_port': '993', 'smtp': '', 'smtp_port': '465'},
  };
  String _selectedProvider = 'Gmail';

  @override
  void initState() {
    super.initState();
    _applyProvider(_selectedProvider);
  }

  void _applyProvider(String name) {
    final p = _providers[name]!;
    setState(() {
      _selectedProvider = name;
      _imapHostCtrl.text = p['imap']!;
      _imapPortCtrl.text = p['imap_port']!;
      _smtpHostCtrl.text = p['smtp']!;
      _smtpPortCtrl.text = p['smtp_port']!;
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _imapHostCtrl.dispose();
    _imapPortCtrl.dispose();
    _smtpHostCtrl.dispose();
    _smtpPortCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveAccount() async {
    if (_emailCtrl.text.isEmpty || _passwordCtrl.text.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('请填写邮箱地址和密码')));
      }
      return;
    }
    try {
      final result = await AccountService.save(
        name:
            _nameCtrl.text.isEmpty
                ? _emailCtrl.text.split('@').first
                : _nameCtrl.text,
        email: _emailCtrl.text,
        password: _passwordCtrl.text,
        imapHost: _imapHostCtrl.text,
        imapPort: int.tryParse(_imapPortCtrl.text) ?? 993,
        smtpHost: _smtpHostCtrl.text,
        smtpPort: int.tryParse(_smtpPortCtrl.text) ?? 465,
      );
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('账户 ${result.email} 已保存')));
        Navigator.pop(context, result);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('保存失败，请检查输入后重试')));
      }
    }
  }

  Future<void> _testConnection() async {
    setState(() {
      _testing = true;
      _testResult = null;
    });
    try {
      final account = await AccountService.save(
        name:
            _nameCtrl.text.isEmpty
                ? _emailCtrl.text.split('@').first
                : _nameCtrl.text,
        email: _emailCtrl.text,
        password: _passwordCtrl.text,
        imapHost: _imapHostCtrl.text,
        imapPort: int.tryParse(_imapPortCtrl.text) ?? 993,
        smtpHost: _smtpHostCtrl.text,
        smtpPort: int.tryParse(_smtpPortCtrl.text) ?? 465,
      );
      final result = await AccountService.testConnection(account.id);
      if (mounted) {
        setState(() {
          _testing = false;
          if (result.imapOk && result.smtpOk) {
            _testResult = 'IMAP 和 SMTP 连接均成功';
          } else {
            final parts = <String>[];
            if (!result.imapOk) parts.add('IMAP: ${result.imapMessage}');
            if (!result.smtpOk) parts.add('SMTP: ${result.smtpMessage}');
            _testResult = parts.join('\n');
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _testing = false;
          _testResult = '连接测试失败，请检查服务器配置';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final compact = !Breakpoints.isDesktop(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('添加账户'),
        actions: [TextButton(onPressed: _saveAccount, child: const Text('保存'))],
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 16 : 48,
          vertical: 16,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 邮箱提供商预设
              const Text(
                '邮箱提供商',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children:
                    _providers.keys.map((name) {
                      return ChoiceChip(
                        label: Text(name),
                        selected: _selectedProvider == name,
                        onSelected: (_) => _applyProvider(name),
                      );
                    }).toList(),
              ),
              const SizedBox(height: 20),

              // 基本信息
              TextField(
                controller: _nameCtrl,
                decoration: const InputDecoration(
                  labelText: '显示名称',
                  hintText: '张三',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(LucideIcons.user),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _emailCtrl,
                decoration: const InputDecoration(
                  labelText: '邮箱地址',
                  hintText: 'user@example.com',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(LucideIcons.mail),
                ),
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _passwordCtrl,
                decoration: const InputDecoration(
                  labelText: '密码 / 应用专用密码',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(LucideIcons.lock),
                ),
                obscureText: true,
              ),
              const SizedBox(height: 24),

              // IMAP 设置
              const Text(
                '接收服务器 (IMAP)',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: TextField(
                      controller: _imapHostCtrl,
                      decoration: const InputDecoration(
                        labelText: 'IMAP 服务器',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 1,
                    child: TextField(
                      controller: _imapPortCtrl,
                      decoration: const InputDecoration(
                        labelText: '端口',
                        border: OutlineInputBorder(),
                      ),
                      keyboardType: TextInputType.number,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // SMTP 设置
              const Text(
                '发送服务器 (SMTP)',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: TextField(
                      controller: _smtpHostCtrl,
                      decoration: const InputDecoration(
                        labelText: 'SMTP 服务器',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 1,
                    child: TextField(
                      controller: _smtpPortCtrl,
                      decoration: const InputDecoration(
                        labelText: '端口',
                        border: OutlineInputBorder(),
                      ),
                      keyboardType: TextInputType.number,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // TLS 开关
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('使用 SSL/TLS 加密'),
                subtitle: const Text('IMAP 993 / SMTP 465 默认启用'),
                value: _useTls,
                onChanged: (v) => setState(() => _useTls = v),
              ),
              const SizedBox(height: 20),

              // 测试按钮
              FilledButton.icon(
                onPressed: _testing ? null : _testConnection,
                icon:
                    _testing
                        ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.white,
                          ),
                        )
                        : const Icon(LucideIcons.wifi),
                label: const Text('测试连接'),
              ),
              if (_testResult != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.primaryBg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      const Icon(LucideIcons.info, color: AppColors.primary),
                      const SizedBox(width: 8),
                      Expanded(child: Text(_testResult!)),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

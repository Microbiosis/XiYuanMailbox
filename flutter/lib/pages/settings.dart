/// 设置页面
library;

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../services/theme_notifier.dart';
import '../services/locale_notifier.dart';
import '../tokens/design_tokens.dart';
import '../bridge/api.dart';
import '../services/ai_service.dart';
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

  @override
  void initState() {
    super.initState();
    _loadAccount();
  }

  Future<void> _setNotification(bool v) async {
    setState(() => _notificationsEnabled = v);
    // 通知偏好暂存本地，后续可迁至 LocaleNotifier 同级 service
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
    final currentLocale = localeNotifier.locale;
    final languageLabel =
        currentLocale.languageCode == 'zh' ? '简体中文' : 'English';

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
              ]),
              _section(compact, 'AI 助手', [
                ListTile(
                  leading: const Icon(LucideIcons.brain),
                  title: const Text('AI 配置'),
                  subtitle: const Text('Ollama / OpenAI / DeepSeek'),
                  trailing: const Icon(LucideIcons.chevronRight),
                  onTap: () => _showAiConfig(context),
                ),
              ]),
              _section(compact, '外观与语言', [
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
                  onTap: () => _showLanguagePicker(context, localeNotifier),
                ),
              ]),
              _section(compact, '通知', [
                SwitchListTile(
                  secondary: const Icon(LucideIcons.bell),
                  title: const Text('桌面通知'),
                  subtitle: const Text('新邮件到达时弹出通知'),
                  value: _notificationsEnabled,
                  onChanged: (v) => _setNotification(v),
                ),
              ]),
              _section(compact, '存储', [
                const ListTile(
                  leading: Icon(LucideIcons.database),
                  title: Text('数据存储'),
                  subtitle: Text('redb (MVCC) · Tantivy · Maildir · 本地优先'),
                ),
                ListTile(
                  leading: const Icon(LucideIcons.hardDrive),
                  title: const Text('缓存管理'),
                  subtitle: const Text('LRU 缓存 · 自动清理'),
                  onTap: () => _showCacheInfo(context),
                ),
              ]),
              _section(compact, '插件', [
                ListTile(
                  leading: const Icon(LucideIcons.puzzle),
                  title: const Text('插件管理'),
                  subtitle: const Text('审查与安装第三方插件'),
                  trailing: const Icon(LucideIcons.chevronRight),
                  onTap: () => Navigator.pushNamed(context, '/plugins'),
                ),
              ]),
              _section(compact, '关于', [
                const ListTile(
                  leading: Icon(LucideIcons.info),
                  title: Text('XiYuan Mailbox'),
                  subtitle: Text(
                    'V3.5.2 "Pearl" — 潮汐之源\nRust 宿主机 · Lua 5.5 · Flutter',
                  ),
                ),
                const ListTile(
                  leading: Icon(LucideIcons.radio),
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

  void _showAiConfig(BuildContext ctx) {
    final endpointCtrl = TextEditingController(text: 'http://localhost:11434');
    final apiKeyCtrl = TextEditingController();
    final modelCtrl = TextEditingController();
    String? privacyLevel;
    bool saving = false;

    showDialog<void>(
      context: ctx,
      builder:
          (ctx) => StatefulBuilder(
            builder:
                (ctx, setDialogState) => AlertDialog(
                  title: const Text('AI 配置'),
                  content: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '填写 AI 服务地址，协议自动识别，信任等级自动判定。',
                          style: TextStyle(
                            color: AppColors.gray500,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: endpointCtrl,
                          decoration: const InputDecoration(
                            labelText: '服务地址',
                            hintText:
                                'http://localhost:11434 或 https://api.openai.com',
                            border: OutlineInputBorder(),
                            prefixIcon: Icon(LucideIcons.brain),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: apiKeyCtrl,
                          decoration: const InputDecoration(
                            labelText: 'API Key（可选，本地服务不需要）',
                            border: OutlineInputBorder(),
                            prefixIcon: Icon(LucideIcons.keyRound),
                          ),
                          obscureText: true,
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: modelCtrl,
                          decoration: const InputDecoration(
                            labelText: '模型（可选，留空用默认）',
                            hintText: 'llama3 / gpt-4o-mini / deepseek-chat',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        if (privacyLevel != null) ...[
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color:
                                  privacyLevel == 'Trusted'
                                      ? Colors.green.withValues(alpha: 0.1)
                                      : Colors.orange.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  privacyLevel == 'Trusted'
                                      ? LucideIcons.shieldCheck
                                      : LucideIcons.alertTriangle,
                                  size: 18,
                                  color:
                                      privacyLevel == 'Trusted'
                                          ? Colors.green
                                          : Colors.orange,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    privacyLevel == 'Trusted'
                                        ? '你的服务，数据安全'
                                        : '第三方服务，数据将发送到外部',
                                    style: const TextStyle(fontSize: 13),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('取消'),
                    ),
                    FilledButton(
                      onPressed:
                          saving
                              ? null
                              : () async {
                                if (endpointCtrl.text.isEmpty) return;
                                setDialogState(() => saving = true);
                                try {
                                  final result = await AiService.setup(
                                    endpoint: endpointCtrl.text,
                                    apiKey:
                                        apiKeyCtrl.text.isEmpty
                                            ? null
                                            : apiKeyCtrl.text,
                                    model:
                                        modelCtrl.text.isEmpty
                                            ? null
                                            : modelCtrl.text,
                                  );
                                  setDialogState(() {
                                    saving = false;
                                    privacyLevel = result.privacyLevel;
                                  });
                                  // 如果是 cloud 等级，需要用户确认
                                  if (result.privacyLevel == 'ThirdParty' &&
                                      !result.privacyConfirmed) {
                                    if (ctx.mounted) {
                                      final confirm = await showDialog<bool>(
                                        context: ctx,
                                        builder:
                                            (ctx2) => AlertDialog(
                                              title: const Text('隐私风险确认'),
                                              content: Text(
                                                '邮件内容将发送到 ${result.endpoint}（${result.model}）。\n\n'
                                                '建议：\n'
                                                '• 仅对非敏感邮件使用 AI 功能\n'
                                                '• 或使用本地 AI 服务（Ollama）\n'
                                                '• 或使用你自己的服务器',
                                              ),
                                              actions: [
                                                TextButton(
                                                  onPressed:
                                                      () => Navigator.pop(
                                                        ctx2,
                                                        false,
                                                      ),
                                                  child: const Text('取消'),
                                                ),
                                                FilledButton(
                                                  onPressed:
                                                      () => Navigator.pop(
                                                        ctx2,
                                                        true,
                                                      ),
                                                  child: const Text(
                                                    '确认风险，继续使用',
                                                  ),
                                                ),
                                              ],
                                            ),
                                      );
                                      if (confirm == true) {
                                        await AiService.confirmPrivacy();
                                      }
                                    }
                                  }
                                  if (ctx.mounted) Navigator.pop(ctx);
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'AI 配置已保存（${result.privacyLevel}）',
                                        ),
                                      ),
                                    );
                                  }
                                } catch (e) {
                                  setDialogState(() => saving = false);
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text('配置失败: $e')),
                                    );
                                  }
                                }
                              },
                      child:
                          saving
                              ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                              : const Text('保存'),
                    ),
                  ],
                ),
          ),
    );
  }

  void _showLanguagePicker(BuildContext ctx, LocaleNotifier localeNotifier) {
    final currentLocale = localeNotifier.locale;
    showDialog<void>(
      context: ctx,
      builder:
          (ctx) => SimpleDialog(
            title: const Text('选择语言'),
            children: [
              ListTile(
                title: const Text('简体中文 (zh_CN)'),
                leading: Icon(
                  currentLocale == const Locale('zh', 'CN')
                      ? LucideIcons.checkCircle
                      : LucideIcons.circle,
                  color:
                      currentLocale == const Locale('zh', 'CN')
                          ? AppColors.primary
                          : null,
                ),
                onTap: () {
                  localeNotifier.setLocale(const Locale('zh', 'CN'));
                  Navigator.pop(ctx);
                },
              ),
              ListTile(
                title: const Text('English (en_US)'),
                leading: Icon(
                  currentLocale == const Locale('en', 'US')
                      ? LucideIcons.checkCircle
                      : LucideIcons.circle,
                  color:
                      currentLocale == const Locale('en', 'US')
                          ? AppColors.primary
                          : null,
                ),
                onTap: () {
                  localeNotifier.setLocale(const Locale('en', 'US'));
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
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: AppColors.primary,
            ),
          ),
        ),
        ...children,
        const Divider(),
      ],
    );
  }
}

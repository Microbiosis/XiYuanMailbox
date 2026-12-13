/// AI 配置对话框（自持并释放 controller）
library;

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../services/ai_service.dart';
import '../../../tokens/design_tokens.dart';

Future<void> showAiConfigDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => const AiConfigDialog(),
  );
}

class AiConfigDialog extends StatefulWidget {
  const AiConfigDialog({super.key});

  @override
  State<AiConfigDialog> createState() => _AiConfigDialogState();
}

class _AiConfigDialogState extends State<AiConfigDialog> {
  final _endpointCtrl = TextEditingController(text: 'http://localhost:11434');
  final _apiKeyCtrl = TextEditingController();
  final _modelCtrl = TextEditingController();
  String? _privacyLevel;
  bool _saving = false;

  @override
  void dispose() {
    _endpointCtrl.dispose();
    _apiKeyCtrl.dispose();
    _modelCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_endpointCtrl.text.isEmpty) return;
    setState(() => _saving = true);
    try {
      final result = await AiService.setup(
        endpoint: _endpointCtrl.text,
        apiKey: _apiKeyCtrl.text.isEmpty ? null : _apiKeyCtrl.text,
        model: _modelCtrl.text.isEmpty ? null : _modelCtrl.text,
      );
      if (!mounted) return;
      setState(() {
        _saving = false;
        _privacyLevel = result.privacyLevel;
      });

      // 第三方服务需要用户确认隐私风险
      if (result.privacyLevel == 'ThirdParty' && !result.privacyConfirmed) {
        final confirm = await _confirmPrivacy(result.endpoint, result.model);
        if (confirm == true) await AiService.confirmPrivacy();
      }

      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('AI 配置已保存（${result.privacyLevel}）')),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('配置失败，请重试')));
    }
  }

  Future<bool?> _confirmPrivacy(String endpoint, String model) {
    return showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: const Text('隐私风险确认'),
            content: Text(
              '邮件内容将发送到 $endpoint（$model）。\n\n'
              '建议：\n'
              '• 仅对非敏感邮件使用 AI 功能\n'
              '• 或使用本地 AI 服务（Ollama）\n'
              '• 或使用你自己的服务器',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('取消'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('确认风险，继续使用'),
              ),
            ],
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final trusted = _privacyLevel == 'Trusted';
    return AlertDialog(
      title: const Text('AI 配置'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '填写 AI 服务地址，协议自动识别，信任等级自动判定。',
              style: TextStyle(color: AppColors.gray500, fontSize: 13),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _endpointCtrl,
              decoration: const InputDecoration(
                labelText: '服务地址',
                hintText: 'http://localhost:11434 或 https://api.openai.com',
                border: OutlineInputBorder(),
                prefixIcon: Icon(LucideIcons.brain),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _apiKeyCtrl,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'API Key（可选，本地服务不需要）',
                border: OutlineInputBorder(),
                prefixIcon: Icon(LucideIcons.keyRound),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _modelCtrl,
              decoration: const InputDecoration(
                labelText: '模型（可选，留空用默认）',
                hintText: 'llama3 / gpt-4o-mini / deepseek-chat',
                border: OutlineInputBorder(),
              ),
            ),
            if (_privacyLevel != null) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: (trusted ? Colors.green : Colors.orange).withValues(
                    alpha: 0.1,
                  ),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(
                      trusted
                          ? LucideIcons.shieldCheck
                          : LucideIcons.alertTriangle,
                      size: 18,
                      color: trusted ? Colors.green : Colors.orange,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        trusted ? '你的服务，数据安全' : '第三方服务，数据将发送到外部',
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
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child:
              _saving
                  ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                  : const Text('保存'),
        ),
      ],
    );
  }
}

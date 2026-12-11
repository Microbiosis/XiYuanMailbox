/// 添加仓库对话框（自持 controller）
library;

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../../services/plugin_store_service.dart';
import '../../../tokens/design_tokens.dart';

Future<void> showAddRepoDialog(BuildContext context) {
  final store = context.read<PluginStoreService>();
  return showDialog<void>(
    context: context,
    builder: (_) => _AddRepoDialog(store: store),
  );
}

class _AddRepoDialog extends StatefulWidget {
  final PluginStoreService store;

  const _AddRepoDialog({required this.store});

  @override
  State<_AddRepoDialog> createState() => _AddRepoDialogState();
}

class _AddRepoDialogState extends State<_AddRepoDialog> {
  final _urlCtrl = TextEditingController();
  final _ownerCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _branchCtrl = TextEditingController(text: 'main');
  final _baseUrlCtrl = TextEditingController(text: 'https://api.github.com');
  bool _advanced = false;

  @override
  void dispose() {
    _urlCtrl.dispose();
    _ownerCtrl.dispose();
    _nameCtrl.dispose();
    _branchCtrl.dispose();
    _baseUrlCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit(BuildContext dialogContext) async {
    final store = widget.store;
    final pageContext = Navigator.of(dialogContext).context;
    Navigator.pop(dialogContext);
    bool ok;
    if (!_advanced) {
      ok = await store.addRepoFromUrl(_urlCtrl.text.trim());
    } else {
      final owner = _ownerCtrl.text.trim();
      final name = _nameCtrl.text.trim();
      if (owner.isEmpty || name.isEmpty) return;
      final branch = _branchCtrl.text.trim();
      final baseUrl = _baseUrlCtrl.text.trim();
      ok = await store.addRepo(
        owner,
        name,
        branch: branch.isEmpty ? null : branch,
        baseUrl: baseUrl.isEmpty ? null : baseUrl,
      );
    }
    if (pageContext.mounted) {
      ScaffoldMessenger.of(pageContext).showSnackBar(
        SnackBar(
          content: Text(ok ? '仓库已添加' : '添加失败: ${store.error}'),
          backgroundColor: ok ? AppColors.success : AppColors.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('添加仓库'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!_advanced) ...[
              TextField(
                controller: _urlCtrl,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: '仓库地址',
                  hintText: 'https://github.com/owner/repo',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(LucideIcons.link),
                ),
              ),
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => setState(() => _advanced = true),
                  child: const Text(
                    '手动填写字段',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ),
            ] else ...[
              TextField(
                controller: _ownerCtrl,
                decoration: const InputDecoration(
                  labelText: 'Owner（用户/组织）',
                  hintText: 'Microbiosis',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _nameCtrl,
                decoration: const InputDecoration(
                  labelText: '仓库名',
                  hintText: 'my-plugins',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _branchCtrl,
                decoration: const InputDecoration(
                  labelText: '分支',
                  hintText: 'main',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _baseUrlCtrl,
                decoration: const InputDecoration(
                  labelText: 'API 地址',
                  hintText: 'https://api.github.com',
                  border: OutlineInputBorder(),
                  helperText: 'GitHub 默认，自建服务器填 Gitea/Forgejo 地址',
                  helperMaxLines: 2,
                ),
              ),
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => setState(() => _advanced = false),
                  child: const Text(
                    '粘贴链接',
                    style: TextStyle(fontSize: 12),
                  ),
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
          onPressed: () => _submit(context),
          child: const Text('添加'),
        ),
      ],
    );
  }
}

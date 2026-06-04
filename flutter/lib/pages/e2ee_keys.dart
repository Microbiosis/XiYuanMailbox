/// PGP 密钥管理页面 — 生成、导入、导出、删除 PGP 密钥
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../bridge/api/e2ee.dart';
import '../tokens/design_tokens.dart';

class E2EEKeysPage extends StatefulWidget {
  const E2EEKeysPage({super.key});

  @override
  State<E2EEKeysPage> createState() => _E2EEKeysPageState();
}

class _E2EEKeysPageState extends State<E2EEKeysPage> {
  List<E2EEKeyInfo> _keys = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadKeys();
  }

  Future<void> _loadKeys() async {
    setState(() => _loading = true);
    try {
      _keys = await apiE2EeListKeys();
    } catch (_) {
      _keys = [];
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('PGP 密钥管理'),
        actions: [
          IconButton(
            icon: const Icon(LucideIcons.plus),
            tooltip: '生成密钥对',
            onPressed: _showGenerateDialog,
          ),
          IconButton(
            icon: const Icon(LucideIcons.download),
            tooltip: '导入公钥',
            onPressed: _showImportDialog,
          ),
        ],
      ),
      body:
          _loading
              ? const Center(child: CircularProgressIndicator())
              : _keys.isEmpty
              ? _buildEmptyState()
              : RefreshIndicator(
                onRefresh: _loadKeys,
                child: ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _keys.length,
                  itemBuilder: (_, i) => _buildKeyCard(_keys[i]),
                ),
              ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            LucideIcons.shieldCheck,
            size: 64,
            color: AppColors.gray400,
          ),
          const SizedBox(height: 16),
          const Text(
            '暂无 PGP 密钥',
            style: TextStyle(fontSize: 16, color: AppColors.gray500),
          ),
          const SizedBox(height: 8),
          const Text(
            '生成密钥对以启用端到端加密邮件',
            style: TextStyle(color: AppColors.gray400),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _showGenerateDialog,
            icon: const Icon(LucideIcons.plus),
            label: const Text('生成密钥对'),
          ),
        ],
      ),
    );
  }

  Widget _buildKeyCard(E2EEKeyInfo key) {
    final isPrivate = key.keyType == 'private';
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: Icon(
          isPrivate ? LucideIcons.shieldCheck : LucideIcons.keyRound,
          color: key.isActive ? AppColors.primary : AppColors.gray500,
        ),
        title: Text(key.userId),
        subtitle: Text(
          '${key.algorithm} · ${key.fingerprint.substring(0, 16)}...',
          style: const TextStyle(fontSize: 12),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (key.isActive)
              const Chip(
                label: Text('活跃', style: TextStyle(fontSize: 11)),
                visualDensity: VisualDensity.compact,
              ),
            PopupMenuButton<String>(
              itemBuilder:
                  (_) => [
                    if (isPrivate)
                      const PopupMenuItem(value: 'export', child: Text('导出公钥')),
                    const PopupMenuItem(value: 'copy_fp', child: Text('复制指纹')),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Text('删除', style: TextStyle(color: Colors.red)),
                    ),
                  ],
              onSelected: (action) => _handleAction(action, key),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleAction(String action, E2EEKeyInfo key) async {
    switch (action) {
      case 'export':
        _exportPublicKey(key.fingerprint);
      case 'copy_fp':
        await Clipboard.setData(ClipboardData(text: key.fingerprint));
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('指纹已复制')));
        }
      case 'delete':
        _confirmDelete(key);
    }
  }

  Future<void> _exportPublicKey(String fingerprint) async {
    try {
      final armored = await apiE2EeExportPublicKey(fingerprint: fingerprint);
      if (mounted) {
        showDialog<void>(
          context: context,
          builder:
              (ctx) => AlertDialog(
                title: const Text('公钥'),
                content: SingleChildScrollView(
                  child: SelectableText(
                    armored,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11,
                    ),
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: armored));
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    child: const Text('复制'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('关闭'),
                  ),
                ],
              ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('导出失败，请重试')));
      }
    }
  }

  void _confirmDelete(E2EEKeyInfo key) {
    showDialog<void>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: const Text('删除密钥'),
            content: Text('确定删除 ${key.userId} 的密钥？此操作不可恢复。'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('取消'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: AppColors.error),
                onPressed: () async {
                  Navigator.pop(ctx);
                  try {
                    await apiE2EeDeleteKey(fingerprint: key.fingerprint);
                    await _loadKeys();
                  } catch (e) {
                    if (mounted) {
                      ScaffoldMessenger.of(
                        context,
                      ).showSnackBar(const SnackBar(content: Text('删除失败，请重试')));
                    }
                  }
                },
                child: const Text('删除'),
              ),
            ],
          ),
    );
  }

  void _showGenerateDialog() {
    final userIdCtrl = TextEditingController();
    final passphraseCtrl = TextEditingController();
    bool generating = false;

    showDialog<void>(
      context: context,
      builder:
          (ctx) => StatefulBuilder(
            builder:
                (ctx, setDialogState) => AlertDialog(
                  title: const Text('生成 PGP 密钥对'),
                  content: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'RSA-4096 算法，适用于邮件加密',
                          style: TextStyle(
                            color: AppColors.gray500,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: userIdCtrl,
                          decoration: const InputDecoration(
                            labelText: '用户 ID',
                            hintText: 'Alice <alice@example.com>',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: passphraseCtrl,
                          decoration: const InputDecoration(
                            labelText: '密码短语',
                            hintText: '用于保护私钥',
                            border: OutlineInputBorder(),
                          ),
                          obscureText: true,
                        ),
                      ],
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: generating ? null : () => Navigator.pop(ctx),
                      child: const Text('取消'),
                    ),
                    FilledButton(
                      onPressed:
                          generating
                              ? null
                              : () async {
                                if (userIdCtrl.text.isEmpty ||
                                    passphraseCtrl.text.isEmpty) {
                                  return;
                                }
                                setDialogState(() => generating = true);
                                try {
                                  await apiE2EeGenerateKeypair(
                                    userId: userIdCtrl.text,
                                    passphrase: passphraseCtrl.text,
                                  );
                                  if (ctx.mounted) Navigator.pop(ctx);
                                  await _loadKeys();
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('密钥对已生成')),
                                    );
                                  }
                                } catch (e) {
                                  setDialogState(() => generating = false);
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('生成失败，请重试')),
                                    );
                                  }
                                }
                              },
                      child:
                          generating
                              ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                              : const Text('生成'),
                    ),
                  ],
                ),
          ),
    );
  }

  void _showImportDialog() {
    final keyCtrl = TextEditingController();

    showDialog<void>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: const Text('导入公钥'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    '粘贴 PGP 公钥 (armored 格式)',
                    style: TextStyle(color: AppColors.gray500, fontSize: 13),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: keyCtrl,
                    decoration: const InputDecoration(
                      labelText: 'PGP 公钥',
                      hintText: '-----BEGIN PGP PUBLIC KEY BLOCK-----',
                      border: OutlineInputBorder(),
                    ),
                    maxLines: 8,
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('取消'),
              ),
              FilledButton(
                onPressed: () async {
                  if (keyCtrl.text.isEmpty) return;
                  try {
                    await apiE2EeImportPublicKey(armoredKey: keyCtrl.text);
                    if (ctx.mounted) Navigator.pop(ctx);
                    await _loadKeys();
                    if (mounted) {
                      ScaffoldMessenger.of(
                        context,
                      ).showSnackBar(const SnackBar(content: Text('公钥已导入')));
                    }
                  } catch (e) {
                    if (mounted) {
                      ScaffoldMessenger.of(
                        context,
                      ).showSnackBar(const SnackBar(content: Text('导入失败，请检查密钥格式')));
                    }
                  }
                },
                child: const Text('导入'),
              ),
            ],
          ),
    );
  }
}

/// 安装方式选择 + 输入安装对话框
library;

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../../services/plugin_store_service.dart';
import '../../../tokens/design_tokens.dart';
import '../widgets/install_option.dart';

Future<void> showInstallDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder:
        (ctx) => AlertDialog(
          title: const Text('安装插件'),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                InstallOption(
                  icon: LucideIcons.globe,
                  color: AppColors.primary,
                  title: '远程安装',
                  subtitle: '输入 URL，自动识别 .toml / .zip / Release',
                  onTap: () {
                    Navigator.pop(ctx);
                    showInputInstall(
                      context,
                      title: '远程安装',
                      hint:
                          'https://github.com/user/repo/releases/download/v1.0/plugin.toml',
                      icon: LucideIcons.globe,
                      description:
                          '输入插件 URL，系统自动下载并安装。\n'
                          '支持 .toml URL、.zip URL、GitHub Release URL。',
                      onSubmit:
                          (url) => context
                              .read<PluginStoreService>()
                              .installFromUrl(url),
                    );
                  },
                ),
                InstallOption(
                  icon: LucideIcons.folderOpen,
                  color: AppColors.success,
                  title: '本地安装',
                  subtitle: '输入路径，自动识别目录 / .zip / .toml',
                  onTap: () {
                    Navigator.pop(ctx);
                    showInputInstall(
                      context,
                      title: '本地安装',
                      hint: r'C:\Downloads\my-plugin.zip',
                      icon: LucideIcons.folderOpen,
                      description:
                          '输入本地文件或目录路径，系统自动识别格式并安装。\n'
                          '支持目录（含 plugin.toml + plugin.wasm）、.zip 压缩包。',
                      onSubmit:
                          (path) => context
                              .read<PluginStoreService>()
                              .installFromPath(path),
                    );
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('取消'),
            ),
          ],
        ),
  );
}

Future<void> showInputInstall(
  BuildContext context, {
  required String title,
  required String hint,
  required IconData icon,
  required String description,
  required Future<bool> Function(String input) onSubmit,
}) {
  return showDialog<void>(
    context: context,
    builder:
        (_) => _InputInstallDialog(
          title: title,
          hint: hint,
          icon: icon,
          description: description,
          onSubmit: onSubmit,
          store: context.read<PluginStoreService>(),
        ),
  );
}

class _InputInstallDialog extends StatefulWidget {
  final String title;
  final String hint;
  final IconData icon;
  final String description;
  final Future<bool> Function(String input) onSubmit;
  final PluginStoreService store;

  const _InputInstallDialog({
    required this.title,
    required this.hint,
    required this.icon,
    required this.description,
    required this.onSubmit,
    required this.store,
  });

  @override
  State<_InputInstallDialog> createState() => _InputInstallDialogState();
}

class _InputInstallDialogState extends State<_InputInstallDialog> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.description,
              style: const TextStyle(fontSize: 12, color: AppColors.gray400),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _ctrl,
              decoration: InputDecoration(
                hintText: widget.hint,
                border: const OutlineInputBorder(),
                prefixIcon: Icon(widget.icon),
              ),
              style: const TextStyle(fontSize: 13),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        FilledButton.icon(
          icon: const Icon(LucideIcons.download),
          label: const Text('安装'),
          onPressed: () async {
            final input = _ctrl.text.trim();
            if (input.isEmpty) return;
            final messenger = ScaffoldMessenger.of(context);
            Navigator.pop(context);
            final ok = await widget.onSubmit(input);
            messenger.showSnackBar(
              SnackBar(
                content: Text(ok ? '插件已安装' : '安装失败: ${widget.store.error}'),
                backgroundColor: ok ? AppColors.success : AppColors.error,
              ),
            );
          },
        ),
      ],
    );
  }
}

/// 插件详情视图
library;

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../services/plugin_store_service.dart';
import '../../tokens/design_tokens.dart';
import 'widgets/permission_chip.dart';
import 'widgets/risk_badge.dart';

class DetailView extends StatelessWidget {
  const DetailView({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<PluginStoreService>();
    final plugin = store.selectedPlugin;

    if (plugin == null) {
      return const Center(
        child: Text('未选择插件', style: TextStyle(color: AppColors.gray400)),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                child: Icon(
                  LucideIcons.puzzle,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      plugin.name,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (plugin.version != null)
                      Text(
                        'v${plugin.version}',
                        style: const TextStyle(color: AppColors.gray500),
                      ),
                  ],
                ),
              ),
              RiskBadge(level: plugin.riskLevel),
            ],
          ),
          const SizedBox(height: 16),
          _DetailRow('ID', plugin.id),
          if (plugin.author != null) _DetailRow('作者', plugin.author!),
          if (plugin.description != null && plugin.description!.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Text(
              '描述',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: AppColors.gray500,
              ),
            ),
            const SizedBox(height: 4),
            Text(plugin.description!),
          ],
          const SizedBox(height: 16),
          const Text(
            '申请权限',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: AppColors.gray500,
            ),
          ),
          const SizedBox(height: 8),
          if (plugin.permissions.isEmpty)
            const PermissionChip(
              label: '无特殊权限',
              icon: LucideIcons.check,
              color: AppColors.success,
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children:
                  plugin.permissions.map(PermissionChip.forPermission).toList(),
            ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed:
                      () => store.togglePlugin(plugin.id, !plugin.enabled),
                  icon: Icon(
                    plugin.enabled ? LucideIcons.pause : LucideIcons.play,
                  ),
                  label: Text(plugin.enabled ? '禁用' : '启用'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _confirmUninstall(context, plugin),
                  icon: const Icon(LucideIcons.trash2),
                  label: const Text('卸载'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.error,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _confirmUninstall(BuildContext context, PluginInfo plugin) {
    showDialog<void>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: Text('卸载「${plugin.name}」？'),
            content: const Text('此操作不可撤销，插件数据将被删除。'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('取消'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: AppColors.error),
                onPressed: () {
                  Navigator.pop(ctx);
                  context.read<PluginStoreService>().uninstallPlugin(plugin.id);
                },
                child: const Text('确认卸载'),
              ),
            ],
          ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _DetailRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          SizedBox(
            width: 60,
            child: Text(
              label,
              style: const TextStyle(color: AppColors.gray500, fontSize: 13),
            ),
          ),
          Expanded(child: Text(value, style: const TextStyle(fontSize: 13))),
        ],
      ),
    );
  }
}

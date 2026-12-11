/// 更新视图
library;

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../services/plugin_store_service.dart';
import '../../tokens/design_tokens.dart';

class UpdatesView extends StatelessWidget {
  const UpdatesView({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<PluginStoreService>();
    final updates = store.availableUpdates;

    if (store.loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (updates.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              LucideIcons.checkCircle,
              size: 64,
              color: AppColors.success,
            ),
            const SizedBox(height: 16),
            const Text(
              '所有插件已是最新版本',
              style: TextStyle(color: AppColors.gray400),
            ),
            const SizedBox(height: 12),
            TextButton.icon(
              icon: const Icon(LucideIcons.refreshCw, size: 14),
              label: const Text('检查更新', style: TextStyle(fontSize: 12)),
              onPressed: () => store.refreshUpdates(),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Text(
                '${updates.length} 个可用更新',
                style: const TextStyle(color: AppColors.warning),
              ),
              const Spacer(),
              TextButton.icon(
                icon: const Icon(LucideIcons.refreshCw, size: 14),
                label: const Text('刷新', style: TextStyle(fontSize: 12)),
                onPressed: () => store.refreshUpdates(),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            itemCount: updates.length,
            itemBuilder: (ctx, i) {
              final u = updates[i];
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.warning,
                    child: Icon(LucideIcons.arrowUp, color: AppColors.white),
                  ),
                  title: Text(u.pluginId),
                  subtitle: Text(
                    '${u.currentVersion} → ${u.latestVersion}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.warning,
                    ),
                  ),
                  trailing: FilledButton(
                    onPressed: () async {
                      final ok = await store.updatePlugin(
                        u.pluginId,
                        downloadUrl: u.downloadUrl,
                        releaseTag: u.releaseTag,
                      );
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              ok ? '${u.pluginId} 已更新' : '更新失败: ${store.error}',
                            ),
                            backgroundColor:
                                ok ? AppColors.success : AppColors.error,
                          ),
                        );
                      }
                    },
                    child: const Text('更新'),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

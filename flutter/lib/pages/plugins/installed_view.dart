/// 已安装视图
library;

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../services/plugin_store_service.dart';
import '../../tokens/design_tokens.dart';
import 'widgets/risk_badge.dart';

class InstalledView extends StatelessWidget {
  const InstalledView({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<PluginStoreService>();
    final plugins = store.installedPlugins;

    if (plugins.isEmpty) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.puzzle, size: 64, color: AppColors.gray200),
            SizedBox(height: 16),
            Text('暂无已安装插件', style: TextStyle(color: AppColors.gray400)),
            SizedBox(height: 8),
            Text(
              '从「发现」标签安装，或点击右下角 + 从本地安装',
              style: TextStyle(color: AppColors.gray400, fontSize: 12),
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
                '共 ${plugins.length} 个插件',
                style: const TextStyle(color: AppColors.gray500),
              ),
              const Spacer(),
              Text(
                '${store.enabledCount} 个已启用',
                style: const TextStyle(color: AppColors.success, fontSize: 12),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            itemCount: plugins.length,
            itemBuilder: (ctx, i) {
              final p = plugins[i];
              final scheme = Theme.of(context).colorScheme;
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor:
                        p.enabled ? scheme.primaryContainer : AppColors.gray100,
                    child: Icon(
                      LucideIcons.puzzle,
                      color: p.enabled ? scheme.primary : AppColors.gray400,
                    ),
                  ),
                  title: Text(
                    p.name,
                    style: TextStyle(
                      fontWeight: FontWeight.w500,
                      color: p.enabled ? null : AppColors.gray400,
                    ),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (p.description != null && p.description!.isNotEmpty)
                        Text(
                          p.description!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.gray500,
                          ),
                        ),
                      Row(
                        children: [
                          if (p.version != null)
                            Text(
                              'v${p.version}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.gray400,
                              ),
                            ),
                          const SizedBox(width: 8),
                          if (p.permissions.isNotEmpty)
                            RiskBadge(level: p.riskLevel),
                        ],
                      ),
                    ],
                  ),
                  trailing: Switch(
                    value: p.enabled,
                    onChanged: (v) => store.togglePlugin(p.id, v),
                  ),
                  onTap: () => store.selectPlugin(p.id),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

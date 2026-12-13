/// 仓库管理对话框
library;

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../../services/plugin_store_service.dart';
import '../../../tokens/design_tokens.dart';
import 'add_repo_dialog.dart';

Future<void> showRepoManagerDialog(BuildContext context) {
  final store = context.read<PluginStoreService>();
  return showDialog<void>(
    context: context,
    builder:
        (ctx) => AlertDialog(
          title: Row(
            children: [
              const Icon(LucideIcons.gitBranch, size: 20),
              const SizedBox(width: 8),
              const Text('插件仓库'),
              const Spacer(),
              IconButton(
                icon: const Icon(LucideIcons.plus, size: 18),
                tooltip: '添加仓库',
                onPressed: () => showAddRepoDialog(context),
              ),
            ],
          ),
          content: SizedBox(
            width: 480,
            height: 300,
            child: ListenableBuilder(
              listenable: store,
              builder: (context, _) {
                if (store.repos.isEmpty) {
                  return const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          LucideIcons.gitBranchPlus,
                          size: 48,
                          color: AppColors.gray200,
                        ),
                        SizedBox(height: 12),
                        Text(
                          '暂无仓库',
                          style: TextStyle(color: AppColors.gray400),
                        ),
                        SizedBox(height: 4),
                        Text(
                          '添加包含 WASM 插件的 GitHub 仓库',
                          style: TextStyle(
                            color: AppColors.gray400,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  );
                }
                return ListView.builder(
                  itemCount: store.repos.length,
                  itemBuilder: (ctx, i) {
                    final repo = store.repos[i];
                    final isCustomServer =
                        repo.baseUrl != 'https://api.github.com';
                    return ListTile(
                      leading: Icon(
                        isCustomServer
                            ? LucideIcons.server
                            : LucideIcons.github,
                        color: repo.enabled ? null : AppColors.gray400,
                      ),
                      title: Text(
                        '${repo.owner}/${repo.name}',
                        style: TextStyle(
                          color: repo.enabled ? null : AppColors.gray400,
                        ),
                      ),
                      subtitle: Text(
                        isCustomServer
                            ? '${repo.baseUrl} · ${repo.branch}'
                            : repo.branch,
                        style: const TextStyle(fontSize: 12),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Switch(
                            value: repo.enabled,
                            onChanged:
                                (v) =>
                                    store.toggleRepo(repo.owner, repo.name, v),
                          ),
                          IconButton(
                            icon: const Icon(
                              LucideIcons.trash2,
                              size: 16,
                              color: AppColors.error,
                            ),
                            onPressed:
                                () => store.removeRepo(repo.owner, repo.name),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('关闭'),
            ),
          ],
        ),
  );
}

/// 发现视图（聚合市场 + 搜索过滤）
library;

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../bridge/api/plugin_repo.dart';
import '../../services/plugin_store_service.dart';
import '../../tokens/design_tokens.dart';
import 'dialogs/add_repo_dialog.dart';

class DiscoverView extends StatefulWidget {
  const DiscoverView({super.key});

  @override
  State<DiscoverView> createState() => _DiscoverViewState();
}

class _DiscoverViewState extends State<DiscoverView> {
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  /// 过滤逻辑（不在 build 中重复计算）
  List<DiscoverablePluginInfo> _filter(List<DiscoverablePluginInfo> all) {
    if (_query.isEmpty) return all;
    return all
        .where(
          (p) =>
              p.name.toLowerCase().contains(_query) ||
              p.pluginId.toLowerCase().contains(_query) ||
              (p.description?.toLowerCase().contains(_query) ?? false),
        )
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<PluginStoreService>();
    final allPlugins = store.discoverResults;
    final plugins = _filter(allPlugins);

    // 空状态：无仓库
    if (!store.loading && store.error == null && store.repos.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(LucideIcons.compass, size: 64, color: AppColors.gray200),
            const SizedBox(height: 16),
            const Text(
              '欢迎使用插件市场',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 8),
            const Text(
              '添加一个插件仓库即可浏览和安装插件',
              style: TextStyle(color: AppColors.gray400),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              icon: const Icon(LucideIcons.plus),
              label: const Text('添加仓库'),
              onPressed: () => showAddRepoDialog(context),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        // 搜索栏
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
          child: TextField(
            controller: _searchCtrl,
            decoration: InputDecoration(
              hintText: '搜索插件名称、ID、描述...',
              prefixIcon: const Icon(LucideIcons.search, size: 18),
              suffixIcon:
                  _query.isNotEmpty
                      ? IconButton(
                        icon: const Icon(LucideIcons.x, size: 16),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _query = '');
                        },
                      )
                      : null,
              isDense: true,
              border: const OutlineInputBorder(),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
            ),
            onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
          ),
        ),

        // 状态栏
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Row(
            children: [
              Text(
                store.loading
                    ? '正在扫描...'
                    : _query.isNotEmpty
                    ? '${plugins.length} 个匹配结果'
                    : '${plugins.length} 个可用插件',
                style: const TextStyle(color: AppColors.gray500, fontSize: 12),
              ),
              const Spacer(),
              TextButton.icon(
                icon: const Icon(LucideIcons.refreshCw, size: 14),
                label: const Text('刷新', style: TextStyle(fontSize: 12)),
                onPressed: () => store.discoverPlugins(),
              ),
            ],
          ),
        ),

        // 错误提示（非阻断）
        if (store.error != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Card(
              color: AppColors.warning.withValues(alpha: 0.08),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    const Icon(
                      LucideIcons.alertTriangle,
                      size: 16,
                      color: AppColors.warning,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        store.error!,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                    TextButton(
                      onPressed: () => store.discoverPlugins(),
                      child: const Text('重试', style: TextStyle(fontSize: 12)),
                    ),
                  ],
                ),
              ),
            ),
          ),

        // 列表
        if (store.loading && allPlugins.isEmpty)
          const Expanded(child: Center(child: CircularProgressIndicator()))
        else if (plugins.isEmpty)
          Expanded(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _query.isNotEmpty ? LucideIcons.search : LucideIcons.puzzle,
                    size: 48,
                    color: AppColors.gray200,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _query.isNotEmpty ? '没有匹配「$_query」的插件' : '暂无可用插件',
                    style: const TextStyle(color: AppColors.gray400),
                  ),
                ],
              ),
            ),
          )
        else
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              itemCount: plugins.length,
              itemBuilder: (ctx, i) => _DiscoverTile(plugin: plugins[i]),
            ),
          ),
      ],
    );
  }
}

class _DiscoverTile extends StatelessWidget {
  final DiscoverablePluginInfo plugin;

  const _DiscoverTile({required this.plugin});

  @override
  Widget build(BuildContext context) {
    final p = plugin;
    final store = context.read<PluginStoreService>();
    final scheme = Theme.of(context).colorScheme;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor:
              p.installed
                  ? AppColors.success.withValues(alpha: 0.15)
                  : scheme.primaryContainer,
          child: Icon(
            p.installed ? LucideIcons.check : LucideIcons.download,
            color: p.installed ? AppColors.success : scheme.primary,
          ),
        ),
        title: Text(p.name),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (p.description != null && p.description!.isNotEmpty)
              Text(
                p.description!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12),
              ),
            Text(
              '${p.repoOwner}/${p.repoName} · ${p.releaseTag}',
              style: const TextStyle(fontSize: 11, color: AppColors.gray400),
            ),
          ],
        ),
        isThreeLine: p.description != null && p.description!.isNotEmpty,
        trailing:
            p.installed
                ? const Text(
                  '已安装',
                  style: TextStyle(color: AppColors.success, fontSize: 12),
                )
                : FilledButton(
                  onPressed: () async {
                    final ok = await store.installFromRepo(
                      p.repoOwner,
                      p.repoName,
                      p.pluginId,
                      downloadUrl: p.downloadUrl,
                      releaseTag: p.releaseTag,
                    );
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            ok ? '${p.name} 已安装' : '安装失败: ${store.error}',
                          ),
                          backgroundColor:
                              ok ? AppColors.success : AppColors.error,
                        ),
                      );
                    }
                  },
                  child: const Text('安装'),
                ),
      ),
    );
  }
}

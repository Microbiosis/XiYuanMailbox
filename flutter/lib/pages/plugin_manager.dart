/// 插件商店页面 — 替代 Lua XiYuanPluginStore.lua (670行)
///
/// 功能:
///   - 浏览/已安装/更新 三个标签页
///   - 插件搜索 + 分类过滤
///   - 插件详情视图 (权限、风险等级)
///   - 安装/卸载/启用/禁用操作
///   - 源码审查 + 安全管道
library;

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../services/plugin_store_service.dart';
import '../tokens/design_tokens.dart';

class PluginManagerPage extends StatelessWidget {
  const PluginManagerPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => PluginStoreService(),
      child: const _PluginStoreShell(),
    );
  }
}

class _PluginStoreShell extends StatelessWidget {
  const _PluginStoreShell();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<PluginStoreService>();

    return Scaffold(
      appBar: AppBar(
        title: Text(store.viewTitle),
        actions: [
          if (store.currentView != PluginView.detail)
            IconButton(
              icon: const Icon(LucideIcons.gitBranch),
              tooltip: '管理仓库',
              onPressed: () => _showRepoManager(context),
            ),
          if (store.currentView != PluginView.detail)
            IconButton(
              icon: const Icon(LucideIcons.search),
              tooltip: '搜索插件',
              onPressed: () => _showSearch(context),
            ),
          if (store.currentView == PluginView.detail)
            IconButton(
              icon: const Icon(LucideIcons.arrowLeft),
              tooltip: '返回',
              onPressed: store.deselectPlugin,
            ),
        ],
        bottom: store.currentView == PluginView.detail
            ? null
            : TabBar(
                controller: TabController(
                  length: 4,
                  vsync: Scaffold.of(context),
                  initialIndex: _tabIndex(store.currentView),
                ),
                onTap: (i) => _onTabTap(context, i),
                tabs: const [
                  Tab(text: '发现', icon: Icon(LucideIcons.compass)),
                  Tab(text: '已安装', icon: Icon(LucideIcons.puzzle)),
                  Tab(text: '更新', icon: Icon(LucideIcons.refreshCw)),
                  Tab(text: '本地', icon: Icon(LucideIcons.folderOpen)),
                ],
              ),
      ),
      body: _buildBody(context, store),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showInstallDialog(context),
        tooltip: '安装插件',
        child: const Icon(LucideIcons.plus),
      ),
    );
  }

  int _tabIndex(PluginView view) {
    switch (view) {
      case PluginView.discover:
      case PluginView.search:
        return 0;
      case PluginView.installed:
        return 1;
      case PluginView.updates:
        return 2;
      case PluginView.local:
        return 3;
      case PluginView.detail:
        return 0;
    }
  }

  void _onTabTap(BuildContext context, int index) {
    final store = context.read<PluginStoreService>();
    switch (index) {
      case 0:
        store.setView(PluginView.discover);
        store.discoverPlugins();
        break;
      case 1:
        store.setView(PluginView.installed);
        break;
      case 2:
        store.setView(PluginView.updates);
        break;
      case 3:
        store.setView(PluginView.local);
        break;
    }
  }

  Widget _buildBody(BuildContext context, PluginStoreService store) {
    if (store.loading) {
      return const Center(child: CircularProgressIndicator());
    }

    switch (store.currentView) {
      case PluginView.detail:
        return _PluginDetailView();
      case PluginView.search:
        return _SearchView();
      case PluginView.installed:
        return _InstalledView();
      case PluginView.updates:
        return _UpdatesView();
      case PluginView.discover:
        return _DiscoverView();
      case PluginView.local:
        return _BrowseView();
    }
  }
}

// ════════════════════════════════════════════════════════════
// 浏览视图
// ════════════════════════════════════════════════════════════

class _BrowseView extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final store = context.watch<PluginStoreService>();
    final plugins = store.installedPlugins;

    if (plugins.isEmpty) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.store, size: 64, color: AppColors.gray200),
            SizedBox(height: 16),
            Text('暂无可用插件', style: TextStyle(color: AppColors.gray400)),
            SizedBox(height: 8),
            Text('点击右下角 + 从源码安装插件',
                style: TextStyle(color: AppColors.gray400, fontSize: 12)),
          ],
        ),
      );
    }

    return Column(
      children: [
        _SortFilterBar(),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: plugins.length,
            itemBuilder: (ctx, i) => _PluginCard(plugin: plugins[i]),
          ),
        ),
        _PaginationBar(),
      ],
    );
  }
}

// ════════════════════════════════════════════════════════════
// 发现视图（从仓库扫描可用插件）
// ════════════════════════════════════════════════════════════

class _DiscoverView extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final store = context.watch<PluginStoreService>();
    final plugins = store.discoverResults;

    if (store.loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (plugins.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(LucideIcons.compass, size: 64, color: AppColors.gray200),
            const SizedBox(height: 16),
            const Text('正在扫描仓库...', style: TextStyle(color: AppColors.gray400)),
            const SizedBox(height: 8),
            FilledButton.icon(
              icon: const Icon(LucideIcons.refreshCw),
              label: const Text('扫描仓库'),
              onPressed: () => store.discoverPlugins(),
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
              Text('${plugins.length} 个可用插件',
                  style: const TextStyle(color: AppColors.gray500)),
              const Spacer(),
              TextButton.icon(
                icon: const Icon(LucideIcons.refreshCw, size: 14),
                label: const Text('刷新', style: TextStyle(fontSize: 12)),
                onPressed: () => store.discoverPlugins(),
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
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: p.installed
                        ? AppColors.success.withValues(alpha: 0.15)
                        : Theme.of(context).colorScheme.primaryContainer,
                    child: Icon(
                      p.installed ? LucideIcons.check : LucideIcons.download,
                      color: p.installed
                          ? AppColors.success
                          : Theme.of(context).colorScheme.primary,
                    ),
                  ),
                  title: Text(p.name),
                  subtitle: Text(
                    '${p.repoOwner}/${p.repoName} · ${p.releaseTag} · ${(p.assetSize / 1024).toStringAsFixed(0)} KB',
                    style: const TextStyle(fontSize: 12, color: AppColors.gray400),
                  ),
                  trailing: p.installed
                      ? const Text('已安装', style: TextStyle(color: AppColors.success, fontSize: 12))
                      : FilledButton(
                          onPressed: () async {
                            final ok = await store.installFromRepo(
                              p.repoOwner, p.repoName, p.pluginId,
                              downloadUrl: p.downloadUrl,
                              releaseTag: p.releaseTag);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(ok ? '${p.name} 已安装' : '安装失败: ${store.error}'),
                                  backgroundColor: ok ? AppColors.success : AppColors.error,
                                ),
                              );
                            }
                          },
                          child: const Text('安装'),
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

// ════════════════════════════════════════════════════════════
// 已安装视图
// ════════════════════════════════════════════════════════════

class _InstalledView extends StatelessWidget {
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
              Text('共 ${plugins.length} 个插件',
                  style: const TextStyle(color: AppColors.gray500)),
              const Spacer(),
              Text('${plugins.where((p) => p.enabled).length} 个已启用',
                  style: const TextStyle(color: AppColors.success, fontSize: 12)),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            itemCount: plugins.length,
            itemBuilder: (ctx, i) => _PluginCard(
              plugin: plugins[i],
              showToggle: true,
            ),
          ),
        ),
      ],
    );
  }
}

// ════════════════════════════════════════════════════════════
// 更新视图
// ════════════════════════════════════════════════════════════

class _UpdatesView extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    // TODO: 当 Rust 桥接提供 apiPluginCheckUpdates 时实现
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(LucideIcons.checkCircle, size: 64, color: AppColors.success),
          SizedBox(height: 16),
          Text('所有插件已是最新版本', style: TextStyle(color: AppColors.gray400)),
        ],
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════
// 搜索视图
// ════════════════════════════════════════════════════════════

class _SearchView extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final store = context.watch<PluginStoreService>();
    final results = store.searchResults;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '搜索: "${store.searchQuery}"',
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
              ),
              Text('${results.length} 个结果',
                  style: const TextStyle(color: AppColors.gray500, fontSize: 12)),
            ],
          ),
        ),
        Expanded(
          child: results.isEmpty
              ? const Center(
                  child: Text('未找到匹配的插件',
                      style: TextStyle(color: AppColors.gray400)))
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  itemCount: results.length,
                  itemBuilder: (ctx, i) => _PluginCard(plugin: results[i]),
                ),
        ),
      ],
    );
  }
}

// ════════════════════════════════════════════════════════════
// 详情视图
// ════════════════════════════════════════════════════════════

class _PluginDetailView extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final store = context.watch<PluginStoreService>();
    final plugin = store.selectedPlugin;

    if (plugin == null) {
      return const Center(
        child: Text('未选择插件', style: TextStyle(color: AppColors.gray400)),
      );
    }

    final riskColor = plugin.riskLevel <= 3
        ? AppColors.success
        : plugin.riskLevel <= 6
            ? AppColors.warning
            : AppColors.error;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 头部
          Row(
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                child: Icon(LucideIcons.puzzle,
                    color: Theme.of(context).colorScheme.primary),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(plugin.name,
                        style: const TextStyle(
                            fontSize: 20, fontWeight: FontWeight.bold)),
                    if (plugin.version != null)
                      Text('v${plugin.version}',
                          style: const TextStyle(color: AppColors.gray500)),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: riskColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text('风险 ${plugin.riskLevel}/10',
                    style: TextStyle(
                        color: riskColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 13)),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // ID
          _DetailRow('ID', plugin.id),

          if (plugin.author != null) _DetailRow('作者', plugin.author!),
          if (plugin.description != null) ...[
            const SizedBox(height: 12),
            const Text('描述',
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: AppColors.gray500)),
            const SizedBox(height: 4),
            Text(plugin.description!),
          ],

          const SizedBox(height: 16),

          // 权限
          const Text('申请权限',
              style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppColors.gray500)),
          const SizedBox(height: 8),
          if (plugin.permissions.isEmpty)
            const _PermissionChip(
                label: '无特殊权限', icon: LucideIcons.check, color: AppColors.success)
          else
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: plugin.permissions
                  .map((p) => _PermissionChip(
                        label: p,
                        icon: _permIcon(p),
                        color: _permColor(p),
                      ))
                  .toList(),
            ),

          const SizedBox(height: 24),

          // 操作按钮
          if (plugin.installed) ...[
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () =>
                        store.togglePlugin(plugin.id, !plugin.enabled),
                    icon: Icon(
                        plugin.enabled ? LucideIcons.pause : LucideIcons.play),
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
                        foregroundColor: AppColors.error),
                  ),
                ),
              ],
            ),
          ] else
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => _installFromDetail(context),
                icon: const Icon(LucideIcons.download),
                label: const Text('安装'),
              ),
            ),
        ],
      ),
    );
  }

  void _confirmUninstall(BuildContext context, PluginInfo plugin) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('卸载「${plugin.name}」？'),
        content: const Text('此操作不可撤销。'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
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

  void _installFromDetail(BuildContext context) {
    // TODO: 当有远程市场时实现一键安装
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('请使用源码安装方式')),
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
              child: Text(label,
                  style: const TextStyle(color: AppColors.gray500, fontSize: 13))),
          Expanded(child: Text(value, style: const TextStyle(fontSize: 13))),
        ],
      ),
    );
  }
}

class _PermissionChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  const _PermissionChip(
      {required this.label, required this.icon, required this.color});

  @override
  Widget build(BuildContext context) {
    return Chip(
      avatar: Icon(icon, size: 16, color: color),
      label: Text(label, style: TextStyle(fontSize: 12, color: color)),
      backgroundColor: color.withValues(alpha: 0.1),
      side: BorderSide.none,
      visualDensity: VisualDensity.compact,
    );
  }
}

// ════════════════════════════════════════════════════════════
// 通用组件
// ════════════════════════════════════════════════════════════

/// 插件卡片
class _PluginCard extends StatelessWidget {
  final PluginInfo plugin;
  final bool showToggle;
  const _PluginCard({required this.plugin, this.showToggle = false});

  @override
  Widget build(BuildContext context) {
    final store = context.read<PluginStoreService>();
    final riskColor = plugin.riskLevel <= 3
        ? AppColors.success
        : plugin.riskLevel <= 6
            ? AppColors.warning
            : AppColors.error;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: plugin.enabled
              ? Theme.of(context).colorScheme.primaryContainer
              : AppColors.gray100,
          child: Icon(LucideIcons.puzzle,
              color: plugin.enabled
                  ? Theme.of(context).colorScheme.primary
                  : AppColors.gray400),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(plugin.name,
                  style: TextStyle(
                    fontWeight: FontWeight.w500,
                    color: plugin.enabled ? null : AppColors.gray400,
                  )),
            ),
            if (plugin.version != null)
              Text('v${plugin.version}',
                  style: const TextStyle(fontSize: 11, color: AppColors.gray400)),
          ],
        ),
        subtitle: Row(
          children: [
            Text(plugin.id, style: const TextStyle(fontSize: 11, color: AppColors.gray400)),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: riskColor.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text('${plugin.riskLevel}/10',
                  style: TextStyle(fontSize: 10, color: riskColor)),
            ),
          ],
        ),
        trailing: showToggle
            ? Switch(
                value: plugin.enabled,
                onChanged: (v) => store.togglePlugin(plugin.id, v),
              )
            : const Icon(LucideIcons.chevronRight),
        onTap: () => store.selectPlugin(plugin.id),
      ),
    );
  }
}

/// 排序/过滤栏
class _SortFilterBar extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final store = context.watch<PluginStoreService>();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Row(
        children: [
          // 分类下拉
          DropdownButton<String?>(
            value: store.category,
            hint: const Text('全部分类'),
            underline: const SizedBox(),
            isDense: true,
            items: const [
              DropdownMenuItem(value: null, child: Text('全部分类')),
            ],
            onChanged: store.setCategory,
          ),
          const Spacer(),
          // 排序下拉
          DropdownButton<PluginSort>(
            value: store.sortBy,
            underline: const SizedBox(),
            isDense: true,
            items: const [
              DropdownMenuItem(value: PluginSort.popular, child: Text('最热门')),
              DropdownMenuItem(value: PluginSort.rating, child: Text('评分最高')),
              DropdownMenuItem(value: PluginSort.newest, child: Text('最新')),
              DropdownMenuItem(value: PluginSort.name, child: Text('名称')),
            ],
            onChanged: (v) {
              if (v != null) store.setSort(v);
            },
          ),
        ],
      ),
    );
  }
}

/// 分页栏
class _PaginationBar extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final store = context.watch<PluginStoreService>();

    return Padding(
      padding: const EdgeInsets.all(12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            icon: const Icon(LucideIcons.chevronLeft),
            onPressed: store.hasPrevPage ? store.prevPage : null,
          ),
          Text('第 ${store.page} 页',
              style: const TextStyle(fontSize: 13)),
          IconButton(
            icon: const Icon(LucideIcons.chevronRight),
            onPressed: store.hasNextPage ? store.nextPage : null,
          ),
        ],
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════
// 对话框
// ════════════════════════════════════════════════════════════

/// 搜索对话框
void _showSearch(BuildContext context) {
  final store = context.read<PluginStoreService>();
  final ctrl = TextEditingController(text: store.searchQuery);

  showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('搜索插件'),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        decoration: const InputDecoration(
          hintText: '输入插件名称或 ID',
          prefixIcon: Icon(LucideIcons.search),
        ),
        onSubmitted: (q) {
          store.search(q);
          Navigator.pop(ctx);
        },
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
        FilledButton(
          onPressed: () {
            store.search(ctrl.text);
            Navigator.pop(ctx);
          },
          child: const Text('搜索'),
        ),
      ],
    ),
  );
}

/// 仓库管理对话框
void _showRepoManager(BuildContext context) {
  final store = context.read<PluginStoreService>();

  showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Row(
        children: [
          const Icon(LucideIcons.gitBranch, size: 20),
          const SizedBox(width: 8),
          const Text('插件仓库'),
          const Spacer(),
          IconButton(
            icon: const Icon(LucideIcons.plus, size: 18),
            tooltip: '添加仓库',
            onPressed: () => _showAddRepo(context),
          ),
        ],
      ),
      content: SizedBox(
        width: 480,
        height: 300,
        child: store.repos.isEmpty
            ? const Center(
                child: Text('暂无配置的仓库', style: TextStyle(color: AppColors.gray400)))
            : ListView.builder(
                itemCount: store.repos.length,
                itemBuilder: (ctx, i) {
                  final repo = store.repos[i];
                  return ListTile(
                    leading: Icon(
                      LucideIcons.github,
                      color: repo.enabled ? null : AppColors.gray400,
                    ),
                    title: Text(
                      '${repo.owner}/${repo.name}',
                      style: TextStyle(
                        color: repo.enabled ? null : AppColors.gray400,
                      ),
                    ),
                    subtitle: Text(repo.branch, style: const TextStyle(fontSize: 12)),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Switch(
                          value: repo.enabled,
                          onChanged: (v) => store.toggleRepo(repo.owner, repo.name, v),
                        ),
                        IconButton(
                          icon: const Icon(LucideIcons.trash2, size: 16, color: AppColors.error),
                          onPressed: () async {
                            await store.removeRepo(repo.owner, repo.name);
                          },
                        ),
                      ],
                    ),
                  );
                },
              ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('关闭')),
      ],
    ),
  );
}

void _showAddRepo(BuildContext context) {
  final ownerCtrl = TextEditingController();
  final nameCtrl = TextEditingController();
  final branchCtrl = TextEditingController(text: 'main');

  showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('添加仓库'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: ownerCtrl,
            decoration: const InputDecoration(
              labelText: 'Owner（用户/组织）',
              hintText: 'anthropics',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: nameCtrl,
            decoration: const InputDecoration(
              labelText: '仓库名',
              hintText: 'skills',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: branchCtrl,
            decoration: const InputDecoration(
              labelText: '分支',
              hintText: 'main',
              border: OutlineInputBorder(),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
        FilledButton(
          onPressed: () async {
            final owner = ownerCtrl.text.trim();
            final name = nameCtrl.text.trim();
            final branch = branchCtrl.text.trim();
            if (owner.isEmpty || name.isEmpty) return;
            Navigator.pop(ctx);
            final store = context.read<PluginStoreService>();
            final ok = await store.addRepo(owner, name, branch: branch);
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(ok ? '仓库已添加' : '添加失败: ${store.error}'),
                  backgroundColor: ok ? AppColors.success : AppColors.error,
                ),
              );
            }
          },
          child: const Text('添加'),
        ),
      ],
    ),
  );
}

/// 安装方式选择对话框
void _showInstallDialog(BuildContext context) {
  showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('安装插件'),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _InstallOption(
              icon: LucideIcons.link,
              color: AppColors.primary,
              title: '从 URL 安装',
              subtitle: '输入 .toml / .zip / 目录的 URL，自动下载安装',
              onTap: () {
                Navigator.pop(ctx);
                _showInputInstall(
                  context,
                  title: '从 URL 安装',
                  hint: 'https://example.com/plugins/my-plugin/plugin.toml',
                  icon: LucideIcons.link,
                  description: '支持 .toml URL（自动下载 .wasm）、.zip URL、目录 URL。',
                  onSubmit: (url) => context.read<PluginStoreService>().installFromUrl(url),
                );
              },
            ),
            _InstallOption(
              icon: LucideIcons.folderOpen,
              color: AppColors.success,
              title: '从本地安装',
              subtitle: '输入目录 / .zip / .toml 文件路径',
              onTap: () {
                Navigator.pop(ctx);
                _showInputInstall(
                  context,
                  title: '从本地安装',
                  hint: r'C:\Downloads\my-plugin.zip',
                  icon: LucideIcons.folderOpen,
                  description: '支持目录（含 plugin.toml + plugin.wasm）、.zip 压缩包、.toml 文件。',
                  onSubmit: (path) => context.read<PluginStoreService>().installFromPath(path),
                );
              },
            ),
            _InstallOption(
              icon: LucideIcons.code,
              color: AppColors.gray500,
              title: '粘贴 plugin.toml',
              subtitle: '手动粘贴清单（.wasm 需已在 plugins/ 目录）',
              onTap: () {
                Navigator.pop(ctx);
                _showTomlInstall(context);
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
      ],
    ),
  );
}

/// 安装方式选项组件
class _InstallOption extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _InstallOption({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(icon, color: color),
        title: Text(title),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: const BorderSide(color: AppColors.gray200),
        ),
        onTap: onTap,
      ),
    );
  }
}

/// 通用输入安装对话框（URL / 路径共用）
void _showInputInstall(
  BuildContext context, {
  required String title,
  required String hint,
  required IconData icon,
  required String description,
  required Future<bool> Function(String input) onSubmit,
}) {
  final ctrl = TextEditingController();

  showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(description, style: const TextStyle(fontSize: 12, color: AppColors.gray400)),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              decoration: InputDecoration(
                hintText: hint,
                border: const OutlineInputBorder(),
                prefixIcon: Icon(icon),
              ),
              style: const TextStyle(fontSize: 13),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
        FilledButton.icon(
          icon: const Icon(LucideIcons.download),
          label: const Text('安装'),
          onPressed: () async {
            final input = ctrl.text.trim();
            if (input.isEmpty) return;
            Navigator.pop(ctx);
            final ok = await onSubmit(input);
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(ok ? '插件已安装' : '安装失败: ${context.read<PluginStoreService>().error}'),
                  backgroundColor: ok ? AppColors.success : AppColors.error,
                ),
              );
            }
          },
        ),
      ],
    ),
  );
}

/// 粘贴 TOML 安装（审查 → 确认 → 安装）
void _showTomlInstall(BuildContext context) {
  final tomlCtrl = TextEditingController();

  showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('粘贴 plugin.toml'),
      content: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '粘贴 plugin.toml 清单内容。WASM 文件需已在 plugins/<id>/ 目录。',
              style: TextStyle(fontSize: 12, color: AppColors.gray400),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: tomlCtrl,
              maxLines: 10,
              decoration: const InputDecoration(
                hintText: '[plugin]\nid = "com.example.plugin"\nname = "我的插件"\nversion = "1.0.0"',
                border: OutlineInputBorder(),
                alignLabelWithHint: true,
              ),
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
        FilledButton.icon(
          icon: const Icon(LucideIcons.shieldCheck),
          label: const Text('审查并安装'),
          onPressed: () async {
            Navigator.pop(ctx);
            final store = context.read<PluginStoreService>();
            final ok = await store.inspectPlugin(tomlCtrl.text);
            if (ok && context.mounted) {
              _showConfirmInstall(context, tomlCtrl.text);
            } else if (context.mounted && store.error != null) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(store.error!), backgroundColor: AppColors.error),
              );
            }
          },
        ),
      ],
    ),
  );
}

/// 确认安装对话框
void _showConfirmInstall(BuildContext context, String sourceCode) {
  final store = context.read<PluginStoreService>();
  final result = store.inspectResult;
  if (result == null) return;

  showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('安装「${result.name}」？'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (result.riskLevel >= 7)
            Container(
              padding: const EdgeInsets.all(8),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: AppColors.error.withAlpha(20),
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Row(
                children: [
                  Icon(LucideIcons.alertTriangle, color: AppColors.error, size: 18),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text('高风险插件，请确认来源可信',
                        style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
            ),
          Text('ID: ${result.id}', style: const TextStyle(fontSize: 12)),
          if (result.version != null)
            Text('版本: ${result.version}',
                style: const TextStyle(fontSize: 12)),
          const SizedBox(height: 8),
          const Text('将授予以下权限:',
              style: TextStyle(color: AppColors.gray500, fontSize: 12)),
          ...result.permissions.map((p) => Padding(
                padding: const EdgeInsets.only(left: 8, top: 2),
                child: Text('· $p',
                    style: TextStyle(
                        fontSize: 12, color: _permColor(p))),
              )),
        ],
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
        FilledButton(
          onPressed: () async {
            Navigator.pop(ctx);
            final ok = await store.installFromToml(sourceCode);
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(ok ? '插件已安装' : '安装失败: ${store.error}'),
                  backgroundColor: ok ? AppColors.success : AppColors.error,
                ),
              );
            }
          },
          child: const Text('确认安装'),
        ),
      ],
    ),
  );
}

// ════════════════════════════════════════════════════════════
// 工具函数
// ════════════════════════════════════════════════════════════

IconData _permIcon(String perm) {
  if (perm.contains('network')) return LucideIcons.wifi;
  if (perm.contains('vault')) return LucideIcons.keyRound;
  if (perm.contains('mail.read') || perm.contains('mail.write')) return LucideIcons.mail;
  if (perm.contains('mail.send')) return LucideIcons.send;
  if (perm.contains('file')) return LucideIcons.folder;
  return LucideIcons.checkCircle;
}

Color _permColor(String perm) {
  if (perm.contains('network') ||
      perm.contains('vault.write') ||
      perm.contains('mail.send')) {
    return AppColors.warning;
  }
  return AppColors.gray500;
}

/// 插件商店页面
///
/// 三个标签：发现 / 已安装 / 更新
/// 右上角：仓库管理 + 搜索
/// FAB：本地安装（URL / 路径 / ZIP / TOML）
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

class _PluginStoreShell extends StatefulWidget {
  const _PluginStoreShell();

  @override
  State<_PluginStoreShell> createState() => _PluginStoreShellState();
}

class _PluginStoreShellState extends State<_PluginStoreShell>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<PluginStoreService>();

    return Scaffold(
      appBar: AppBar(
        title: Text(store.viewTitle),
        actions: [
          if (store.currentView == PluginView.detail)
            IconButton(
              icon: const Icon(LucideIcons.arrowLeft),
              tooltip: '返回',
              onPressed: store.deselectPlugin,
            )
          else ...[
            IconButton(
              icon: const Icon(LucideIcons.gitBranch),
              tooltip: '管理仓库',
              onPressed: () => _showRepoManager(context),
            ),
            IconButton(
              icon: const Icon(LucideIcons.search),
              tooltip: '搜索已安装插件',
              onPressed: () => _showSearch(context),
            ),
          ],
        ],
        bottom:
            store.currentView == PluginView.detail
                ? null
                : TabBar(
                  controller: _tabCtrl,
                  onTap: (i) {
                    final views = [
                      PluginView.discover,
                      PluginView.installed,
                      PluginView.updates,
                    ];
                    final view = views[i];
                    store.setView(view);
                    if (view == PluginView.discover) store.discoverPlugins();
                    if (view == PluginView.updates) store.refreshUpdates();
                  },
                  tabs: [
                    const Tab(text: '发现', icon: Icon(LucideIcons.compass)),
                    Tab(
                      text: '已安装',
                      icon: Badge(
                        isLabelVisible: store.installedPlugins.isNotEmpty,
                        label: Text('${store.installedPlugins.length}'),
                        child: const Icon(LucideIcons.puzzle),
                      ),
                    ),
                    Tab(
                      text: '更新',
                      icon: Badge(
                        isLabelVisible: store.availableUpdates.isNotEmpty,
                        label: Text('${store.availableUpdates.length}'),
                        child: const Icon(LucideIcons.refreshCw),
                      ),
                    ),
                  ],
                ),
      ),
      body: _buildBody(context, store),
      floatingActionButton:
          store.currentView == PluginView.detail
              ? null
              : FloatingActionButton(
                onPressed: () => _showInstallDialog(context),
                tooltip: '本地安装',
                child: const Icon(LucideIcons.plus),
              ),
    );
  }

  Widget _buildBody(BuildContext context, PluginStoreService store) {
    if (store.currentView == PluginView.detail) {
      return const _PluginDetailView();
    }

    return TabBarView(
      controller: _tabCtrl,
      children: const [_DiscoverView(), _InstalledView(), _UpdatesView()],
    );
  }
}

// ════════════════════════════════════════════════════════════
// 发现视图（聚合市场 + 搜索过滤）
// ════════════════════════════════════════════════════════════

class _DiscoverView extends StatefulWidget {
  const _DiscoverView();

  @override
  State<_DiscoverView> createState() => _DiscoverViewState();
}

class _DiscoverViewState extends State<_DiscoverView> {
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<PluginStoreService>();
    final allPlugins = store.discoverResults;
    final plugins =
        _query.isEmpty
            ? allPlugins
            : allPlugins
                .where(
                  (p) =>
                      p.name.toLowerCase().contains(_query) ||
                      p.pluginId.toLowerCase().contains(_query) ||
                      (p.description?.toLowerCase().contains(_query) ?? false),
                )
                .toList();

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
              onPressed: () => _showAddRepo(context),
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

        // 错误提示（非阻断，显示在列表上方）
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
              itemBuilder: (ctx, i) {
                final p = plugins[i];
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor:
                          p.installed
                              ? AppColors.success.withValues(alpha: 0.15)
                              : Theme.of(context).colorScheme.primaryContainer,
                      child: Icon(
                        p.installed ? LucideIcons.check : LucideIcons.download,
                        color:
                            p.installed
                                ? AppColors.success
                                : Theme.of(context).colorScheme.primary,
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
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.gray400,
                          ),
                        ),
                      ],
                    ),
                    isThreeLine:
                        p.description != null && p.description!.isNotEmpty,
                    trailing:
                        p.installed
                            ? const Text(
                              '已安装',
                              style: TextStyle(
                                color: AppColors.success,
                                fontSize: 12,
                              ),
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
                                        ok
                                            ? '${p.name} 已安装'
                                            : '安装失败: ${store.error}',
                                      ),
                                      backgroundColor:
                                          ok
                                              ? AppColors.success
                                              : AppColors.error,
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
  const _InstalledView();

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
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor:
                        p.enabled
                            ? Theme.of(context).colorScheme.primaryContainer
                            : AppColors.gray100,
                    child: Icon(
                      LucideIcons.puzzle,
                      color:
                          p.enabled
                              ? Theme.of(context).colorScheme.primary
                              : AppColors.gray400,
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
                            _RiskBadge(level: p.riskLevel),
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

// ════════════════════════════════════════════════════════════
// 更新视图
// ════════════════════════════════════════════════════════════

class _UpdatesView extends StatelessWidget {
  const _UpdatesView();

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

// ════════════════════════════════════════════════════════════
// 详情视图
// ════════════════════════════════════════════════════════════

class _PluginDetailView extends StatelessWidget {
  const _PluginDetailView();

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
          // 头部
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
              _RiskBadge(level: plugin.riskLevel),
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
            const _PermissionChip(
              label: '无特殊权限',
              icon: LucideIcons.check,
              color: AppColors.success,
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children:
                  plugin.permissions
                      .map(
                        (p) => _PermissionChip(
                          label: p,
                          icon: _permIcon(p),
                          color: _permColor(p),
                        ),
                      )
                      .toList(),
            ),

          const SizedBox(height: 24),

          // 操作按钮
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

// ════════════════════════════════════════════════════════════
// 风险等级标签
// ════════════════════════════════════════════════════════════

class _RiskBadge extends StatelessWidget {
  final int level;
  const _RiskBadge({required this.level});

  @override
  Widget build(BuildContext context) {
    final color =
        level <= 3
            ? AppColors.success
            : level <= 6
            ? AppColors.warning
            : AppColors.error;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        '风险 $level/10',
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.bold,
          fontSize: 13,
        ),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════
// 权限标签
// ════════════════════════════════════════════════════════════

class _PermissionChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  const _PermissionChip({
    required this.label,
    required this.icon,
    required this.color,
  });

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
// 搜索对话框
// ════════════════════════════════════════════════════════════

void _showSearch(BuildContext context) {
  final store = context.read<PluginStoreService>();
  final ctrl = TextEditingController();
  List<PluginInfo> results = [];

  showDialog<void>(
    context: context,
    builder:
        (ctx) => StatefulBuilder(
          builder:
              (ctx, setDialogState) => AlertDialog(
                title: const Text('搜索已安装插件'),
                content: SizedBox(
                  width: 400,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        controller: ctrl,
                        autofocus: true,
                        decoration: const InputDecoration(
                          hintText: '输入插件名称或 ID',
                          prefixIcon: Icon(LucideIcons.search),
                        ),
                        onChanged: (q) {
                          setDialogState(() {
                            results =
                                store.installedPlugins
                                    .where(
                                      (p) =>
                                          p.name.toLowerCase().contains(
                                            q.toLowerCase(),
                                          ) ||
                                          p.id.toLowerCase().contains(
                                            q.toLowerCase(),
                                          ),
                                    )
                                    .toList();
                          });
                        },
                      ),
                      const SizedBox(height: 12),
                      if (results.isNotEmpty)
                        SizedBox(
                          height: 200,
                          child: ListView.builder(
                            itemCount: results.length,
                            itemBuilder: (ctx, i) {
                              final p = results[i];
                              return ListTile(
                                dense: true,
                                leading: const Icon(
                                  LucideIcons.puzzle,
                                  size: 20,
                                ),
                                title: Text(p.name),
                                subtitle: Text(
                                  p.id,
                                  style: const TextStyle(fontSize: 11),
                                ),
                                onTap: () {
                                  Navigator.pop(ctx);
                                  store.selectPlugin(p.id);
                                },
                              );
                            },
                          ),
                        ),
                      if (ctrl.text.isNotEmpty && results.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(16),
                          child: Text(
                            '未找到匹配的插件',
                            style: TextStyle(color: AppColors.gray400),
                          ),
                        ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('关闭'),
                  ),
                ],
              ),
        ),
  );
}

// ════════════════════════════════════════════════════════════
// 仓库管理对话框
// ════════════════════════════════════════════════════════════

void _showRepoManager(BuildContext context) {
  final store = context.read<PluginStoreService>();

  showDialog<void>(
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
                onPressed: () => _showAddRepo(context),
              ),
            ],
          ),
          content: SizedBox(
            width: 480,
            height: 300,
            child:
                store.repos.isEmpty
                    ? const Center(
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
                    )
                    : ListView.builder(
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
                                    (v) => store.toggleRepo(
                                      repo.owner,
                                      repo.name,
                                      v,
                                    ),
                              ),
                              IconButton(
                                icon: const Icon(
                                  LucideIcons.trash2,
                                  size: 16,
                                  color: AppColors.error,
                                ),
                                onPressed:
                                    () =>
                                        store.removeRepo(repo.owner, repo.name),
                              ),
                            ],
                          ),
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

void _showAddRepo(BuildContext context) {
  final urlCtrl = TextEditingController();
  final ownerCtrl = TextEditingController();
  final nameCtrl = TextEditingController();
  final branchCtrl = TextEditingController(text: 'main');
  final baseUrlCtrl = TextEditingController(text: 'https://api.github.com');
  bool advanced = false;

  showDialog<void>(
    context: context,
    builder:
        (ctx) => StatefulBuilder(
          builder:
              (ctx, setDialogState) => AlertDialog(
                title: const Text('添加仓库'),
                content: SizedBox(
                  width: 420,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (!advanced) ...[
                        TextField(
                          controller: urlCtrl,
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
                            onPressed:
                                () => setDialogState(() => advanced = true),
                            child: const Text(
                              '手动填写字段',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                        ),
                      ] else ...[
                        TextField(
                          controller: ownerCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Owner（用户/组织）',
                            hintText: 'Microbiosis',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: nameCtrl,
                          decoration: const InputDecoration(
                            labelText: '仓库名',
                            hintText: 'my-plugins',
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
                        const SizedBox(height: 8),
                        TextField(
                          controller: baseUrlCtrl,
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
                            onPressed:
                                () => setDialogState(() => advanced = false),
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
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('取消'),
                  ),
                  FilledButton(
                    onPressed: () async {
                      Navigator.pop(ctx);
                      final store = context.read<PluginStoreService>();
                      bool ok;
                      if (!advanced) {
                        ok = await store.addRepoFromUrl(urlCtrl.text.trim());
                      } else {
                        final owner = ownerCtrl.text.trim();
                        final name = nameCtrl.text.trim();
                        if (owner.isEmpty || name.isEmpty) return;
                        ok = await store.addRepo(
                          owner,
                          name,
                          branch:
                              branchCtrl.text.trim().isEmpty
                                  ? null
                                  : branchCtrl.text.trim(),
                          baseUrl:
                              baseUrlCtrl.text.trim().isEmpty
                                  ? null
                                  : baseUrlCtrl.text.trim(),
                        );
                      }
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              ok ? '仓库已添加' : '添加失败: ${store.error}',
                            ),
                            backgroundColor:
                                ok ? AppColors.success : AppColors.error,
                          ),
                        );
                      }
                    },
                    child: const Text('添加'),
                  ),
                ],
              ),
        ),
  );
}

// ════════════════════════════════════════════════════════════
// 安装方式选择对话框
// ════════════════════════════════════════════════════════════

void _showInstallDialog(BuildContext context) {
  showDialog<void>(
    context: context,
    builder:
        (ctx) => AlertDialog(
          title: const Text('安装插件'),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _InstallOption(
                  icon: LucideIcons.globe,
                  color: AppColors.primary,
                  title: '远程安装',
                  subtitle: '输入 URL，自动识别 .toml / .zip / Release',
                  onTap: () {
                    Navigator.pop(ctx);
                    _showInputInstall(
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
                _InstallOption(
                  icon: LucideIcons.folderOpen,
                  color: AppColors.success,
                  title: '本地安装',
                  subtitle: '输入路径，自动识别目录 / .zip / .toml',
                  onTap: () {
                    Navigator.pop(ctx);
                    _showInputInstall(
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
    builder:
        (ctx) => AlertDialog(
          title: Text(title),
          content: SizedBox(
            width: 480,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  description,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.gray400,
                  ),
                ),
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
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('取消'),
            ),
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
                      content: Text(
                        ok
                            ? '插件已安装'
                            : '安装失败: ${context.read<PluginStoreService>().error}',
                      ),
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

// ════════════════════════════════════════════════════════════
// 工具函数
// ════════════════════════════════════════════════════════════

IconData _permIcon(String perm) {
  if (perm.contains('network')) return LucideIcons.wifi;
  if (perm.contains('vault')) return LucideIcons.keyRound;
  if (perm.contains('mail.read') || perm.contains('mail.write')) {
    return LucideIcons.mail;
  }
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

/// 插件商店页面
///
/// 三个标签：发现 / 已安装 / 更新
/// 右上角：仓库管理 + 搜索
/// FAB：本地安装（URL / 路径 / ZIP / TOML）
library;

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../services/plugin_store_service.dart';
import 'detail_view.dart';
import 'dialogs/install_dialogs.dart';
import 'dialogs/repo_manager_dialog.dart';
import 'dialogs/search_dialog.dart';
import 'discover_view.dart';
import 'installed_view.dart';
import 'updates_view.dart';

class PluginManagerPage extends StatelessWidget {
  const PluginManagerPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => PluginStoreService(),
      child: const PluginStoreShell(),
    );
  }
}

class PluginStoreShell extends StatefulWidget {
  const PluginStoreShell({super.key});

  @override
  State<PluginStoreShell> createState() => _PluginStoreShellState();
}

class _PluginStoreShellState extends State<PluginStoreShell>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 3, vsync: this);
    // 初始化放在 initState（构造期无副作用）
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<PluginStoreService>().init();
    });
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
              onPressed: () => showRepoManagerDialog(context),
            ),
            IconButton(
              icon: const Icon(LucideIcons.search),
              tooltip: '搜索已安装插件',
              onPressed: () => showSearchDialog(context),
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
      body:
          store.currentView == PluginView.detail
              ? const DetailView()
              : TabBarView(
                controller: _tabCtrl,
                children: const [
                  DiscoverView(),
                  InstalledView(),
                  UpdatesView(),
                ],
              ),
      floatingActionButton:
          store.currentView == PluginView.detail
              ? null
              : FloatingActionButton(
                onPressed: () => showInstallDialog(context),
                tooltip: '本地安装',
                child: const Icon(LucideIcons.plus),
              ),
    );
  }
}

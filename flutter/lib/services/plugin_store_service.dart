/// 插件商店状态管理
library;

import 'package:flutter/foundation.dart';
import '../bridge/api.dart';

/// 插件视图类型
enum PluginView { discover, installed, updates, local, search, detail }

/// 插件排序方式
enum PluginSort { popular, rating, newest, name }

/// 插件过滤器
enum PluginFilter { all, free, paid, popular, editorsChoice }

/// 插件信息 (从 Rust API 构建)
class PluginInfo {
  final String id;
  final String name;
  final String? version;
  final List<String> permissions;
  final int riskLevel;
  final bool installed;
  final bool enabled;
  final String? description;
  final String? author;
  final bool hasActions;

  const PluginInfo({
    required this.id,
    required this.name,
    this.version,
    this.permissions = const [],
    this.riskLevel = 0,
    this.installed = false,
    this.enabled = true,
    this.description,
    this.author,
    this.hasActions = false,
  });

  PluginInfo copyWith({
    bool? installed,
    bool? enabled,
    String? version,
  }) =>
      PluginInfo(
        id: id,
        name: name,
        version: version ?? this.version,
        permissions: permissions,
        riskLevel: riskLevel,
        installed: installed ?? this.installed,
        enabled: enabled ?? this.enabled,
        description: description,
        author: author,
        hasActions: hasActions,
      );
}

/// 插件商店状态管理 (ChangeNotifier)
class PluginStoreService extends ChangeNotifier {
  // ── 视图状态 ──
  PluginView _currentView = PluginView.browse;
  PluginView get currentView => _currentView;

  int _page = 1;
  int get page => _page;

  final int _pageSize = 20;
  int get pageSize => _pageSize;

  String? _category;
  String? get category => _category;

  PluginSort _sortBy = PluginSort.popular;
  PluginSort get sortBy => _sortBy;

  PluginFilter _filter = PluginFilter.all;
  PluginFilter get filter => _filter;

  String _searchQuery = '';
  String get searchQuery => _searchQuery;

  String? _selectedPluginId;
  String? get selectedPluginId => _selectedPluginId;

  // ── 数据 ──
  final List<PluginInfo> _installedPlugins = [];
  List<PluginInfo> get installedPlugins => _installedPlugins;

  final List<PluginInfo> _searchResults = [];
  List<PluginInfo> get searchResults => _searchResults;

  final List<DiscoverablePluginInfo> _discoverResults = [];
  List<DiscoverablePluginInfo> get discoverResults => _discoverResults;

  final List<RepoInfo> _repos = [];
  List<RepoInfo> get repos => _repos;

  PluginInfo? _selectedPlugin;
  PluginInfo? get selectedPlugin => _selectedPlugin;

  PluginInspectResult? _inspectResult;
  PluginInspectResult? get inspectResult => _inspectResult;

  // ── 状态 ──
  bool _loading = false;
  bool get loading => _loading;

  String? _error;
  String? get error => _error;

  PluginStoreService() {
    refreshInstalled();
    refreshRepos();
  }

  // ════════════════════════════════════════════════════════════
  // 视图管理
  // ════════════════════════════════════════════════════════════

  void setView(PluginView view, {String? category, String? searchQuery}) {
    _currentView = view;
    _page = 1;
    _category = category;
    if (searchQuery != null) _searchQuery = searchQuery;
    _error = null;
    notifyListeners();
  }

  String get viewTitle {
    switch (_currentView) {
      case PluginView.discover:
        return '发现插件';
      case PluginView.installed:
        return '已安装';
      case PluginView.updates:
        return '可用更新';
      case PluginView.local:
        return '本地安装';
      case PluginView.search:
        return '搜索结果';
      case PluginView.detail:
        return '插件详情';
    }
  }

  // ════════════════════════════════════════════════════════════
  // 插件操作
  // ════════════════════════════════════════════════════════════

  /// 审查插件源码
  Future<bool> inspectPlugin(String sourceCode) async {
    _loading = true;
    _error = null;
    _inspectResult = null;
    notifyListeners();

    try {
      _inspectResult = await apiPluginInspect(sourceCode: sourceCode);
      if (!_inspectResult!.passed) {
        _error = _inspectResult!.error ?? '审查未通过';
      }
      notifyListeners();
      return _inspectResult!.passed;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return false;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  // ════════════════════════════════════════════════════════════
  // 插件安装 — 统一入口
  // ════════════════════════════════════════════════════════════

  /// 从 URL 安装（.toml / .zip / 目录 URL）
  Future<bool> installFromUrl(String url) =>
      _runInstall(() => apiPluginInstallFromUrl(url: url));

  /// 从本地路径安装（自动识别目录 / .zip / .toml）
  Future<bool> installFromPath(String path) =>
      _runInstall(() => apiPluginInstallFromPath(path: path));

  /// 从粘贴的 TOML 内容安装（.wasm 需已在 plugins/ 目录）
  Future<bool> installFromToml(String tomlContent) =>
      _runInstall(() => apiPluginInstall(sourceCode: tomlContent));

  /// 安装管线：执行 → 刷新列表 → 返回成功/失败
  Future<bool> _runInstall(Future<PluginInspectResult> Function() action) async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final result = await action();
      if (result.passed) {
        _inspectResult = null;
        await refreshInstalled();
        return true;
      }
      _error = result.error ?? '安装失败';
      return false;
    } catch (e) {
      _error = e.toString();
      return false;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  // ════════════════════════════════════════════════════════════
  // 插件发现（从仓库扫描）
  // ════════════════════════════════════════════════════════════

  /// 扫描所有仓库，发现可用插件
  Future<void> discoverPlugins() async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      _discoverResults
        ..clear()
        ..addAll(await apiPluginDiscover());
    } catch (e) {
      _error = '发现插件失败: $e';
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  /// 从仓库安装插件（通过 Release 资产 URL）
  Future<bool> installFromRepo(
      String owner, String name, String pluginId,
      {required String downloadUrl, required String releaseTag}) async {
    return _runInstall(() async {
      await apiPluginInstallFromRepo(
        owner: owner, name: name, pluginId: pluginId,
        downloadUrl: downloadUrl, releaseTag: releaseTag);
      return PluginInspectResult(
        name: pluginId, id: pluginId, permissions: [],
        riskLevel: 0, passed: true,
      );
    });
  }

  // ════════════════════════════════════════════════════════════
  // 仓库管理
  // ════════════════════════════════════════════════════════════

  /// 刷新仓库列表
  Future<void> refreshRepos() async {
    try {
      _repos
        ..clear()
        ..addAll(await apiPluginRepoList());
    } catch (_) {}
    notifyListeners();
  }

  /// 添加仓库
  Future<bool> addRepo(String owner, String name, {String? branch}) async {
    try {
      await apiPluginRepoAdd(owner: owner, name: name, branch: branch);
      await refreshRepos();
      return true;
    } catch (e) {
      _error = '添加仓库失败: $e';
      notifyListeners();
      return false;
    }
  }

  /// 删除仓库
  Future<bool> removeRepo(String owner, String name) async {
    try {
      await apiPluginRepoRemove(owner: owner, name: name);
      await refreshRepos();
      return true;
    } catch (e) {
      _error = '删除仓库失败: $e';
      notifyListeners();
      return false;
    }
  }

  /// 切换仓库启用状态
  Future<void> toggleRepo(String owner, String name, bool enabled) async {
    try {
      await apiPluginRepoToggle(owner: owner, name: name, enabled: enabled);
      await refreshRepos();
    } catch (e) {
      _error = '切换仓库状态失败: $e';
      notifyListeners();
    }
  }

  // ════════════════════════════════════════════════════════════
  // 更新检测
  // ════════════════════════════════════════════════════════════

  /// 检查可用更新
  Future<List<PluginUpdateInfoResult>> checkUpdates() async {
    try {
      return await apiPluginCheckUpdates();
    } catch (_) {
      return [];
    }
  }

  /// 更新单个插件（从 Release 重新下载）
  Future<bool> updatePlugin(String pluginId,
      {required String downloadUrl, required String releaseTag}) async {
    return _runInstall(() async {
      await apiPluginUpdate(
        pluginId: pluginId, downloadUrl: downloadUrl, releaseTag: releaseTag);
      return PluginInspectResult(
        name: pluginId, id: pluginId, permissions: [],
        riskLevel: 0, passed: true,
      );
    });
  }

  /// 刷新已安装插件列表（从 Rust plugins/ 目录扫描）
  Future<void> refreshInstalled() async {
    try {
      final list = await apiPluginList();
      _installedPlugins
        ..clear()
        ..addAll(list.map((p) => PluginInfo(
              id: p.id,
              name: p.name,
              version: p.version,
              description: p.description,
              author: p.author,
              permissions: p.permissions,
              riskLevel: p.riskLevel,
              installed: true,
              enabled: p.enabled,
              hasActions: p.hasActions,
            )));
    } catch (_) {
      // 插件系统未初始化时静默忽略
    }
    notifyListeners();
  }

  /// 选择插件查看详情
  void selectPlugin(String pluginId) {
    _selectedPluginId = pluginId;
    _selectedPlugin = _installedPlugins.where((p) => p.id == pluginId).firstOrNull;
    _currentView = PluginView.detail;
    notifyListeners();
  }

  /// 取消选择
  void deselectPlugin() {
    _selectedPluginId = null;
    _selectedPlugin = null;
    _currentView = PluginView.browse;
    notifyListeners();
  }

  /// 启用/禁用插件
  Future<bool> togglePlugin(String pluginId, bool enable) async {
    try {
      if (enable) {
        await apiPluginEnable(pluginId: pluginId);
      } else {
        await apiPluginDisable(pluginId: pluginId);
      }
      // 更新本地状态
      final idx = _installedPlugins.indexWhere((p) => p.id == pluginId);
      if (idx >= 0) {
        _installedPlugins[idx] = _installedPlugins[idx].copyWith(enabled: enable);
      }
      // 同步选中状态
      if (_selectedPluginId == pluginId) {
        _selectedPlugin = _installedPlugins.where((p) => p.id == pluginId).firstOrNull;
      }
      notifyListeners();
      return true;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return false;
    }
  }

  /// 卸载插件
  Future<bool> uninstallPlugin(String pluginId) async {
    try {
      await apiPluginUninstall(pluginId: pluginId);
      _installedPlugins.removeWhere((p) => p.id == pluginId);
      if (_selectedPluginId == pluginId) deselectPlugin();
      notifyListeners();
      return true;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return false;
    }
  }

  // ════════════════════════════════════════════════════════════
  // 搜索 / 排序 / 分页
  // ════════════════════════════════════════════════════════════

  void search(String query) {
    _searchQuery = query;
    _page = 1;
    _currentView = PluginView.search;
    // 在已安装插件中本地搜索
    _searchResults
      ..clear()
      ..addAll(_installedPlugins.where((p) =>
          p.name.toLowerCase().contains(query.toLowerCase()) ||
          p.id.toLowerCase().contains(query.toLowerCase())));
    notifyListeners();
  }

  void clearSearch() {
    _searchQuery = '';
    _page = 1;
    _searchResults.clear();
    notifyListeners();
  }

  void setSort(PluginSort sort) {
    _sortBy = sort;
    _page = 1;
    notifyListeners();
  }

  void setFilter(PluginFilter f) {
    _filter = f;
    _page = 1;
    notifyListeners();
  }

  void setCategory(String? cat) {
    _category = cat;
    _page = 1;
    notifyListeners();
  }

  bool get hasNextPage => _installedPlugins.length >= _pageSize;
  bool get hasPrevPage => _page > 1;

  void nextPage() {
    if (hasNextPage) {
      _page++;
      notifyListeners();
    }
  }

  void prevPage() {
    if (hasPrevPage) {
      _page--;
      notifyListeners();
    }
  }

  void goToPage(int p) {
    _page = p < 1 ? 1 : p;
    notifyListeners();
  }

  // ════════════════════════════════════════════════════════════
  // 统计
  // ════════════════════════════════════════════════════════════

  int get totalInstalled => _installedPlugins.length;

  Map<String, int> get byCategory {
    final map = <String, int>{};
    for (final p in _installedPlugins) {
      // 简单分类：按权限推断
      final cat = p.permissions.isEmpty ? 'basic' : 'advanced';
      map[cat] = (map[cat] ?? 0) + 1;
    }
    return map;
  }

  /// 清除错误
  void clearError() {
    _error = null;
    notifyListeners();
  }

  /// 清除审查结果
  void clearInspect() {
    _inspectResult = null;
    _error = null;
    notifyListeners();
  }
}

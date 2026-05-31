/// 插件商店状态管理
library;

import 'package:flutter/foundation.dart';
import '../bridge/api.dart';

/// 插件视图类型
enum PluginView { browse, installed, updates, search, detail }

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
    // 构造时自动加载已安装插件
    refreshInstalled();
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
      case PluginView.browse:
        return '插件市场';
      case PluginView.installed:
        return '已安装';
      case PluginView.updates:
        return '可用更新';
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

  /// 安装插件（粘贴 TOML）
  Future<bool> installPlugin(String sourceCode) async {
    _loading = true;
    _error = null;
    notifyListeners();

    try {
      final result = await apiPluginInstall(sourceCode: sourceCode);
      if (result.passed) {
        _inspectResult = null;
        await refreshInstalled();
      } else {
        _error = result.error ?? '安装失败';
      }
      notifyListeners();
      return result.passed;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return false;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  /// 从 URL 安装插件（下载 plugin.toml + plugin.wasm）
  Future<bool> installFromUrl(String url) async {
    _loading = true;
    _error = null;
    notifyListeners();

    try {
      final result = await apiPluginInstallFromUrl(url: url);
      if (result.passed) {
        _inspectResult = null;
        await refreshInstalled();
        return true;
      } else {
        _error = result.error ?? '安装失败';
        return false;
      }
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return false;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  /// 从本地目录安装插件（自动复制到 plugins/）
  Future<bool> installFromDir(String dirPath) async {
    _loading = true;
    _error = null;
    notifyListeners();

    try {
      final result = await apiPluginInstallFromDir(dirPath: dirPath);
      if (result.passed) {
        _inspectResult = null;
        await refreshInstalled();
        return true;
      } else {
        _error = result.error ?? '安装失败';
        return false;
      }
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return false;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  /// 从 ZIP 压缩包安装插件（自动解压 + 安装）
  Future<bool> installFromArchive(String archivePath) async {
    _loading = true;
    _error = null;
    notifyListeners();

    try {
      final result = await apiPluginInstallFromArchive(archivePath: archivePath);
      if (result.passed) {
        _inspectResult = null;
        await refreshInstalled();
        return true;
      } else {
        _error = result.error ?? '安装失败';
        return false;
      }
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return false;
    } finally {
      _loading = false;
      notifyListeners();
    }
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

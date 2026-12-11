/// 插件商店状态管理
library;

import 'package:flutter/foundation.dart';
import '../bridge/api/plugin_install.dart';
import '../bridge/api/plugin_lifecycle.dart';
import '../bridge/api/plugin_repo.dart';

/// 插件视图类型
enum PluginView { discover, installed, updates, detail }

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

  PluginInfo copyWith({bool? installed, bool? enabled, String? version}) =>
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
  PluginView _currentView = PluginView.discover;
  PluginView get currentView => _currentView;

  String? _selectedPluginId;
  String? get selectedPluginId => _selectedPluginId;

  // ── 数据 ──
  final List<PluginInfo> _installedPlugins = [];
  List<PluginInfo> get installedPlugins => _installedPlugins;

  final List<DiscoverablePluginInfo> _discoverResults = [];
  List<DiscoverablePluginInfo> get discoverResults => _discoverResults;

  final List<PluginUpdateInfoResult> _availableUpdates = [];
  List<PluginUpdateInfoResult> get availableUpdates => _availableUpdates;

  final List<RepoInfo> _repos = [];
  List<RepoInfo> get repos => _repos;

  PluginInfo? _selectedPlugin;
  PluginInfo? get selectedPlugin => _selectedPlugin;

  // ── 状态 ──
  bool _loading = false;
  bool get loading => _loading;

  String? _error;
  String? get error => _error;

  PluginStoreService();

  /// 初始化：加载本地状态并后台刷新仓库/发现/更新。
  /// 由页面在 initState 中显式调用，构造期不再产生副作用。
  Future<void> init() async {
    await refreshInstalled();
    await refreshRepos();
    try {
      await discoverPlugins();
      await refreshUpdates();
    } catch (_) {
      // 网络不可用时静默，错误已写入 _error
    }
  }

  // ════════════════════════════════════════════════════════════
  // 视图管理
  // ════════════════════════════════════════════════════════════

  void setView(PluginView view) {
    _currentView = view;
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
      case PluginView.detail:
        return '插件详情';
    }
  }

  // ════════════════════════════════════════════════════════════
  // 插件安装 — 统一入口
  // ════════════════════════════════════════════════════════════

  /// 从远程 URL 安装（自动识别 .toml / .zip）
  Future<bool> installFromUrl(String url) =>
      _runInstall(() => apiPluginInstallFromUrl(url: url));

  /// 从本地路径安装（自动识别目录 / .zip）
  Future<bool> installFromPath(String path) =>
      _runInstall(() => apiPluginInstallFromPath(path: path));

  Future<bool> installFromRepo(
    String owner,
    String name,
    String pluginId, {
    required String downloadUrl,
    required String releaseTag,
  }) async {
    return _runInstall(() async {
      await apiPluginInstallFromRepo(
        owner: owner,
        name: name,
        pluginId: pluginId,
        downloadUrl: downloadUrl,
        releaseTag: releaseTag,
      );
      return PluginInspectResult(
        name: pluginId,
        id: pluginId,
        permissions: [],
        riskLevel: 0,
        passed: true,
      );
    });
  }

  Future<bool> _runInstall(
    Future<PluginInspectResult> Function() action,
  ) async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final result = await action();
      if (result.passed) {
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
  // 插件发现
  // ════════════════════════════════════════════════════════════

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

  // ════════════════════════════════════════════════════════════
  // 仓库管理
  // ════════════════════════════════════════════════════════════

  Future<void> refreshRepos() async {
    try {
      _repos
        ..clear()
        ..addAll(await apiPluginRepoList());
    } catch (e) {
      _error = '加载仓库列表失败: $e';
    }
    notifyListeners();
  }

  Future<bool> addRepo(
    String owner,
    String name, {
    String? branch,
    String? baseUrl,
  }) async {
    try {
      await apiPluginRepoAdd(
        owner: owner,
        name: name,
        branch: branch,
        baseUrl: baseUrl,
      );
      await refreshRepos();
      return true;
    } catch (e) {
      _error = '添加仓库失败: $e';
      notifyListeners();
      return false;
    }
  }

  /// 从 URL 一键添加仓库（解析 GitHub/Gitea 链接）
  Future<bool> addRepoFromUrl(String url) async {
    final parsed = parseRepoUrl(url);
    if (parsed == null) {
      _error = '无法解析仓库 URL，请输入 GitHub/Gitea 仓库链接';
      notifyListeners();
      return false;
    }
    return addRepo(
      parsed['owner']!,
      parsed['name']!,
      branch: parsed['branch'],
      baseUrl: parsed['baseUrl'],
    );
  }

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

  Future<void> refreshUpdates() async {
    try {
      _availableUpdates
        ..clear()
        ..addAll(await apiPluginCheckUpdates());
    } catch (e) {
      _error = '检查更新失败: $e';
    }
    notifyListeners();
  }

  Future<bool> updatePlugin(
    String pluginId, {
    required String downloadUrl,
    required String releaseTag,
  }) async {
    return _runInstall(() async {
      await apiPluginUpdate(
        pluginId: pluginId,
        downloadUrl: downloadUrl,
        releaseTag: releaseTag,
      );
      return PluginInspectResult(
        name: pluginId,
        id: pluginId,
        permissions: [],
        riskLevel: 0,
        passed: true,
      );
    });
  }

  // ════════════════════════════════════════════════════════════
  // 已安装插件
  // ════════════════════════════════════════════════════════════

  Future<void> refreshInstalled() async {
    try {
      final list = await apiPluginList();
      _installedPlugins
        ..clear()
        ..addAll(
          list.map(
            (p) => PluginInfo(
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
            ),
          ),
        );
    } catch (e) {
      _error = '加载已安装插件失败: $e';
    }
    notifyListeners();
  }

  void selectPlugin(String pluginId) {
    _selectedPluginId = pluginId;
    _selectedPlugin =
        _installedPlugins.where((p) => p.id == pluginId).firstOrNull;
    _currentView = PluginView.detail;
    notifyListeners();
  }

  void deselectPlugin() {
    _selectedPluginId = null;
    _selectedPlugin = null;
    _currentView = PluginView.installed;
    notifyListeners();
  }

  Future<bool> togglePlugin(String pluginId, bool enable) async {
    try {
      if (enable) {
        await apiPluginEnable(pluginId: pluginId);
      } else {
        await apiPluginDisable(pluginId: pluginId);
      }
      final idx = _installedPlugins.indexWhere((p) => p.id == pluginId);
      if (idx >= 0) {
        _installedPlugins[idx] = _installedPlugins[idx].copyWith(
          enabled: enable,
        );
      }
      if (_selectedPluginId == pluginId) {
        _selectedPlugin =
            _installedPlugins.where((p) => p.id == pluginId).firstOrNull;
      }
      notifyListeners();
      return true;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return false;
    }
  }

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
  // 工具
  // ════════════════════════════════════════════════════════════

  int get totalInstalled => _installedPlugins.length;
  int get enabledCount => _installedPlugins.where((p) => p.enabled).length;
  int get updateCount => _availableUpdates.length;

  void clearError() {
    _error = null;
    notifyListeners();
  }
}

/// 从仓库 URL 解析出 owner/name/baseUrl
Map<String, String>? parseRepoUrl(String url) {
  url = url
      .trim()
      .replaceAll(RegExp(r'/+$'), '')
      .replaceAll(RegExp(r'\.git$'), '');
  final schemeEnd = url.indexOf('://');
  if (schemeEnd < 0) return null;
  final afterScheme = url.substring(schemeEnd + 3);
  final slashPos = afterScheme.indexOf('/');
  if (slashPos < 0) return null;
  final host = afterScheme.substring(0, slashPos);
  final path = afterScheme
      .substring(slashPos + 1)
      .replaceAll(RegExp(r'^/|/$'), '');
  final parts = path.split('/').where((p) => p.isNotEmpty).toList();
  if (parts.length < 2) return null;
  final baseUrl =
      host == 'github.com' ? 'https://api.github.com' : 'https://$host/api/v1';
  return {
    'owner': parts[0],
    'name': parts[1],
    'branch': 'main',
    'baseUrl': baseUrl,
  };
}

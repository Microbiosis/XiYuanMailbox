# PluginStoreService

> 插件商店状态管理 (替代 Lua XiYuanPluginStore.lua)

> 最后核对：2026-12-12（依据：flutter/lib/services/plugin_store_service.dart）

## 文件

`flutter/lib/services/plugin_store_service.dart`

## 类型

`ChangeNotifier`

## 枚举

| 枚举 | 值 |
|------|------|
| PluginView | discover, installed, updates, detail |

## PluginInfo

| 字段 | 类型 | 说明 |
|------|------|------|
| id | String | 插件 ID |
| name | String | 插件名称 |
| version | String? | 版本 |
| permissions | List<String> | 权限列表 |
| riskLevel | int | 风险等级 (0-10) |
| installed | bool | 是否已安装 |
| enabled | bool | 是否启用 |
| description | String? | 描述 |
| author | String? | 作者 |
| hasActions | bool | 是否声明功能键（action） |

## 属性

| 属性 | 类型 | 说明 |
|------|------|------|
| currentView | PluginView | 当前视图 |
| viewTitle | String | 当前视图标题（只读） |
| selectedPluginId | String? | 选中插件 ID |
| selectedPlugin | PluginInfo? | 选中的已安装插件 |
| installedPlugins | List<PluginInfo> | 已安装列表 |
| discoverResults | List<DiscoverablePluginInfo> | 插件发现结果 |
| availableUpdates | List<PluginUpdateInfoResult> | 可用更新 |
| repos | List<RepoInfo> | 插件仓库列表 |
| loading | bool | 加载状态 |
| error | String? | 错误信息 |
| totalInstalled / enabledCount / updateCount | int | 计数（只读） |

## 方法

| 方法 | 说明 |
|------|------|
| init() | 初始化：先刷新已安装，再加载仓库，发现/更新失败时静默 |
| setView(view) | 切换视图 |
| installFromUrl(url) | 从远程 URL 安装（自动识别 .toml / .zip） |
| installFromPath(path) | 从本地路径安装（目录 / .zip） |
| installFromRepo(owner, name, pluginId, downloadUrl, releaseTag) | 从仓库安装 |
| discoverPlugins() | 拉取插件发现列表 (apiPluginDiscover) |
| refreshRepos() | 刷新仓库列表 (apiPluginRepoList) |
| addRepo(owner, name, branch?, baseUrl?) | 添加仓库 |
| addRepoFromUrl(url) | 解析 GitHub / Gitea 链接后添加仓库 |
| removeRepo(owner, name) | 删除仓库 |
| toggleRepo(owner, name, enabled) | 启用/禁用仓库 |
| refreshUpdates() | 检查更新 (apiPluginCheckUpdates) |
| updatePlugin(pluginId, downloadUrl, releaseTag) | 更新插件 |
| refreshInstalled() | 刷新已安装列表 (apiPluginList) |
| selectPlugin(pluginId) | 选择插件查看详情（切到 detail 视图） |
| deselectPlugin() | 取消选择（回到 installed 视图） |
| togglePlugin(pluginId, enable) | 启用/禁用插件 |
| uninstallPlugin(pluginId) | 卸载插件 |
| clearError() | 清除错误状态 |

## 关联

- [[bridge-api]] — apiPluginInstallFromUrl / apiPluginInstallFromPath / apiPluginInstallFromRepo / apiPluginList / apiPluginDiscover / apiPluginEnable / apiPluginDisable / apiPluginUninstall / apiPluginUpdate / apiPluginCheckUpdates / apiPluginRepoList / apiPluginRepoAdd / apiPluginRepoRemove / apiPluginRepoToggle

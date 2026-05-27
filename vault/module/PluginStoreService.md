# PluginStoreService

> 插件商店状态管理 (替代 Lua XiYuanPluginStore.lua)

## 文件

`flutter/lib/services/plugin_store_service.dart`

## 类型

`ChangeNotifier`

## 枚举

| 枚举 | 值 |
|------|------|
| PluginView | browse, installed, updates, search, detail |
| PluginSort | popular, rating, newest, name |
| PluginFilter | all, free, paid, popular, editorsChoice |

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

## 属性

| 属性 | 类型 | 说明 |
|------|------|------|
| currentView | PluginView | 当前视图 |
| page | int | 当前页码 |
| category | String? | 分类 |
| sortBy | PluginSort | 排序方式 |
| filter | PluginFilter | 过滤器 |
| searchQuery | String | 搜索词 |
| selectedPluginId | String? | 选中插件 ID |
| installedPlugins | List<PluginInfo> | 已安装列表 |
| searchResults | List<PluginInfo> | 搜索结果 |
| loading | bool | 加载状态 |
| error | String? | 错误信息 |

## 方法

| 方法 | 说明 |
|------|------|
| setView(view, category?, searchQuery?) | 切换视图 |
| inspectPlugin(sourceCode) | 审查插件源码 (apiPluginInspect) |
| installPlugin(sourceCode) | 安装插件 (apiPluginInstall) |
| refreshInstalled() | 刷新已安装列表 |
| selectPlugin(pluginId) | 选择插件查看详情 |
| deselectPlugin() | 取消选择 |
| togglePlugin(pluginId, enable) | 启用/禁用插件 |
| uninstallPlugin(pluginId) | 卸载插件 |
| search(query) | 搜索插件 |
| setSort(sort) | 设置排序 |
| setFilter(filter) | 设置过滤 |
| setCategory(cat) | 设置分类 |
| nextPage() / prevPage() / goToPage(p) | 分页 |

## 关联

- [[bridge-api]] — apiPluginInspect, apiPluginInstall

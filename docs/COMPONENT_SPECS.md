# XiYuan Mailbox 组件规格文档

> 版本: V3.5.3 | 基础: Ant Design 规范 + Material 3 | 令牌源: `flutter/lib/tokens/design_tokens.dart`

## 三层令牌架构

```
AppColors (原始)  →  AppSemanticColors / Theme.of(context).colorScheme (语义)  →  本规格 (组件)
```

本规格中所有颜色值均引用令牌，不写硬编码。对应关系见文末附录。

---

## 1. Button 按钮

项目使用 Material 3 按钮家族: `FilledButton`、`ElevatedButton`、`OutlinedButton`、`TextButton`、`IconButton`。

### 1.1 FilledButton (主按钮 / 强调操作)

| 属性 | Default | Hover | Pressed | Disabled |
|------|---------|-------|---------|----------|
| 背景 | `primary` | `primary` + 8% overlay | `primary` + 12% overlay | `gray200` |
| 文字 | `onPrimary` (white) | — | — | `gray400` |
| 边框 | 无 | — | — | 无 |
| 阴影 | `elevation: 0` | `elevation: 1` | `elevation: 0` | `elevation: 0` |
| 圆角 | `AppRadius.xl` (12px) | — | — | — |
| 内边距 | H: 24, V: 12 | — | — | — |

> **使用位置**: `account_config.dart` 中的"连接账户"按钮, 插件商店"安装"按钮。

### 1.2 ElevatedButton (次强调按钮)

| 属性 | Default | Hover | Pressed | Disabled |
|------|---------|-------|---------|----------|
| 背景 | `surface` | `surface` + 8% overlay | — | `gray100` |
| 文字 | `primary` | — | — | `gray400` |
| 阴影 | `elevation: 1` | `elevation: 2` | `elevation: 1` | `elevation: 0` |
| 圆角 | `AppRadius.lg` (8px) | — | — | — |

> **使用位置**: 邮件详情页 `_ActionButton` (回复/全部回复/转发)。

### 1.3 OutlinedButton (描边按钮 / 次要操作)

| 属性 | Default | Hover | Pressed | Disabled |
|------|---------|-------|---------|----------|
| 背景 | 透明 | `primary` + 8% overlay | `primary` + 12% overlay | 透明 |
| 文字 | `primary` | — | — | `gray400` |
| 边框 | `outline` (1px) | `primary` (1px) | — | `gray200` |
| 圆角 | `AppRadius.lg` (8px) | — | — | — |

> **使用位置**: 设置页"登出"等非破坏性次要操作。

### 1.4 TextButton (文字按钮)

| 属性 | Default | Hover | Pressed | Disabled |
|------|---------|-------|---------|----------|
| 文字 | `primary` | `primary` + 8% overlay bg | — | `gray400` |
| 涟漪 | `primary` + 12% | — | — | 无 |

> **使用位置**: 各处"取消"、"了解更多"等低优先级操作。

### 1.5 IconButton (图标按钮)

| 属性 | Default | Hover | Pressed | Disabled |
|------|---------|-------|---------|----------|
| 图标色 | `onSurfaceVariant` | `onSurface` | — | `gray400` |
| 背景 | 透明 | `surfaceVariant` (circle) | — | 透明 |

> **使用位置**: AppBar 操作区、邮件列表星标、搜索。

---

## 2. TextField 文本输入框

| 属性 | Default | Focused | Error | Disabled |
|------|---------|---------|-------|----------|
| 背景 | `surface` (填充) | — | `surface` + `error` 1% overlay | `gray100` |
| 文字 | `onSurface` | — | — | `gray400` |
| 边框 | `gray200` (1px) | `primary` (2px) | `error` (2px) | `gray200` |
| 标签 | `onSurfaceVariant` | `primary` | `error` | `gray400` |
| 圆角 | `AppRadius.md` (6px) | — | — | — |
| 内边距 | H: `AppSpacing.md` (16), V: `AppSpacing.sm` (12) | — | — | — |
| 字体 | `AppText.base` (16px) | — | — | — |

> **配置源**: `app.dart` `InputDecorationTheme`。覆盖: `filled: true`。

### 变体

| 变体 | 差异 | 使用处 |
|------|------|--------|
| 单行 | 默认高度 ~40px | 收件人、主题 |
| 多行 | `maxLines: null` / `minLines: 3` | 邮件正文、模板编辑 |
| 搜索 | 带搜索图标前缀、清除图标后缀 | 联系人搜索、插件搜索、邮件搜索 (`SearchDelegate`) |
| 密码 | `obscureText: true` + 可见切换图标 | 账户配置 IMAP/SMTP 密码 |

---

## 3. Card 卡片

### 3.1 默认 Card (Material CardThemeData)

| 属性 | Light | Dark |
|------|-------|------|
| 背景 | `white` | `#2A2A3E` |
| 边框 | `gray200` (1px) | 无 |
| 阴影 | `elevation: 0` | `elevation: 0` |
| 圆角 | `AppRadius.lg` (8px) | `AppRadius.lg` (8px) |

### 3.2 MailTile (邮件列表项)

私有组件，位于 `widgets/mail_list.dart`。

| 属性 | 默认 | 已读 | 已选 | 已标星 |
|------|------|------|------|--------|
| 背景 | `surface` / 透明交替 | `surface` | `primaryBg` | — |
| 发件人 | `onSurface` (bold) | `onSurface` (normal weight) | — | — |
| 主题 | `onSurface` | `onSurfaceVariant` | — | — |
| 时间 | `onSurfaceVariant` (`AppText.xs`) | — | — | — |
| 星标 | `gray200` (off) | — | — | `warning` (on) |
| 附件图标 | `outline` | — | — | — |
| 间距 | 内 `AppSpacing.md` (16px), 行间 1px 分隔线 | — | — | — |
| 圆角 | 无 (列表项) | — | — | — |

### 3.3 PluginCard (插件卡片)

私有组件，位于 `pages/plugin_manager.dart`。

| 属性 | Default | 已安装 | 有更新 |
|------|---------|--------|--------|
| 背景 | `white` (light) / surface (dark) | — | `success` + 5% overlay |
| 图标 | 插件默认图标 (48x48) | — | — |
| 名称 | `onSurface` (`AppText.lg` bold) | — | — |
| 作者 | `onSurfaceVariant` (`AppText.sm`) | — | — |
| 描述 | `onSurfaceVariant` (`AppText.sm`) | — | — |
| 风险等级 | `_PermissionChip` (见 §6.2) | — | — |
| 状态徽章 | 无 | `success` "已安装" | `warning` "有更新" |
| 操作按钮 | `primary` "安装" | `outline` "卸载" / 切换开关 | `primary` "更新" |
| 圆角 | `AppRadius.lg` (8px) | — | — |
| 阴影 | `elevation: 0`, `gray200` 边框 | — | — |

---

## 4. ListTile / SwitchListTile 列表项

### 4.1 SwitchListTile (开关列表项)

| 属性 | Default | Toggled On | Disabled |
|------|---------|------------|----------|
| 标题 | `onSurface` (`AppText.base`) | — | `gray400` |
| 副标题 | `onSurfaceVariant` (`AppText.sm`) | — | `gray400` |
| 开关轨道 | `surfaceVariant` | `primaryContainer` | `gray200` |
| 开关滑块 | `outline` | `onPrimaryContainer` | `gray400` |
| 间距 | H: `AppSpacing.md` (16) | — | — |

> **使用位置**: `settings.dart` 中的深色模式、通知、语言切换。

### 4.2 普通 ListTile (设置/菜单项)

| 属性 | Default | Selected | Disabled |
|------|---------|----------|----------|
| 图标 | `primary` (leading) | — | `gray400` |
| 标题 | `onSurface` | `primary` | `gray400` |
| 副标题 | `onSurfaceVariant` | — | `gray400` |
| 尾缀 | `onSurfaceVariant` (箭号/开关) | — | — |

---

## 5. ChoiceChip / FilterChip 选择标识

| 属性 | Default (未选) | Selected | Disabled |
|------|---------------|----------|----------|
| 背景 | `surfaceContainer` | `primaryBg` | `gray100` |
| 文字 | `onSurface` | `primary` | `gray400` |
| 边框 | 无 | 无 | 无 |
| 圆角 | `AppRadius.xl` (16px, 胶囊形) | — | — |
| 字体 | `AppText.sm` (14px) | — | — |

> **使用位置**: `contacts.dart` 分组筛选, `account_config.dart` 邮箱服务商选择 (Gmail/Outlook/QQ/163), `plugin_manager.dart` `_SortFilterBar`。

---

## 6. Chip 标识

### 6.1 通用 Chip

| 属性 | 值 |
|------|-----|
| 背景 | `surfaceContainer` |
| 文字 | `onSurface` (`AppText.sm`) |
| 删除按钮 | `onSurfaceVariant` → Hover: `onSurface` |
| 圆角 | `AppRadius.lg` (8px) |

### 6.2 PermissionChip / 风险等级 Chip

| 风险等级 | 背景 | 文字色 | 标签 |
|----------|------|--------|------|
| 0 (安全) | `success` + 10% overlay | `success` | "安全" |
| 1 (低风险) | `success` + 10% overlay | `success` | "低风险" |
| 2 (中风险) | `warning` + 10% overlay | `warning` | "中风险" |
| 3 (高风险) | `error` + 10% overlay | `error` | "高风险" |

### 6.3 状态 Chip

| 状态 | 背景 | 文字色 |
|------|------|--------|
| 已安装 | `success` + 10% overlay | `success` |
| 有更新 | `warning` + 10% overlay | `warning` |
| 已禁用 | `gray200` | `gray500` |
| 发送中 | `primaryBg` | `primary` |
| 已发送 | `success` + 10% overlay | `success` |
| 失败 | `error` + 10% overlay | `error` |

---

## 7. Dialog 对话框

### 7.1 AlertDialog (确认对话框)

| 属性 | 值 |
|------|-----|
| 背景 | `surface` |
| 标题 | `onSurface` (`AppText.xl` bold) |
| 内容 | `onSurfaceVariant` (`AppText.base`) |
| 确认按钮 | `FilledButton` (见 §1.1) |
| 取消按钮 | `TextButton` (见 §1.4) |
| 危险确认 | `error` 文字 + `error` 背景 (确认按钮) |
| 圆角 | `AppRadius.xxl` (16px) |
| 最小宽度 | 280px |

> **使用位置**: 删除邮件确认、登出确认、卸载插件确认。

### 7.2 SimpleDialog (选择对话框)

| 属性 | 值 |
|------|-----|
| 背景 | `surface` |
| 选项文字 | `onSurface` |
| 选中项 | `primary` 文字 + `primaryBg` 背景 |
| 圆角 | `AppRadius.xxl` (16px) |

> **使用位置**: `settings.dart` 主题模式选择 (跟随系统/浅色/深色)。

---

## 8. BottomSheet 底部面板

| 属性 | 值 |
|------|-----|
| 背景 | `surface` |
| 标题 | `onSurface` (`AppText.lg` bold) |
| 拖拽手柄 | `gray400` (4x32px, 圆角 2px) |
| 圆角 | `AppRadius.xl` (12px, 仅顶部) |
| 内边距 | `AppSpacing.md` (16px) |

> **使用位置**: 插件安装源码输入面板 (`_showInstallDialog`)。

---

## 9. TabBar 标签栏

| 属性 | Default | Selected | Hover |
|------|---------|----------|-------|
| 标签文字 | `onSurfaceVariant` (`AppText.sm`) | `primary` (bold) | `onSurface` |
| 指示器 | 无 | `primary` (2px 底线) | — |
| 背景 | `surface` | — | — |
| 圆角 | 指示器: 2px | — | — |
| 间距 | 标签间 `AppSpacing.md` (16px) | — | — |

> **使用位置**: `plugin_manager.dart` 三标签页 (浏览/已安装/更新)。

---

## 10. SearchDelegate 搜索

| 属性 | 值 |
|------|-----|
| 输入框背景 | `surface` |
| 输入框文字 | `onSurface` |
| 提示文字 | `onSurfaceVariant` ("搜索邮件…") |
| 图标 | `onSurfaceVariant` (搜索/清除/返回) |
| 建议列表 | `surface` 背景, `onSurface` 文字 |
| 结果列表 | `surface` 背景, MailTile 复用 |

> **使用位置**: `inbox.dart` `_MailSearchDelegate`, `plugin_manager.dart` `_showSearch`。

---

## 11. FloatingActionButton 浮动操作按钮

| 属性 | Light | Dark |
|------|-------|------|
| 背景 | `primary` | `primaryLight` |
| 图标色 | `white` | `white` |
| 阴影 | `elevation: 2` | `elevation: 2` |
| 圆角 | `AppRadius.xl` (12px) | `AppRadius.xl` (12px) |

> **使用位置**: `inbox.dart` 左下角"写邮件"按钮。

---

## 12. AppBar 顶部导航栏

| 属性 | Light | Dark |
|------|-------|------|
| 背景 | `white` | `#1A1A2E` |
| 标题色 | `primary` (`AppText.xl` bold) | `primaryLight` |
| 图标色 | `primary` | `primaryLight` |
| 阴影 | `elevation: 0` (surfaceTintColor: transparent) | `elevation: 0` |
| 滚动后阴影 | `scrolledUnderElevation: 1` | — |

### 邮箱详情页 AppBar 变体

| 属性 | 值 |
|------|-----|
| 操作按钮 | 星标、删除、归档、更多 |
| 星标 (on) | `warning` |
| 星标 (off) | `onSurfaceVariant` |
| 删除 | `error` |

---

## 13. NavigationBar 底部导航栏

| 属性 | Light | Dark |
|------|-------|------|
| 背景 | `white` | `#2A2A3E` |
| 选中指示器 | `primaryBg` | `primary` + 40 alpha |
| 选中标签 | `primary` (`AppText.xs` bold) | `primaryLight` |
| 未选中标签 | `gray500` (`AppText.xs`) | `onSurfaceVariant` |

> **注**: 当前 app 主页 (`InboxPage`) 未使用 NavigationBar，路由为简单的页面推入。此处预留。

---

## 14. 模板编辑器 (TemplateEditorWidget)

位于 `template/template_widget.dart`，已实现。后端由 `rust/src/template/mod.rs`（Mustache-like 引擎）驱动。

| 区域 | 属性 | 值 |
|------|------|-----|
| 编辑区 | 背景 | `surfaceBright` |
| | 字体 | `monospace`, `AppText.sm` (13px) |
| | 边框 | `outline` (1px) |
| | 圆角 | `AppRadius.md` (6px) |
| | 输入提示 | `{{variable}} / {{#if}} / {{#each}}` |
| 预览区 | 背景 | `gray50` (light) / `surface` (dark) |
| | 边框 | `gray200` (1px) |
| | 圆角 | `AppRadius.lg` (8px) |
| | 错误文字 | `error` |
| 分隔线 | 粗 1px, 色 `gray200` | — |
| 比例 | 编辑:预览 = 1:1 (Expanded flex=1) | — |

---

## 15. TerminalView 终端视图

位于 `widgets/terminal_view.dart`，当前未集成到页面中。

| 属性 | 值 |
|------|-----|
| 背景 | `black` / `#1A1A2E` |
| 输入文字 | `success` (终端绿) |
| 输出文字 | `surfaceBright` (白) |
| 字体 | `monospace`, `AppText.sm` (13px) |
| 内边距 | `AppSpacing.sm` (12px) |
| 高度 | 200px (可调整) |

---

## 16. 状态管理

每个页面/组件的加载态、空态、错误态规范：

### 16.1 Loading 加载态

| 属性 | 值 |
|------|-----|
| 指示器 | `CircularProgressIndicator` (color: `primary`) |
| 文字 | `onSurfaceVariant` ("加载中…") |
| 垂直居中 | `Center` widget |

### 16.2 Empty 空态

| 属性 | 值 |
|------|-----|
| 图标 | 大号 Icon, color: `gray200`, size: 64 |
| 标题 | `onSurface` ("暂无邮件" / "暂无联系人") |
| 副标题 | `onSurfaceVariant` |
| 垂直居中 | `Center` + `Column` |

> **使用位置**: `inbox.dart`、`contacts.dart`、`plugin_manager.dart` 各列表视图。

### 16.3 Error 错误态

| 属性 | 值 |
|------|-----|
| 图标 | `error` (Icons.error_outline) |
| 文字 | `error` |
| 重试按钮 | `OutlinedButton` "重试" |
| 垂直居中 | `Center` + `Column` |

### 16.4 SnackBar 消息提示

| 类型 | 背景 | 文字 |
|------|------|------|
| 成功 | `success` | `white` |
| 错误 | `error` | `white` |
| 警告 | `warning` | `black` |
| 信息 | `primary` | `white` |
| 持续时间 | 3s, `SnackBarAction` 关闭 | — |

---

## 附录 A: 令牌速查表

### 原始令牌 (AppColors)

| 用途 | 令牌名 | 值 |
|------|--------|-----|
| 主色 | `primary` | `#003DA0` |
| 主色亮 | `primaryLight` | `#216ADD` |
| 主色背景 | `primaryBg` | `#E8F0FE` |
| 辅色 | `secondary` | `#216ADD` |
| 辅色容器 | `secondaryContainer` | `#BFBFF7` |
| 第三色 | `tertiary` | `#F1B2D6` |
| 表面色 | `surface` | `#EEEAFF` |
| 表面容器 | `surfaceContainer` | `#DEF0F8` |
| 错误 | `error` | `#DC2626` |
| 成功 | `success` | `#4DB6AC` |
| 警告 | `warning` | `#F59E0B` |

### 间距 (AppSpacing)

| 令牌 | 值 |
|------|-----|
| `xxs` | 4px |
| `xs` | 8px |
| `sm` | 12px |
| `md` | 16px |
| `lg` | 24px |
| `xl` | 32px |
| `xxl` | 48px |

### 圆角 (AppRadius)

| 令牌 | 值 |
|------|-----|
| `sm` | 4px |
| `md` | 6px |
| `lg` | 8px |
| `xl` | 12px |
| `xxl` | 16px |

### 字体大小 (AppText)

| 令牌 | 值 |
|------|-----|
| `xs` | 12px |
| `sm` | 14px |
| `base` | 16px |
| `lg` | 18px |
| `xl` | 20px |
| `xxl` | 24px |
| `xxxl` | 30px |

---

## 附录 B: 响应式断点 (AppBreakpoints)

| 断点 | 值 | 布局行为 |
|------|-----|----------|
| `mobile` | < 600px | 单列, 全宽, 底部导航 |
| `tablet` | 600–900px | 双列并排, 侧边导航 |
| `desktop` | > 900px | 三列 (导航+列表+详情), 固定侧栏 |

当前所有页面均使用 `Breakpoints` (`utils/breakpoints.dart`) 进行响应式适配。

---

## 附录 C: 组件 → 令牌映射索引

| 组件 | 主令牌依赖 |
|------|-----------|
| FilledButton | `primary`, `onPrimary`, `gray200` |
| ElevatedButton | `surface`, `primary` |
| OutlinedButton | `primary`, `outline` |
| TextField | `surface`, `onSurface`, `gray200`, `primary`, `error` |
| Card | `white`, `gray200` |
| MailTile | `surface`, `onSurface`, `primaryBg`, `warning` |
| PluginCard | `white`, `surface`, `primary`, `success`, `warning` |
| ChoiceChip | `surfaceContainer`, `primaryBg`, `primary` |
| PermissionChip | `success`, `warning`, `error` (按风险等级) |
| AlertDialog | `surface`, `onSurface`, `error` |
| TabBar | `surface`, `onSurfaceVariant`, `primary` |
| FAB | `primary` / `primaryLight`, `white` |
| AppBar | `white` / 暗色 surface, `primary` / `primaryLight` |
| NavigationBar | `white`, `primaryBg`, `primary` |
| TemplateEditor | `surfaceBright`, `gray50`, `outline`, `monospace` |
| TerminalView | `black`, `success`, 系统等宽字体 |
| SnackBar | `success`, `error`, `warning`, `primary` |

---

## 附录 D: 缺失组件 (待实现)

以下组件规格已定义但代码中尚未实现或为 stub：

| 组件 | 状态 | 位置 |
|------|------|------|
| NavigationBar | 令牌已定义, 页面未使用 | `app.dart` 主题配置已就绪 |
| TemplateEditorWidget | Widget 已实现, Rust 后端已实现 | `template/template_widget.dart` + `rust/src/template/mod.rs` |
| TerminalView | Widget 已实现, 未集成到页面 | `widgets/terminal_view.dart` |
| PaginationBar | 逻辑已实现, UI 为简单文本 | `plugin_manager.dart` `_PaginationBar` |
| PluginStore 后端操作 | stub (toggle/enable/disable/uninstall) | `services/plugin_store_service.dart` |

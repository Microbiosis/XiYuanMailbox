# XiYuan Mailbox 组件规格文档

> 版本: V3.5.3 | 基础: Material 3 | 令牌源: `flutter/lib/tokens/design_tokens.dart`
> 最后核对：2026-12-12（依据：`flutter/lib/tokens/design_tokens.dart`、`flutter/lib/widgets/`、`flutter/lib/pages/`、`flutter/lib/app.dart` 实读）

## 三层令牌架构

```
AppColors (原始)  →  SemanticTokens (语义)  →  ComponentTokens (组件)
```

- **AppColors**（`design_tokens.dart` 内的 `abstract class AppColors`）：唯一允许出现 hex 字面量的层，不表达语义。
- **SemanticTokens**：按用途命名的语义层，`SemanticTokens.light` / `SemanticTokens.dark` 双实例。
- **ComponentTokens**：组件层，`ComponentTokens.light` / `ComponentTokens.dark` 双实例，引用语义令牌。
- 主题装配在 `flutter/lib/app.dart`：`_buildColorScheme()` 由 `SemanticTokens.of(brightness)` 派生 Material `ColorScheme`；`_buildTheme()` 由 `ComponentTokens.of(brightness)` 装配 `CardTheme` / `AppBarTheme` / `NavigationBarTheme` / `FloatingActionButtonTheme` / `ChipTheme` / `InputDecorationTheme` / `Scaffold` / `Divider`。

> 代码中不存在 `AppSemanticColors` 这一层。Material `ColorScheme` 角色（`primary` / `onSurface` / `outline` 等）由语义层派生，不是独立令牌层。
> 本规格中的颜色一律写令牌名（`AppColors.*` / `SemanticTokens.*` / `ComponentTokens.*`），不写硬编码值；取值见附录 A。

**覆盖范围**：15 个通用组件规格（§1–§15）+ 4 个状态模式（§16.1–§16.4）+ 页面私有组件清单（§17）。

---

## 1. Button 按钮

项目使用 Material 3 按钮家族：`FilledButton`、`OutlinedButton`、`TextButton`、`IconButton`。
`ElevatedButton` 在 `flutter/lib/` 中**无任何使用**，相关令牌也未在 `app.dart` 中装配。

### 1.1 FilledButton (主按钮 / 强调操作)

| 属性 | Default | Hover | Pressed | Disabled |
|------|---------|-------|---------|----------|
| 背景 | `buttonPrimaryBg` → `actionPrimary` | `buttonPrimaryHoverBg` → `actionHover` | `buttonPrimaryPressedBg` → `actionPressed` | `buttonPrimaryDisabledBg` → `actionDisabledBg` |
| 文字 | `buttonPrimaryFg` → `textOnPrimary` | — | — | `buttonPrimaryDisabledFg` → `actionDisabledFg` |
| 边框 | 无 | — | — | 无 |
| 圆角 | `buttonBorderRadius` = 12 | — | — | — |
| 阴影 | `elevation: 0` | — | — | — |

> `actionPressed` 在 light / dark 下都等于 `AppColors.primary`（见 `SemanticTokens`）。
> **使用位置**：`pages/account_config.dart`（`FilledButton.icon` "测试连接"）、`pages/plugins/dialogs/install_dialogs.dart`（`FilledButton.icon` "安装"）、`pages/plugins/discover_view.dart`（`FilledButton` "安装"）、`pages/plugins/detail_view.dart`（`FilledButton.icon` 启用/禁用）、`pages/inbox.dart`（`FilledButton.tonalIcon` "重试"）、`pages/contacts.dart`、`pages/e2ee_keys.dart`、`pages/compose.dart`、`pages/settings/dialogs/ai_config_dialog.dart`、`pages/plugins/updates_view.dart`、`pages/plugins/dialogs/add_repo_dialog.dart`。

### 1.2 OutlinedButton (描边按钮 / 次要操作)

| 属性 | Default | Hover | Pressed | Disabled |
|------|---------|-------|---------|----------|
| 背景 | 透明 | `interactiveHover`（语义层） | `interactivePressed` | 透明 |
| 文字 | `buttonOutlineFg` → `actionPrimary` | `buttonOutlineHoverFg` → `actionHover` | — | `actionDisabledFg` |
| 边框 | `buttonOutlineBorder` → `borderDefault`（1px） | `borderFocus` | — | `borderDefault` |
| 圆角 | `buttonBorderRadius` = 12 | — | — | — |

> **使用位置**：`pages/mail_detail/widgets/action_button.dart`（`OutlinedButton.icon`，邮件详情底部操作栏）、`pages/plugins/detail_view.dart`（`OutlinedButton.icon` "卸载"）。

### 1.3 TextButton (文字按钮)

| 属性 | Default | Hover | Pressed | Disabled |
|------|---------|-------|---------|----------|
| 文字 | `buttonTextFg` → `actionPrimary` | `actionHover` | — | `actionDisabledFg` |
| 涟漪 | 主题默认 | — | — | 无 |

> **使用位置**：`pages/account_config.dart`、`pages/compose.dart`、`pages/contacts.dart`、`pages/e2ee_keys.dart`、`pages/mail_detail.dart`、`pages/plugins/*`（取消/关闭/重试等）、`widgets/sentinel_banner.dart`。

### 1.4 IconButton (图标按钮)

| 属性 | Default | Hover | Pressed | Disabled |
|------|---------|-------|---------|----------|
| 图标色 | `buttonIconFg` → `textSecondary` | — | — | `actionDisabledFg` |
| 背景 | 透明 | `buttonIconHoverBg` → `surfaceContainer` | — | 透明 |

> **使用位置**：各页面 `AppBar.actions`（收件箱搜索、邮件详情星标/已读/删除、插件管理仓库/搜索/返回）、`pages/contacts.dart`、`pages/e2ee_keys.dart`、`widgets/sentinel_banner.dart`。
> 邮件列表内的星标是裸 `Icon`（`widgets/mail_list.dart`），不是 `IconButton`。

---

## 2. TextField 文本输入框

| 属性 | Default | Focused | Error | Disabled |
|------|---------|---------|-------|----------|
| 背景 | `inputBg` → `surfaceDefault` | — | — | 主题默认（无令牌覆盖） |
| 文字 | `inputText` → `textPrimary` | — | — | 主题默认 |
| 边框 | `inputBorder` → `borderDefault`（1px） | `inputFocusBorder` → `borderFocus`（2px） | `inputErrorBorder` → `borderError`（1px） | 主题默认 |
| 占位文字 | `inputPlaceholder` → `textSecondary` | — | — | 主题默认 |
| 标签 | `inputLabel` → `textSecondary` | — | — | 主题默认 |
| 圆角 | `inputBorderRadius` = 6 | — | — | — |
| 内边距 | H: `AppSpacing.md` (16), V: `AppSpacing.sm` (12) | — | — | — |

> **配置源**：`flutter/lib/app.dart` 的 `InputDecorationTheme`，`filled: true`。

### 变体

| 变体 | 差异 | 使用处 |
|------|------|--------|
| 单行 | 默认 | 收件人、主题、账户表单 |
| 多行 | `maxLines: null` / `expands: true` | 邮件正文、模板编辑（`template/template_widget.dart`） |
| 搜索（带前缀图标） | `prefixIcon: Icon(LucideIcons.search)` | 联系人搜索（`pages/contacts.dart`）、插件搜索对话框（`pages/plugins/dialogs/search_dialog.dart`）、插件发现页（`pages/plugins/discover_view.dart`） |
| 搜索（带清除后缀） | `suffixIcon` | `pages/plugins/discover_view.dart` |
| 搜索（整页） | `SearchDelegate` | 邮件搜索（`pages/inbox.dart` 的 `_MailSearchDelegate`） |
| 密码 | `obscureText: true`（无可见性切换图标） | 账户配置 IMAP/SMTP 密码（`pages/account_config.dart`） |

---

## 3. Card 卡片

### 3.1 默认 Card (`CardThemeData`)

| 属性 | Light | Dark |
|------|-------|------|
| 背景 | `cardBg` → `surfaceElevated` | `cardBg` → `surfaceElevated`（`AppColors.darkSurfaceElevated`） |
| 边框 | `cardBorder` → `borderDefault`（1px） | `cardBorder` → `Colors.transparent` |
| 阴影 | `cardElevation` = 0 | `cardElevation` = 0 |
| 圆角 | `cardBorderRadius` = 8 | `cardBorderRadius` = 8 |

### 3.2 MailTile (邮件列表项)

私有组件 `_MailTile`，位于 `widgets/mail_list.dart`（对外入口是 `MailList`）。

| 属性 | 默认 | 未读 | 已星标 | 有附件 |
|------|------|------|--------|--------|
| 头像底色 | `colorScheme.surfaceContainerHighest` | `colorScheme.primaryContainer` | — | — |
| 头像文字色 | `colorScheme.outline` | `colorScheme.primary` | — | — |
| 主题（title） | 未加粗，`textTheme` 默认色 | 加粗，`textTheme` 默认色 | — | — |
| 发件人（subtitle） | `textTheme` 默认色 | `textTheme` 默认色 | — | — |
| 时间 | 字号 12，`colorScheme.outline` | — | — | — |
| 星标 | 不显示 | — | `Icon(LucideIcons.star)`，色 `colorScheme.tertiary`，size 16 | — |
| 附件图标 | 不显示 | — | — | `Icon(LucideIcons.paperclip)`，色 `colorScheme.outline`，size 16 |

> 无"已选"状态；列表项之间没有 1px 分隔线；点击整项 push `/detail`。
> 列表为空时 `MailList` 渲染 `RefreshIndicator` + 居中文本 "收件箱为空"（字号 16，`colorScheme.outline`）。

### 3.3 插件卡片 (页面私有，跨 3 个文件)

仓库中**没有**统一的 `PluginCard` 组件；插件卡片由三处页面私有实现：

| 位置 | 结构 | 关键状态 |
|------|------|---------|
| `pages/plugins/discover_view.dart` `_DiscoverTile` | `Card` + `ListTile` | 已安装：头像底色 `success` 15% 透明 + 对勾图标（`success`），尾部 "已安装" 文本；未安装：头像底色 `primaryContainer` + 下载图标（`primary`），尾部 `FilledButton` "安装" |
| `pages/plugins/installed_view.dart` | `Card` + `ListTile` | 启用中：头像底色 `primaryContainer`；禁用：`AppColors.gray100` 底 + `gray400` 图标与标题色；尾部 `Switch`；副标题含 `RiskBadge` |
| `pages/plugins/detail_view.dart` | `SingleChildScrollView` + `Column` | 头部 `CircleAvatar`（`primaryContainer`）+ 名称 + 版本 + `RiskBadge`；权限区 `PermissionChip`；操作 `FilledButton.icon` 启用/禁用 + `OutlinedButton.icon` 卸载 |

---

## 4. ListTile / SwitchListTile 列表项

### 4.1 SwitchListTile (开关列表项)

| 属性 | Default | Toggled On | Disabled |
|------|---------|------------|----------|
| 标题 | `textTheme` 默认色 | — | 主题默认 |
| 副标题 | `textTheme` 默认色 | — | 主题默认 |
| 开关轨道 | 主题默认 | 主题默认 | 主题默认 |
| 间距 | 主题默认（`ListTile` 内边距） | — | — |

> `app.dart` **未装配** `SwitchListTileTheme`，上表的轨道/滑块颜色走 Material 3 默认值。
> **使用位置**：`pages/settings.dart`（深色模式、桌面通知）、`pages/account_config.dart`（使用 SSL/TLS 加密）。

### 4.2 普通 ListTile (设置/菜单项)

| 属性 | Default | Selected | Disabled |
|------|---------|----------|----------|
| 前置图标 | 主题默认（各页用 `LucideIcons`） | — | 主题默认 |
| 标题 | `textTheme` 默认色 | — | 主题默认 |
| 副标题 | `textTheme` 默认色 | — | 主题默认 |
| 尾缀 | `Icon(LucideIcons.chevronRight)` / `Switch` | — | — |

> **使用位置**：`pages/settings.dart`（账户管理、安全与加密、AI 配置、界面语言、缓存管理、插件管理、关于）、`pages/plugins/installed_view.dart`、`pages/plugins/discover_view.dart`、`pages/plugins/dialogs/search_dialog.dart`、`pages/e2ee_keys.dart`。

---

## 5. ChoiceChip 选择标识

`FilterChip` 在 `flutter/lib/` 中**无使用**；仅 `ChoiceChip` 在用。

| 属性 | Default (未选) | Selected | Disabled |
|------|---------------|----------|----------|
| 背景 | `chipBg` → `AppColors.surfaceContainer`（light）/ `AppColors.darkSurfaceElevated`（dark） | `chipSelectedBg` → `AppColors.primaryBg`（light）/ `AppColors.primary` 40 alpha（dark） | 主题默认 |
| 文字 | `labelStyle` → `textPrimary`，字号 `AppText.sm` | `chipSelectedFg` → `actionPrimary` | 主题默认 |
| 边框 | `chipBorder` → `AppColors.gray200`（light）/ `AppColors.darkSurfaceElevated`（dark） | 同左 | 主题默认 |
| 圆角 | `chipBorderRadius` = 16 | — | — |
| 字体 | `AppText.sm` (14px) | — | — |

> **使用位置**：`pages/contacts.dart`（分组筛选：全部 + 各分组）、`pages/account_config.dart`（邮箱服务商预设：Gmail / Outlook / QQ邮箱 / 163邮箱 / 自定义）。

---

## 6. Chip 标识

### 6.1 通用 Chip

| 属性 | 值 |
|------|-----|
| 背景 | `chipBg` → `surfaceContainer`（light）/ `AppColors.darkSurfaceElevated`（dark） |
| 文字 | `labelStyle` → `textPrimary`，字号 `AppText.sm` |
| 删除按钮 | **未使用**（代码中无任何 `onDeleted` / `deleteIcon`） |
| 圆角 | `chipBorderRadius` = 16 |

> **使用位置**：`pages/e2ee_keys.dart`（"活跃" 标记）、`pages/contacts.dart`（分组名标记）、`pages/mail_detail/widgets/mail_tag_chips.dart`（邮件标签，`materialTapTargetSize: shrinkWrap` + `visualDensity: compact`）、`pages/plugins/widgets/permission_chip.dart`。

### 6.2 PermissionChip (插件权限标识)

位于 `pages/plugins/widgets/permission_chip.dart`。颜色按**权限名**判定，与风险等级无关：

| 权限 | 颜色 | 图标 |
|------|------|------|
| 含 `network` / `vault.write` / `mail.send` | `AppColors.warning` | `LucideIcons.wifi` / `keyRound` / `send` |
| 含 `mail.read` / `mail.write` | `AppColors.gray500` | `LucideIcons.mail` |
| 含 `file` | `AppColors.gray500` | `LucideIcons.folder` |
| 其他 | `AppColors.gray500` | `LucideIcons.checkCircle` |

> 背景为 `color.withValues(alpha: 0.1)`，前景图标与文字同色（字号 12），`side: BorderSide.none`，`visualDensity: compact`。
> 无权限时 `detail_view.dart` 直接渲染 `PermissionChip(label: '无特殊权限', icon: LucideIcons.check, color: AppColors.success)`。

### 6.3 RiskBadge (风险等级徽章)

位于 `pages/plugins/widgets/risk_badge.dart`，按 0–10 级判定：

| 等级区间 | 颜色 | 标签 |
|----------|------|------|
| `level <= 3` | `AppColors.success` | `风险 {level}/10` |
| `level <= 6` | `AppColors.warning` | `风险 {level}/10` |
| 其他 | `AppColors.error` | `风险 {level}/10` |

> 背景为 `color.withValues(alpha: 0.15)`，圆角 12，字号 13 加粗。
> **使用位置**：`pages/plugins/detail_view.dart`、`pages/plugins/installed_view.dart`。

### 6.4 状态标识

| 标识 | 实现 | 位置 |
|------|------|------|
| 已安装 | `success` 色对勾图标 + "已安装" 文本 | `pages/plugins/discover_view.dart` |
| 有更新 | `TabBar` 的 `Badge` 计数 | `pages/plugins/plugin_manager_page.dart` |
| 已安装数 | `TabBar` 的 `Badge` 计数 | `pages/plugins/plugin_manager_page.dart` |
| 密钥活跃 | `Chip(label: Text('活跃'))` | `pages/e2ee_keys.dart` |
| 联系人分组 | `Chip(label: groupName)` | `pages/contacts.dart` |
| 邮件标签 | `Chip(label: tag)` | `pages/mail_detail/widgets/mail_tag_chips.dart` |
| 发送中 / 已发送 / 发送失败 | 仅存在于 `i18n/app_localizations.dart`（`statusSending` / `statusSent` / `statusFailed`），未以 Chip 形式落地 | — |

---

## 7. Dialog 对话框

### 7.1 AlertDialog (确认对话框)

| 属性 | 值 |
|------|-----|
| 背景 | 主题默认（`app.dart` **未装配** `DialogTheme`，`ComponentTokens.dialogBg` / `dialogBorderRadius` 未接线） |
| 标题 | `textTheme.titleLarge` |
| 内容 | `textTheme.bodyMedium` |
| 确认按钮 | `FilledButton`（见 §1.1） |
| 取消按钮 | `TextButton`（见 §1.3） |
| 内容宽度 | 调用方指定 `SizedBox(width: 400 / 480)` |

> **使用位置**：删除联系人确认（`pages/contacts.dart`）、PGP 密钥导出/删除（`pages/e2ee_keys.dart`）、删除邮件（`pages/mail_detail.dart`）、卸载插件（`pages/plugins/detail_view.dart`）、AI 配置（`pages/settings/dialogs/ai_config_dialog.dart`）、插件安装/仓库/搜索（`pages/plugins/dialogs/*`）。

### 7.2 SimpleDialog (选择对话框)

| 属性 | 值 |
|------|-----|
| 背景 | 主题默认（未装配 `DialogTheme`） |
| 选项 | `ListTile` + `LucideIcons.checkCircle` / `LucideIcons.circle` 前置图标，选中色 `AppColors.primary` |
| 圆角 | 主题默认（`ComponentTokens.dialogBorderRadius` 未接线） |

> **使用位置**：`pages/settings/dialogs/language_picker.dart`（语言选择：简体中文 / English）。
> 主题模式切换不是对话框，而是 `pages/settings.dart` 中的 `SwitchListTile`。

---

## 8. BottomSheet 底部面板

| 属性 | 值 |
|------|-----|
| 背景 | 主题默认（未装配 `BottomSheetTheme`） |
| 标题 | `textTheme.titleMedium` |
| 内边距 | `EdgeInsets.all(16)` |
| 拖拽手柄 | 主题默认 |

> **使用位置**：`widgets/sentinel_banner.dart`（`showModalBottomSheet` 展示 Sentinel 锁定详情列表）。
> 插件安装面板（`pages/plugins/dialogs/install_dialogs.dart`）用的是 `showDialog` + `AlertDialog`，**不是** BottomSheet。

---

## 9. TabBar 标签栏

| 属性 | Default | Selected | Hover |
|------|---------|----------|-------|
| 标签文字 | `tabUnselectedFg` → `textSecondary` | `tabSelectedFg` → `actionPrimary` | — |
| 指示器 | `tabIndicator` → `actionPrimary`（2px） | 同左 | — |
| 背景 | `surface` | — | — |

> `app.dart` **未装配** `TabBarTheme`，上表为设计值；实际渲染走 Material 3 默认。
> **使用位置**：`pages/plugins/plugin_manager_page.dart`（三标签页：发现 / 已安装 / 更新，已安装与更新标签带 `Badge` 计数）。

---

## 10. 搜索

### 10.1 SearchDelegate (整页搜索)

| 属性 | 值 |
|------|-----|
| 提示文字 | 查询为空时显示"输入关键词搜索邮件" |
| 结果列表 | `MailList`（见 §3.2），数据源 `MailService.search(query)` |
| 加载态 | `Center(child: CircularProgressIndicator())` |
| 操作区 | 清除按钮（`LucideIcons.x`）；返回按钮（`LucideIcons.arrowLeft`） |

> **使用位置**：`pages/inbox.dart` 的 `_MailSearchDelegate`（`showSearch` 唤起），`buildResults` 与 `buildSuggestions` 共用同一构建方法。

### 10.2 搜索对话框

| 属性 | 值 |
|------|-----|
| 容器 | `AlertDialog`，内容宽 400 |
| 输入框 | `TextField` + `prefixIcon: Icon(LucideIcons.search)`，`autofocus: true` |
| 结果 | `ListTile`（`dense: true`，图标 size 20），点击后 `selectPlugin` |
| 空结果 | "未找到匹配的插件"，色 `AppColors.gray400` |

> **使用位置**：`pages/plugins/dialogs/search_dialog.dart`。

---

## 11. FloatingActionButton 浮动操作按钮

| 属性 | Light | Dark |
|------|-------|------|
| 背景 | `buttonFabBg` → `actionPrimary` | `buttonFabBg` → `actionPrimary`（dark 下为 `AppColors.primaryLight`） |
| 图标色 | `buttonFabFg` → `textOnPrimary` | 同左 |
| 阴影 | `buttonFabElevation` = 2 | 同左 |
| 圆角 | `buttonBorderRadius` = 12 | 同左 |

> **使用位置**：`flutter/lib/app.dart` 的 `_AppShell`（移动端 `Scaffold.floatingActionButton` "写邮件"；桌面端 `NavigationRail.leading` 内的 mini FAB "写邮件"）、`pages/plugins/plugin_manager_page.dart`（"本地安装" FAB）。
> `pages/inbox.dart` 自身**没有** FAB。

---

## 12. AppBar 顶部导航栏

| 属性 | Light | Dark |
|------|-------|------|
| 背景 | `appbarBg` → `surfaceElevated` | `appbarBg` → `surfaceDefault`（`AppColors.darkSurface`） |
| 标题色 | `appbarFg` → `actionPrimary` | `appbarFg` → `actionPrimary`（dark 下为 `AppColors.primaryLight`） |
| 标题样式 | 字号 `AppText.xl`，`FontWeight.w600` | 同左 |
| 阴影 | `appbarElevation` = 0，`surfaceTintColor: Colors.transparent` | 同左 |
| 滚动后阴影 | `appbarScrolledElevation` = 1 | 同左 |

### 邮箱详情页 AppBar 变体

| 属性 | 值 |
|------|-----|
| 操作按钮 | 星标、已读/未读切换、删除（3 个 `IconButton`） |
| 星标 (on) | `AppColors.warning` |
| 星标 (off) | `LucideIcons.star`，默认色 |
| 已读/未读 | `LucideIcons.mail` / `LucideIcons.mailOpen` |
| 删除 | `LucideIcons.trash2`，色 `AppColors.error` |

> **位置**：`pages/mail_detail.dart`。无"归档"与"更多"按钮。

---

## 13. NavigationBar / NavigationRail 导航栏

### 13.1 NavigationBar (底部导航，移动端)

| 属性 | Light | Dark |
|------|-------|------|
| 背景 | `navBg` → `surfaceElevated` | `navBg` → `surfaceElevated`（`AppColors.darkSurfaceElevated`） |
| 选中指示器 | `navIndicator` → `AppColors.primaryBg` | `navIndicator` → `AppColors.primary` 40 alpha |
| 选中标签 | `navSelectedFg` → `actionPrimary`，字号 `AppText.xs`，`FontWeight.w600` | 同左 |
| 未选中标签 | `navUnselectedFg` → `textSecondary`（`AppColors.gray500`） | `navUnselectedFg` → `textSecondary`（`AppColors.gray400`） |

### 13.2 NavigationRail (侧边导航，桌面/平板)

| 属性 | 值 |
|------|-----|
| 位置 | `app.dart` `_AppShell` 的 `Row` 左侧，`NavigationRailLabelType.all` |
| 顶部 | mini `FloatingActionButton` "写邮件" |
| 目的地 | 收件箱 / 联系人 / 插件 / 设置（与 NavigationBar 同集合） |
| 分隔 | `VerticalDivider(width: 1)` |

> **使用位置**：`flutter/lib/app.dart` 的 `_AppShell`——移动端（`Breakpoints.isMobile`）用 `NavigationBar`，桌面与平板用 `NavigationRail`。两者**均已接线**，不再是"预留"状态。

---

## 14. 模板编辑器 (TemplateEditorWidget)

位于 `flutter/lib/template/template_widget.dart`，已实现。后端由 `rust/src/template/mod.rs`（Mustache-like 引擎）驱动。

| 区域 | 属性 | 值 |
|------|------|-----|
| 编辑区 | 背景 | `AppColors.surface` |
| | 字体 | `monospace`, `AppText.sm` (14px) |
| | 边框 | `AppColors.gray200`（1px） |
| | 圆角 | `AppRadius.md` (6px) |
| | 输入提示 | `{{variable}} / {{#if}} / {{#each}}` |
| 上下文区 | 输入提示 | `{"key": "value"}`（JSON） |
| 预览区 | 背景 | `AppColors.gray50`（不随暗色切换） |
| | 边框 | `AppColors.gray200` |
| | 圆角 | `AppRadius.lg` (8px) |
| | 错误文字 | `AppColors.error`（字号 13） |
| 分隔线 | 1px，`AppColors.gray200`（垂直） | — |
| 比例 | 编辑:预览 = 1:1（`Expanded(flex: 1)`） | 窄屏（宽度 < 600）改为上下排列 |

---

## 15. PixelCanvas 像素画板

位于 `flutter/lib/widgets/pixel_canvas.dart`，**当前未集成到任何页面**。

| 属性 | 值 |
|------|-----|
| 实现 | `CustomPaint` + `_CanvasPlaceholderPainter`（开发期占位渲染） |
| 背景 | `Color(0xFFF0F0F0)` + 棋盘格（`0xFFE0E0E0`，20px） |
| 边框 | `Color(0xFFBDBDBD)`，1.5px |
| 帧指示 | 右上角闪烁点（`0xFF4CAF50`） |
| 尺寸 | 由调用方传入 `width` / `height`；`fps` 可选（0 < fps ≤ 60 时启 `Timer.periodic`） |
| 工厂 | `CanvasFactory.create/destroy/flush`，经 frb 仅传 `textureId` (u64)，不传像素数据 |

> 生产路径计划为 `Texture(textureId: id)` + 平台 `TextureRegistry`（Rust 侧 `xiyuan_canvas_lock/unlock` C FFI 已就绪，Flutter 侧待做）。
> 本节原为 "TerminalView 终端视图"（`widgets/terminal_view.dart`）——该文件在当前仓库中**不存在**，故改列实际存在的 `PixelCanvas`。

---

## 16. 状态管理

### 16.1 Loading 加载态

| 形态 | 属性 | 值 |
|------|------|-----|
| 共享组件 | `LoadingState`（`widgets/loading_state.dart`） | `CircularProgressIndicator(strokeWidth: 2)` + 可选 `label`（色 `colorScheme.outline`） |
| 页面内联 | `Center(child: CircularProgressIndicator())` | `pages/inbox.dart`、`pages/plugins/discover_view.dart`、`pages/e2ee_keys.dart` |
| 按钮内联 | 16×16 `CircularProgressIndicator(strokeWidth: 2)` | `pages/mail_detail/widgets/action_button.dart`、`pages/account_config.dart` |

> `LoadingState` 组件已存在但**未被任何页面引用**；组件令牌 `loadingIndicator` 未在 `app.dart` 装配，指示器颜色走 Material 3 默认。

### 16.2 Empty 空态

| 形态 | 属性 | 值 |
|------|------|-----|
| 共享组件 | `EmptyState`（`widgets/empty_state.dart`） | 图标 size 48、色 `colorScheme.outline`；标题 `textTheme.titleMedium`；副标题字号 13、色 `colorScheme.outline`；可选 `action`；外边距 32 |
| 页面内联 | `LucideIcons.shieldCheck` size 64、`AppColors.gray400` + "暂无 PGP 密钥" | `pages/e2ee_keys.dart` `_buildEmptyState()` |
| 页面内联 | 图标 size 48、`AppColors.gray200` + "暂无可用插件" / "没有匹配「…」的插件" | `pages/plugins/discover_view.dart` |
| 页面内联 | 文本 "收件箱为空"，字号 16、`colorScheme.outline` | `widgets/mail_list.dart` |

> `EmptyState` 组件已存在但**未被任何页面引用**。

### 16.3 Error 错误态

| 位置 | 属性 | 值 |
|------|------|-----|
| `pages/inbox.dart` | 图标 | `LucideIcons.alertCircle` size 48，色 `colorScheme.error` |
| | 标题 / 详情 | "加载失败"（`textTheme.titleMedium`） / 错误文本（字号 13，`colorScheme.outline`） |
| | 重试按钮 | `FilledButton.tonalIcon` + `LucideIcons.refreshCw`，"重试" |
| `pages/plugins/discover_view.dart` | 形态 | 非阻断 `Card`（底色 `AppColors.warning` 8% 透明）+ `LucideIcons.alertTriangle` + `TextButton` "重试" |

> 无共享错误态组件。

### 16.4 SnackBar 消息提示

| 类型 | 背景 | 文字 |
|------|------|------|
| 成功 | 显式设置处用 `AppColors.success` | 默认主题 |
| 错误 | 显式设置处用 `AppColors.error` | 默认主题 |
| 警告 / 信息 | 未显式设置 | 默认主题 |

> 通过 `ScaffoldMessenger.of(context).showSnackBar` 触发。代码中**无** `SnackBarAction`，也**未**显式设置 `duration`（沿用 Material 3 默认）。
> `app.dart` **未装配** `snackBarTheme`，`ComponentTokens.snackbar*` 系列令牌未接线。

---

## 17. 页面私有组件清单

以下组件不进入"通用组件规格"计数，但都是实际存在的 UI 单元：

| 目录 | 组件 | 职责 |
|------|------|------|
| `flutter/lib/widgets/` | `MailList` / `_MailTile` | 邮件列表与列表项（§3.2） |
| | `EmptyState` | 共享空态（§16.2，未接线） |
| | `LoadingState` | 共享加载态（§16.1，未接线） |
| | `SentinelBanner` | 安全哨兵锁定横幅，`MaterialBanner` + `errorContainer`，含"了解"按钮 |
| | `SentinelCompactIndicator` | 紧凑指示器（`IconButton` + `Tooltip`），点击展开 Sentinel 详情 BottomSheet |
| | `PixelCanvas` / `CanvasFactory` | 像素画板（§15，未接线） |
| `flutter/lib/pages/plugins/widgets/` | `PermissionChip` | 插件权限标识（§6.2） |
| | `RiskBadge` | 风险等级徽章（§6.3） |
| | `InstallOption` | 安装方式选项卡（`ListTile` + `AppRadius.md` 边框） |
| `flutter/lib/pages/plugins/dialogs/` | `showInstallDialog` / `showInputInstall` | 插件安装方式选择与输入对话框 |
| | `showRepoManagerDialog` / `showAddRepoDialog` | 仓库管理 / 添加仓库对话框 |
| | `showSearchDialog` | 搜索已安装插件对话框（§10.2） |
| `flutter/lib/pages/mail_detail/widgets/` | `MailHeaderSection` | 邮件头部（发件人/收件人/时间） |
| | `MailTagChips` | 邮件标签 chips（§6.1） |
| | `MailBodyView` | 正文渲染（HTML 净化后） |
| | `MailAttachmentsSection` | 附件列表与下载 |
| | `MailActionBar` | 底部操作栏（回复/全部回复/转发/摘要/翻译/插件功能键） |
| | `ActionButton` | `OutlinedButton.icon` + loading 态（§1.2） |
| | `AiResultCard` | AI 摘要 / 翻译结果卡片 |
| | `pluginIcon` | 插件图标名 → `Lucide` 图标映射函数（默认 `LucideIcons.puzzle`） |
| `flutter/lib/pages/settings/` | `SettingsSection` | 设置分区小标题（标题色 `AppColors.primary`，字号 12，底部 `Divider`） |
| | `showLanguagePicker` | 语言选择对话框（§7.2） |
| | `showAiConfigDialog` | AI 后端配置对话框 |

---

## 附录 A: 令牌速查表

### 原始令牌 (AppColors)

| 用途 | 令牌名 | 值 |
|------|--------|-----|
| 主色 | `primary` | `#66327C` |
| 主色亮 | `primaryLight` | `#77428D` |
| 主色更亮 | `primaryLighter` | `#8F77B5` |
| 主色背景 | `primaryBg` | `#F0E8F4` |
| 辅色 | `secondary` | `#983680` |
| 辅色容器 | `secondaryContainer` | `#8B2671` |
| 第三色 | `tertiary` | `#CC5595` |
| 第三色容器 | `tertiaryContainer` | `#7E1671` |
| 强调色 | `accent` | `#CC5595` |
| 表面色 | `surface` | `#F3EFF5` |
| 表面容器 | `surfaceContainer` | `#E8E0EC` |
| 错误 | `error` | `#DC2626` |
| 成功 | `success` | `#4DB6AC` |
| 警告 | `warning` | `#F59E0B` |
| 中性 50 | `gray50` | `#FAFAFA` |
| 中性 100 | `gray100` | `#F5F5F5` |
| 中性 200 | `gray200` | `#E5E5E5` |
| 中性 400 | `gray400` | `#A1A1A1` |
| 中性 500 | `gray500` | `#71717A` |
| 中性 900 | `gray900` | `#18181B` |
| 白 / 黑 | `white` / `black` | `#FFFFFF` / `#000000` |
| 暗色表面 | `darkSurface` | `#1A1A2E` |
| 暗色高表面 | `darkSurfaceElevated` | `#2A2A3E` |
| 暗色错误 | `darkError` | `#F87171` |
| 暗色第三色容器 | `darkTertiaryContainer` | `#3D2238` |
| 暗色辅色容器 | `darkSecondaryContainer` | `#3D2848` |

### 语义令牌 (SemanticTokens)

`surfaceDefault` / `surfaceElevated` / `surfaceDim` / `surfaceContainer`；`textPrimary` / `textSecondary` / `textDisabled` / `textOnPrimary`；`borderDefault` / `borderFocus` / `borderError`；`actionPrimary` / `actionHover` / `actionPressed` / `actionDisabledBg` / `actionDisabledFg`；`statusSuccess` / `statusWarning` / `statusError`（含各 `*Bg`）；`interactiveHover` / `interactivePressed`。

### 组件令牌 (ComponentTokens)

按钮：`buttonPrimaryBg` / `buttonPrimaryFg` / `buttonPrimaryHoverBg` / `buttonPrimaryPressedBg` / `buttonPrimaryDisabledBg` / `buttonPrimaryDisabledFg` / `buttonBorderRadius` / `buttonOutlineBorder` / `buttonOutlineFg` / `buttonOutlineHoverFg` / `buttonTextFg` / `buttonIconFg` / `buttonIconHoverBg` / `buttonFabBg` / `buttonFabFg` / `buttonFabElevation`。
输入：`inputBg` / `inputBorder` / `inputFocusBorder` / `inputErrorBorder` / `inputText` / `inputPlaceholder` / `inputLabel` / `inputBorderRadius`。
卡片：`cardBg` / `cardBorder` / `cardBorderRadius` / `cardElevation`。
Chip：`chipBg` / `chipSelectedBg` / `chipSelectedFg` / `chipBorder` / `chipBorderRadius`。
对话框：`dialogBg` / `dialogBarrier` / `dialogBorderRadius`（**未在 `app.dart` 装配**）。
标签页：`tabIndicator` / `tabSelectedFg` / `tabUnselectedFg`。
AppBar：`appbarBg` / `appbarFg` / `appbarElevation` / `appbarScrolledElevation`。
导航栏：`navBg` / `navIndicator` / `navSelectedFg` / `navUnselectedFg`。
其他：`scaffoldBg` / `dividerColor` / `loadingIndicator` / `snackbarSuccessBg` / `snackbarErrorBg` / `snackbarWarningBg` / `snackbarInfoBg` / `snackbarFg`。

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

## 附录 B: 响应式断点 (Breakpoints)

位于 `flutter/lib/utils/breakpoints.dart`（类名 `Breakpoints`，枚举 `ScreenSize`）。

| 断点 | 阈值 | 代码中的实际行为 |
|------|-----|----------|
| `mobile` | 宽度 < `mobileMax` (600) | `app.dart` 用 `NavigationBar`；页面水平内边距 `horizontalPadding` = 8 |
| `tablet` | 600 ≤ 宽度 < `tabletMax` (900) | `app.dart` 用 `NavigationRail`（与桌面同）；水平内边距 24 |
| `desktop` | 宽度 ≥ `tabletMax` (900) | `app.dart` 用 `NavigationRail`；水平内边距 48 |

> `Breakpoints` 的实际用途只有两处：`app.dart` 的移动端判定，以及 `horizontalPadding(context)` 的水平内边距。**没有**"双列/三列布局"的自动切换逻辑。
> 使用 `Breakpoints` 的文件：`app.dart`、`pages/account_config.dart`、`pages/compose.dart`、`pages/contacts.dart`、`pages/inbox.dart`、`pages/mail_detail.dart`、`pages/settings.dart`。未使用：`pages/e2ee_keys.dart`、`pages/plugins/*`。

---

## 附录 C: 组件 → 令牌映射索引

| 组件 | 主令牌依赖 |
|------|-----------|
| FilledButton | `buttonPrimaryBg` / `buttonPrimaryFg` / `buttonPrimaryHoverBg` / `buttonPrimaryPressedBg` / `buttonPrimaryDisabledBg` / `buttonPrimaryDisabledFg` |
| OutlinedButton | `buttonOutlineBorder` / `buttonOutlineFg` / `buttonOutlineHoverFg` |
| TextButton | `buttonTextFg` |
| IconButton | `buttonIconFg` / `buttonIconHoverBg` |
| FAB | `buttonFabBg` / `buttonFabFg` / `buttonFabElevation` / `buttonBorderRadius` |
| TextField | `inputBg` / `inputBorder` / `inputFocusBorder` / `inputErrorBorder` / `inputText` / `inputPlaceholder` / `inputLabel` / `inputBorderRadius` |
| Card | `cardBg` / `cardBorder` / `cardBorderRadius` / `cardElevation` |
| MailTile | `colorScheme.surfaceContainerHighest` / `primaryContainer` / `outline` / `tertiary` |
| 插件卡片 | `primaryContainer` / `success` / `gray100` / `gray400` / `gray500` |
| ChoiceChip | `chipBg` / `chipSelectedBg` / `chipSelectedFg` / `chipBorder` / `chipBorderRadius` |
| PermissionChip | `AppColors.warning` / `AppColors.gray500` / `AppColors.success` |
| RiskBadge | `AppColors.success` / `AppColors.warning` / `AppColors.error` |
| AlertDialog | 主题默认（`dialogBg` / `dialogBorderRadius` 未接线） |
| TabBar | `tabIndicator` / `tabSelectedFg` / `tabUnselectedFg`（未装配 `TabBarTheme`） |
| AppBar | `appbarBg` / `appbarFg` / `appbarElevation` / `appbarScrolledElevation` |
| NavigationBar | `navBg` / `navIndicator` / `navSelectedFg` / `navUnselectedFg` |
| Scaffold / Divider | `scaffoldBg` / `dividerColor` |
| TemplateEditor | `AppColors.surface` / `AppColors.gray50` / `AppColors.gray200` / `AppColors.error` / `AppRadius.md` / `AppRadius.lg` |
| PixelCanvas | 画板内部硬编码色（占位实现，无令牌） |
| SnackBar | 默认主题（`snackbar*` 未接线；显式处用 `success` / `error`） |

---

## 附录 D: 未接线 / 待接入清单

| 组件 / 令牌 | 状态 | 位置 |
|------|------|------|
| `ElevatedButton` | `flutter/lib/` 中零使用，`app.dart` 未装配其主题 | — |
| `FilterChip` | `flutter/lib/` 中零使用 | — |
| `LoadingState` | 组件已实现，**未被任何页面引用** | `widgets/loading_state.dart` |
| `EmptyState` | 组件已实现，**未被任何页面引用** | `widgets/empty_state.dart` |
| `PixelCanvas` / `CanvasFactory` | 组件已实现，**未被任何页面引用**；生产路径待接 `TextureRegistry` | `widgets/pixel_canvas.dart` |
| `dialogBg` / `dialogBarrier` / `dialogBorderRadius` | 令牌已定义，`app.dart` 未装配 `DialogTheme` | `tokens/design_tokens.dart` |
| `snackbar*` 系列令牌 | 令牌已定义，`app.dart` 未装配 `snackBarTheme` | `tokens/design_tokens.dart` |
| `loadingIndicator` | 令牌已定义，`app.dart` 未装配加载态主题 | `tokens/design_tokens.dart` |
| `tab*` 系列令牌 | 令牌已定义，`app.dart` 未装配 `TabBarTheme` | `tokens/design_tokens.dart` |
| `switchListTile` 主题 | 未装配 `SwitchListTileTheme`，走 Material 3 默认 | `app.dart` |

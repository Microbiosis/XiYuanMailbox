# xiyuan_mailbox

> 最后核对：2026-12-12（依据：`git ls-files`、仓库源码、`docs/DOC_INVENTORY.md` §3）

XiYuan Mailbox（汐源邮箱）V3.5.3 "Pearl" 的 **Flutter UI 层**。
UI 不直接访问底层资源，所有能力经 flutter_rust_bridge 调用 Rust 宿主（`rust/src/api/`）。

## 规模

| 项 | 值 |
|----|----|
| Dart 源文件 | 76（`flutter/lib/`） |
| 测试文件 | 8（`flutter/test/`） |
| Dart SDK | `>=3.7.0 <4.0.0` |

## 目录结构

| 目录 | 内容 |
|------|------|
| `lib/main.dart`、`lib/app.dart` | 应用入口与 MaterialApp 根组件 |
| `lib/bridge/` | flutter_rust_bridge 自动生成绑定（`api.dart` + `api/` 19 个域文件 + `frb_generated*.dart` + `lib.dart`） |
| `lib/i18n/` | `AppLocalizations`（Dart 硬编码，11 种语言；仓库内无 .arb 文件） |
| `lib/pages/` | 7 个顶层页面 + `mail_detail/widgets/` 8 + `plugins/` 12 + `settings/` 3 |
| `lib/services/` | 状态管理（9 个，含 `sentinel_service.dart`） |
| `lib/template/` | 模板编辑器（实时预览） |
| `lib/tokens/` | 三层设计令牌（AppColors → Semantic → Component） |
| `lib/utils/` | `breakpoints.dart`、`formatters.dart`、`html_sanitizer.dart` |
| `lib/widgets/` | 通用组件（5 个，含 `sentinel_banner.dart`） |

## 开发

```bash
flutter pub get
flutter analyze
flutter test
```

## 相关文档

- 架构：[../docs/ARCHITECTURE.md](../docs/ARCHITECTURE.md)
- 桥接 API：[../docs/API.md](../docs/API.md)
- 组件规格：[../docs/COMPONENT_SPECS.md](../docs/COMPONENT_SPECS.md)

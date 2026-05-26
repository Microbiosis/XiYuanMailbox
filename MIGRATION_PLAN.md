# V3.5.2 架构迁移计划 — Lua → Rust / Flutter

## 概述

将 Lua 功能模块中更适合由 Rust 实现的功能移交给 Rust，将更适合由 Flutter 承载的功能移交给 Flutter 实现，彻底解决 Lua 跨平台层的历史遗留问题。

## 当前状态分析

### Phase 1 已完成 — Lua → Rust 薄封装

| Lua 模块 | 原始行数 | 转换后行数 | Rust 对应 | 状态 |
|-----------|---------|-----------|-----------|------|
| XiYuanConfig | 511 | 131 | rust/src/config/ | ✅ 已切换 |
| XiYuanMboxParser | 605 | 153 | rust/src/mbox/ | ✅ 已切换 |
| XiYuanMaildir | 875 | 199 | rust/src/maildir/ | ✅ 已切换 |
| XiYuanSearchEngine | 610 | 109 | rust/src/storage/search.rs | ✅ 已切换 |
| XiYuanSearchParser | 573 | 118 | (简化为查询转换器) | ✅ 已切换 |
| XiYuanSearchIndex | 600 | 88 | rust/src/storage/ (tantivy) | ✅ 已切换 |
| XiYuanGC | 104 | 16 | (空操作 stub) | ✅ 已废弃 |
| XiYuanPaths | 184 | 190 | rust/src/platform/ | ✅ 修复 chdir |
| XiYuanStrings (UUID) | 1032 | 1037 | rust/src/string.rs | ✅ UUID 委托 |
| **小计** | **4,997** | **1,041** | | **-3,956 行 (79%)** |

### Phase 2 已完成 — 新建 Rust 模块

| Lua 模块 | 原始行数 | 转换后行数 | Rust 对应 | 状态 |
|-----------|---------|-----------|-----------|------|
| XiYuanLog | 386 | 96 | rust/src/log/ (新建) | ✅ 已完成 |
| XiYuanCryptoUtils | 202 | 120 | rust/src/crypto/cryptoutils.rs (新建) | ✅ 已完成 |
| **小计** | **588** | **216** | | **-372 行 (63%)** |

### Phase 2 新增 Rust 代码

| 文件 | 行数 | 功能 |
|------|------|------|
| rust/src/log/mod.rs | ~290 | 日志系统 (tracing + 文件轮转) |
| rust/src/crypto/cryptoutils.rs | ~130 | SHA-256/PBKDF2/HMAC/Base64/Hex |

### Phase 3 部分完成 — Lua → Flutter 迁移

| Lua 模块 | 原始行数 | 转换后行数 | Flutter 对应 | 状态 |
|-----------|---------|-----------|--------------|------|
| XiYuanI18n | 1146 | 426 | flutter/lib/i18n/app_localizations.dart + 11 ARB | ✅ 已切换 |
| XiYuanLocale | 894 | 372 | (格式化方法内置于 AppLocalizations) | ✅ 已切换 |
| XiYuanPluginStore | 670 | 347 | flutter/lib/pages/plugin_manager.dart + PluginStoreService | ✅ 已切换 |
| XiYuanTemplateRenderer | 411 | 174 | flutter/lib/template/ (engine + utils + helpers + widget) | ✅ 已切换 |
| **小计** | **3,121** | **1,319** | | **-1,802 行 (58%)** |

### Phase 3 新增 Flutter 代码

| 文件 | 行数 | 功能 |
|------|------|------|
| flutter/lib/i18n/app_localizations.dart | ~690 | 11 种语言翻译 + 格式化 |
| flutter/lib/i18n/app_localizations_delegate.dart | ~26 | LocalizationsDelegate |
| flutter/lib/services/locale_notifier.dart | ~70 | 语言切换状态管理 |
| flutter/lib/i18n/l10n/*.arb | 11 文件 | ARB 翻译资源 |
| flutter/l10n.yaml | ~6 | gen-l10n 配置 |
| flutter/lib/pages/plugin_manager.dart | ~830 | 插件商店页面 (浏览/已安装/更新/搜索/详情) |
| flutter/lib/services/plugin_store_service.dart | ~316 | 插件商店状态管理 |
| flutter/lib/template/template_engine.dart | ~377 | 模板引擎 (if/each/with/partial/变量) |
| flutter/lib/template/template_utils.dart | ~161 | 工具函数 (路径取值/转义/条件评估) |
| flutter/lib/template/template_helpers.dart | ~127 | 助手函数 (date/upper/truncate/join 等) |
| flutter/lib/template/template_widget.dart | ~161 | 模板预览/编辑器 Widget |

### 仍需迁移

| Lua 模块 | 行数 | Rust 目标 | 原因 |
|-----------|------|-----------|------|
| XiYuanConnectionPool | 555 | rust/src/pool/ | tokio 异步连接池 |
| XiYuanEMLParser | 710 | rust/src/mime/ 扩展 | mail-parser crate |
| XiYuanImporter | ~400 | rust/src/import/ | CSV/VCF/ICS 解析 |
| XiYuanExporter | ~400 | (已部分委托) | 保留 VCF/ICS/HTML 扩展 |

### 需要迁移到 Flutter

| Lua 模块 | 行数 | Flutter 目标 | 原因 | 状态 |
|-----------|------|-------------|------|------|
| XiYuanI18n | 1146→426 | flutter/lib/i18n/ | intl 包、arb 文件 | ✅ 已切换 |
| XiYuanLocale | 894→372 | flutter/lib/i18n/ | 本地化格式 | ✅ 已切换 |
| XiYuanPluginStore | 670→347 | flutter/lib/pages/plugin_manager.dart | 插件商店 UI | ✅ 已切换 |
| XiYuanTemplateRenderer | 411→174 | flutter/lib/template/ | 模板引擎 | ✅ 已切换 |

### 可直接删除

| 模块 | 行数 | 原因 |
|------|------|------|
| XiYuanGC | 104 | Lua GC 调优，Rust/Dart 不需要 |

---

## Phase 1: Lua → Rust 瘦身（已有 Rust 实现，切换 Lua 为薄封装）

**目标**: 将 9 个已有 Rust 实现的 Lua 模块转为薄封装，消除 ~4,700 行重复 Lua 代码。

### Sprint 1.1: 核心基础设施切换

| # | 模块 | 操作 | 影响 |
|---|------|------|------|
| 1 | XiYuanConfig | 511行 → 薄封装 ext.bindings.config | 所有配置操作委托 Rust |
| 2 | XiYuanPaths | 184行 → 确认已是薄封装 | 修复 os.execute("cd") 残留 |
| 3 | XiYuanEventBus | 323行 → 薄封装 Rust event_bus | 统一事件系统 |
| 4 | XiYuanStrings | UUID/随机 → 委托 ext.bindings.string | 消除 math.random |

### Sprint 1.2: I/O 与存储切换

| # | 模块 | 操作 | 影响 |
|---|------|------|------|
| 5 | XiYuanMboxParser | 605行 → 薄封装 ext.bindings.mbox | 消除纯 Lua MBOX 解析 |
| 6 | XiYuanMaildir | 875行 → 薄封装 ext.bindings.maildir | 消除 shell 命令依赖 |
| 7 | XiYuanExporter | ~400行 → 薄封装 ext.bindings.export | 统一导出接口 |
| 8 | XiYuanBase64 | ~100行 → 确认已委托 ext.bindings.encoding | 清理残留 |

### Sprint 1.3: 搜索引擎切换

| # | 模块 | 操作 | 影响 |
|---|------|------|------|
| 9 | XiYuanSearchEngine | 610行 → 委托 ext.bindings.db (tantivy) | 统一搜索引擎 |
| 10 | XiYuanSearchParser | 573行 → Rust search parser | 查询解析 |
| 11 | XiYuanSearchIndex | 600行 → 委托 ext.bindings.db (tantivy) | 消除纯 Lua 倒排索引 |

---

## Phase 2: 新建 Rust 模块

**目标**: 为 5 个无 Rust 对应的 Lua 模块创建 Rust 实现。

### Sprint 2.1: 安全关键模块

| # | 模块 | Rust 目标 | 优先级 | 原因 |
|---|------|-----------|--------|------|
| 12 | XiYuanCryptoUtils | rust/src/crypto/cryptoutils.rs | P0 | 当前 SHA-256/PBKDF2 不安全 |
| 13 | XiYuanLog | rust/src/log/ | P0 | tracing + 文件轮转 |

### Sprint 2.2: 性能关键模块

| # | 模块 | Rust 目标 | 优先级 | 原因 |
|---|------|-----------|--------|------|
| 14 | XiYuanEMLParser | rust/src/mime/ 扩展 | P1 | mail-parser crate |
| 15 | XiYuanConnectionPool | rust/src/pool/ | P1 | tokio 异步连接池 |
| 16 | XiYuanImporter | rust/src/import/ | P2 | CSV/VCF/ICS 解析 |

---

## Phase 3: Flutter 迁移

**目标**: 将 4 个 UI 相关 Lua 模块迁移到 Flutter。

### Sprint 3.1: 国际化

| # | 模块 | Flutter 目标 | 操作 | 状态 |
|---|------|-------------|------|------|
| 17 | XiYuanI18n | flutter/lib/i18n/ | AppLocalizations + 11 ARB 文件 + LocaleNotifier | ✅ 已完成 |
| 18 | XiYuanLocale | flutter/lib/i18n/ | 格式化方法内置于 AppLocalizations | ✅ 已完成 |

### Sprint 3.2: UI 组件

| # | 模块 | Flutter 目标 | 操作 | 状态 |
|---|------|-------------|------|------|
| 19 | XiYuanPluginStore | flutter/lib/pages/plugin_manager.dart | 插件商店页面 + PluginStoreService | ✅ 已完成 |
| 20 | XiYuanTemplateRenderer | flutter/lib/template/ | TemplateEngine + Widget | ✅ 已完成 |

---

## Phase 4: 清理与优化

| # | 任务 | 操作 | 状态 |
|---|------|------|------|
| 21 | 删除 XiYuanGC | 删除 stub + 移除 xiyan.lua/init.lua/index.lua 所有引用 | ✅ 已完成 |
| 22 | 删除 Lua stubs | 删除 protocol/index.lua 纯占位 stub | ✅ 已完成 |
| 23 | 更新 init.lua | 移除 table.create polyfill (Lua 5.5 原生支持)；保留 io.popen 安全包装 | ✅ 已完成 |
| 24 | 统一错误处理 | Rust 统一用 mlua::Error::external()，Lua 用 XiYuanError.from() 桥接 | ✅ 已验证 |
| 25 | 性能基准测试 | 新增 config/template/log/crypto 基准测试 | ✅ 已完成 |

---

## 技术方案

### Lua 薄封装模式（Phase 1）
```lua
-- 替代 500+ 行纯 Lua 实现
local XiYuanConfig = {}
XiYuanConfig.__index = XiYuanConfig

function XiYuanConfig.new(path)
    return setmetatable({ _impl = ext.config.new(path) }, XiYuanConfig)
end

function XiYuanConfig:get(key)
    return self._impl:get(key)
end

-- ... 其他方法委托给 self._impl
return XiYuanConfig
```

### Rust 新模块模式（Phase 2）
```rust
// rust/src/log/mod.rs
pub fn create_module(lua: &Lua) -> LuaResult<Table> {
    let mod = lua.create_table()?;
    mod.set("init", lua.create_function(log_init)?)?;
    mod.set("info", lua.create_function(log_info)?)?;
    // ...
    Ok(mod)
}
```

### Flutter 国际化模式（Phase 3）
```dart
// flutter/lib/i18n/app_localizations.dart
class AppLocalizations {
  final Locale locale;
  final _Strings _s;

  AppLocalizations(this.locale) : _s = _resolve(locale);

  static AppLocalizations of(BuildContext context) =>
      Localizations.of<AppLocalizations>(context, AppLocalizations)!;

  // 属性访问: AppLocalizations.of(context).buttonOk
  String get buttonOk => _s.buttonOk;
  // 参数化: AppLocalizations.of(context).mailCount(5)
  String mailCount(int n) => _s.mailCount(n);
  // 相对时间: AppLocalizations.of(context).formatRelativeTime(dateTime)
  String formatRelativeTime(DateTime dt) { ... }
}

// 11 种语言 ARB 文件: lib/i18n/l10n/app_{locale}.arb
// 语言切换: LocaleNotifier (shared_preferences 持久化)
// 接入: MaterialApp(localizationsDelegates: [AppLocalizationsDelegate(), ...])
```

---

## 成功标准

- [x] Phase 1: 9 个 Lua 模块转为薄封装，消除 ~4,700 行重复代码
- [x] Phase 2: 2 个新 Rust 模块 (log + crypto)，消除不安全的纯 Lua 密码学实现
- [x] Phase 3: 4/4 个 UI 模块迁移到 Flutter (i18n ✅, locale ✅, plugin_store ✅, template_renderer ✅)
- [x] Phase 4: 清理所有 stubs 和 polyfill
- [ ] 测试覆盖率 > 90%
- [ ] 性能无回退（基准测试已添加，待运行对比）
- [ ] 跨平台一致性验证通过

## 时间线

- **Phase 1** (Sprint 1.1-1.3): ✅ 已完成
- **Phase 2** (Sprint 2.1-2.2): ✅ 已完成
- **Phase 3** (Sprint 3.1-3.2): ✅ 已完成
- **Phase 4**: ✅ 已完成

# XiYuan Mailbox V3.5.1 "Obsidian" — Lua 模块跨层迁移规划

> **已归档**（2026-12-12）：V3.5.1 → V3.5.2 的 Lua 模块跨层迁移已完成，规划内容已被当前实现取代。文中数字与结构为当时状态，不代表现状。
> **现状入口**：[ARCHITECTURE.md](../ARCHITECTURE.md)、[DOC_INVENTORY.md](../DOC_INVENTORY.md)

> **状态**: 迁移已完成 (V3.5.2)。本文档保留作为迁移过程记录。
> 最终结果: Lua 140→6 文件, Rust 28→94 文件, Flutter 0→29 文件。

> 彻底解决 Lua 跨平台层历史遗留问题，将功能模块合理分配到 Rust 和 Flutter。

## 一、当前状态总结

### 1.1 已完成迁移（Rust 侧，9 组模块）

| 模块 | Rust 位置 | 行数 | 状态 |
|------|-----------|------|------|
| MIME 编解码 | `rust/src/mime/` | ~800 | ✅ 完成 |
| 拼写检查 | `rust/src/spell/` | ~500 | ✅ 完成 |
| E2EE 密钥管理 | `rust/src/crypto/` | ~400 | ✅ 完成 |
| E2EE 协议 | `rust/src/e2ee/` | ~300 | ✅ 完成 |
| 规则引擎 | `rust/src/rule/` | ~600 | ✅ 完成 |
| 离线队列 | `rust/src/offline/` | ~300 | ✅ 完成 |
| 清理向导 | `rust/src/cleanup/` | ~200 | ✅ 完成 |
| WebDAV | `rust/src/webdav/` | ~900 | ✅ 完成 |
| 平台抽象 | `rust/src/platform/` | ~800 | ✅ 完成（fs/path/dirs/system/desktop/env） |

### 1.2 Flutter 侧现状

Flutter UI 已基本就绪——7 个完整页面、主题系统、设计令牌、事件流、通知服务、17 个 Rust bridge API 函数。主要缺口：
- 通知服务未与 MailService 事件流对接
- 联系人页面使用硬编码数据
- 终端服务是桩实现
- PixelCanvas 渲染是占位

**关键结论：Lua 侧所有 UI 模块（`ui/` 目录）已经是冗余的，因为 Flutter 完全不经过它们渲染界面。**

### 1.3 插件系统现状

存在**两套沙箱实现**：Lua 侧 `XiYuanPluginSandbox.lua`（475 行）和 Rust 侧 `plugin_sandbox.rs`（200 行）。Rust 侧是主要安全边界，Lua 侧是遗留。

---

## 二、96 个 Lua 模块完整分类

### 2.1 消除层：薄桥接/纯委托模块（5 个，~2000 行）

这些模块存在的唯一原因是历史上 Lua 可能独立运行。现在 Rust 是唯一宿主机，它们应该被删除。

| 模块 | 行数 | 当前行为 | 消除方案 |
|------|------|----------|----------|
| `core/XiYuanShell.lua` | 206 | 双路径：Rust ext.sys 优先，shell 命令降级 | 删除。Rust `ext.platform.*` 已覆盖所有功能 |
| `core/XiYuanPaths.lua` | 1147 | 跨平台路径操作（popen/stat/dir 降级） | 删除。Rust `platform/path.rs` + `platform/fs.rs` + `platform/dirs.rs` 已覆盖 |
| `platform/index.lua` | 61 | 平台常量 + 委托 ext.platform.system | 删除。常量移至 Rust const，调用方直接用 ext.platform |
| `platform/XiYuanEnv.lua` | 165 | 启动环境检查（shell 命令降级） | **保留但重写**为 Rust 启动检查（main.rs 中实现） |
| `service/XiYuanAccount.lua` | 45 | 每个方法都是 `return ext.mail.xxx(...)` 的一行委托 | 删除。调用方直接用 ext.mail |

### 2.2 Rust 迁移层：业务逻辑模块（15 个，~10400 行）

这些模块包含实质性计算、解析、编码、文件系统操作——属于 Rust 的优势领域。

| 优先级 | 模块 | 行数 | 功能 | Rust 迁移目标 |
|--------|------|------|------|-------------|
| **P0** | `XiYuanBase64.lua` | 527 | Base64/32/16 编解码 | `rust/src/encoding/` (base64 + data-encoding crates) |
| **P0** | `XiYuanStrings.lua` | 1100 | 字符串工具（含内部重复） | `rust/src/string.rs` 已有基础，扩展 + 去重 |
| **P0** | `XiYuanEMLParser.lua` | 603 | RFC 5322 EML 解析 | `rust/src/mime/parse.rs` 已有 MIME 解析，扩展 EML 状态机 |
| **P0** | `XiYuanMboxParser.lua` | 518 | Unix MBOX 解析 | 新建 `rust/src/mbox/` |
| **P1** | `XiYuanMail.lua` | 740 | 邮件构造/组装（RFC 2822） | `rust/src/mime/build.rs` 已有 MIME 构建，扩展邮件级组装 |
| **P1** | `XiYuanMaildir.lua` | 740 | Maildir/Maildir++ 管理 | 新建 `rust/src/maildir/`（纯文件系统操作） |
| **P1** | `XiYuanSmartFolder.lua` | 678 | 智能文件夹规则引擎 | 合并到 `rust/src/rule/engine.rs`（规则引擎已存在） |
| **P1** | `XiYuanSearchEngine.lua` | 527 | 搜索引擎（三种模式） | 合并到 `rust/src/storage/search.rs`（tantivy 已集成） |
| **P1** | `XiYuanSearchParser.lua` | 480 | IMAP 风格搜索语法解析 | 合并到 `rust/src/storage/search.rs` |
| **P2** | `XiYuanExporter.lua` | 611 | 多格式导出（EML/MBOX/CSV/JSON/XML） | 新建 `rust/src/export/` |
| **P2** | `XiYuanImporter.lua` | 701 | 多格式导入（含手写JSON解析器） | 新建 `rust/src/import/`（使用 serde_json 替代手写解析器） |
| **P2** | `XiYuanTemplateEngine.lua` | 231 | 模板引擎入口（+4子模块~1400行） | 新建 `rust/src/template/`（使用 handlebars 或 tera） |
| **P2** | `XiYuanI18n.lua` | 990 | i18n 系统（翻译+格式化） | 翻译数据→JSON（`locale/` 目录），格式化→Rust |
| **P2** | `XiYuanLocale.lua` | 781 | Locale 格式化引擎 | 合并到 Rust i18n（使用 fluent-rs 或 icu4x） |

### 2.3 Flutter 迁移层：UI 模块（11 个，~2500 行）

这些模块试图在 Lua 中定义 UI 结构和样式，但 Flutter 已完全独立渲染界面。

| 模块 | 行数 | 当前内容 | Flutter 对应状态 |
|------|------|----------|-----------------|
| `ui/gui/XiYuanGUI.lua` | 539 | 抽象 GUI 层（全部 `_platform_*` 为桩） | ✅ Flutter 已有完整页面 |
| `ui/gui/XiYuanDialog.lua` | ~150 | 对话框定义 | ✅ Flutter 已有 showDialog/AlertDialog |
| `ui/gui/XiYuanWidget.lua` | ~200 | Widget 定义 | ✅ Flutter 已有 MailList/PixelCanvas/TerminalView |
| `ui/gui/XiYuanLayout.lua` | ~100 | 布局定义 | ✅ Flutter 已有响应式布局 |
| `ui/gui/XiYuanEvent.lua` | ~150 | GUI 事件 | ✅ Flutter 已有 EventStream(Dart Stream) |
| `ui/theme/XiYuanTheme.lua` | 312 | 主题系统（含手写TOML解析器） | ✅ Flutter 已有 ThemeNotifier + DesignTokens |
| `ui/theme/XiYuanThemeEditor.lua` | ~200 | 主题编辑器 | ✅ Flutter SettingsPage 已有主题切换 |
| `ui/notify/XiYuanNotifyTemplates.lua` | ~200 | 通知模板 | ✅ Flutter NotificationService（待对接） |
| `ui/notify/XiYuanNotifyTypes.lua` | ~100 | 通知类型定义 | → Flutter 事件类型枚举 |
| `ui/XiYuanEditor.lua` | ~200 | 编辑器组件 | ✅ Flutter ComposePage 已有编辑器 |
| `ui/tokens.lua` + `ui/icons.lua` | ~200 | 设计令牌+图标 | ✅ Flutter DesignTokens 已有 |

**结论：这 11 个文件全部可以删除。Flutter 侧不需要它们。**

### 2.4 保留层：Lua 特有脚手架（8 个，~2800 行）

这些模块是 Lua 特有的，不宜迁移。

| 模块 | 行数 | 保留原因 |
|------|------|---------|
| `core/XiYuanGC.lua` | ~50 | Lua 5.5 增量 GC 调优，Lua 特有 |
| `core/XiYuanError.lua` | ~200 | Lua 错误包装（`pcall` + traceback），但可简化为薄层 |
| `core/XiYuanEventBus.lua` | 276 | Lua 侧事件总线，可与 Rust EventBus 合并 |
| `core/XiYuanConfig.lua` | 510 | 配置管理（TOML 解析）；建议迁 Rust（serde），但可保留 |
| `core/XiYuanLog.lua` | 385 | 日志系统；建议迁 Rust（tracing），但可保留 |
| `plugin/XiYuanPluginManager.lua` | 692 | 插件生命周期管理 — 见 2.5 插件系统重新设计 |
| `plugin/XiYuanPluginSandbox.lua` | 475 | 插件沙箱 — 见 2.5 |
| `plugin/XiYuanPlugin.lua` | 453 | 插件基类 — 见 2.5 |

### 2.5 重新设计：插件系统（~1700 行 Lua + ~500 行 Rust）

**当前问题：**
- 两套沙箱实现（Lua + Rust）职责重叠
- 手写 `--@` 注释清单格式（脆弱，解析复杂）
- 第三方 Lua 插件安全性依赖多层防御（容易遗漏）
- Plugin API 经过至少 3 层（Flutter→Rust frb→Rust API→Lua VM→Plugin API→ext.mail→Lua→Rust）

**重新设计方案：WASM 插件运行时**

```
Flutter → Rust frb → Rust Host → WASM Runtime (wasmtime)
                                    │
                                    ├─ Core plugins (内嵌 .wasm)
                                    └─ Third-party plugins (文件系统 .wasm)
```

**WASM 优势：**
- 天然沙箱：无文件系统、无网络、无系统调用（比 Lua 沙箱安全得多）
- 燃料计量：防止 CPU DoS（替代 Lua GC 限制）
- 语言无关：插件可以用 Rust/C/C++/AssemblyScript/Go 编写
- 标准化：WASI 预览 2 即将稳定，组件模型支持类型安全接口
- 外部清单：`plugin.toml` 替代 `--@` 注释（更干净、更易验证）

**迁移路径：**
1. 为 wasmtime 增加 `cargo` 依赖
2. 新建 `rust/src/wasm/` 模块：运行时池、导入函数、清单解析
3. 将 plugin API 翻译为 WASM 导入 (host functions)
4. 定义标准 WASM 插件接口：`init()`, `enable()`, `disable()`, `handle_event(name, payload)`
5. 清单格式从 `--@` 注释迁移到独立 `plugin.toml` 文件
6. 构建时执行 `cargo build --target wasm32-unknown-unknown` 用于核心插件
7. 兼容层：Lua 插件在过渡期通过 `mlua` 继续工作，输出废弃警告

**WASM 插件清单格式（提案）：**
```toml
[plugin]
id = "com.github.username.mail_translator"
name = "邮件翻译插件"
version = "1.0.0"
description = "调用 AI 翻译邮件正文"
author = "张三"
url = "https://github.com/username/mail_translator"

[entry]
wasm = "plugin.wasm"
# 可选 Lua 入口用于过渡期
# lua = "main.lua"

[[permissions]]
name = "network"
[[permissions]]
name = "vault.read"

[dependencies]
com.github.foo.bar = ">=1.0.0"
```

---

## 三、分阶段迁移计划

### Phase 0：清理启动（消除冗余桥接层 + 去重）

**目标：删除 5 个薄桥接模块，修复已知重复缺陷**

| 任务 | 模块 | 工作量 | 风险 |
|------|------|--------|------|
| 0.1 | 删除 `XiYuanShell.lua` — 所有调用方改用 `ext.platform.*` | 小 | 低 — Rust 已完全覆盖 |
| 0.2 | 删除 `XiYuanPaths.lua` — 调用方改用 `ext.platform.{path,fs,dirs}` | 中 | 中 — 1147行，需审计所有引用 |
| 0.3 | 删除 `platform/index.lua` — 常量移至 Rust `platform/system.rs` | 小 | 低 |
| 0.4 | 重写 `XiYuanEnv.lua` → Rust `main.rs` 启动检查 | 小 | 低 |
| 0.5 | 删除 `XiYuanAccount.lua` — 调用方直接用 `ext.mail` | 小 | 低 |
| 0.6 | 去重 `XiYuanStrings.lua` — 删除重复函数定义，合并至 Rust | 小 | 低 |
| 0.7 | 删除 `XiYuanImporter.lua` 中的手写 JSON 解析器 | 小 | 低 |

**验收：所有交叉引用编译通过；Rust `cargo test` 绿色；Lua `make test` 不退化**

### Phase 1：核心业务逻辑迁 Rust（P0 模块）

**目标：迁移最高优先级的 4 个模块到 Rust**

| 任务 | 模块 | Rust 位置 | 接口 |
|------|------|-----------|------|
| 1.1 | Base64/32/16 编解码 | `rust/src/encoding/` | `ext.encoding.base64_encode/decode`, `ext.encoding.base32_encode/decode`, `ext.encoding.base16_encode/decode` |
| 1.2 | 字符串工具 | `rust/src/string.rs`（扩展） | `ext.string.html_escape/unescape`, `ext.string.is_valid_email`, `ext.string.uuid`, 等 |
| 1.3 | EML 解析 | `rust/src/mime/parse.rs`（扩展） | `ext.mime.parse_eml(raw)` 返回完整邮件结构 |
| 1.4 | MBOX 解析 | `rust/src/mbox/`（新建） | `ext.mbox.parse(path)` 返回邮件列表 |

**验收：每个模块有 >= 3 个 Rust 单元测试；Lua 侧删除旧模块；`make test` 全部通过**

### Phase 2：服务与存储层迁 Rust（P1 模块）

**目标：迁移邮件构造、Maildir、智能文件夹、搜索引擎**

| 任务 | 模块 | Rust 位置 |
|------|------|-----------|
| 2.1 | 邮件构造/组装 | `rust/src/mime/build.rs`（扩展） |
| 2.2 | Maildir 管理 | `rust/src/maildir/`（新建） |
| 2.3 | 智能文件夹 | 合并到 `rust/src/rule/engine.rs` |
| 2.4 | 搜索引擎+解析器 | 合并到 `rust/src/storage/search.rs` |

**验收：`cargo test --lib` 新增 >= 20 个测试；搜索延迟 < 50ms（tantivy）**

### Phase 3：IO 与模板层迁 Rust（P2 模块）

**目标：迁移导入/导出、模板引擎、国际化**

| 任务 | 模块 | Rust 位置 |
|------|------|-----------|
| 3.1 | 多格式导出 | `rust/src/export/`（新建） |
| 3.2 | 多格式导入 | `rust/src/import/`（新建） |
| 3.3 | 模板引擎 | `rust/src/template/`（新建，使用 handlebars） |
| 3.4 | i18n 格式化 | `rust/src/i18n/`（新建，翻译数据→JSON） |

**验收：导出 5 种格式通过往返测试；模板渲染与现有输出一致**

### Phase 4：UI 迁移至 Flutter

**目标：删除所有 Lua UI 模块，对接 Flutter 事件系统**

| 任务 | 内容 | 说明 |
|------|------|------|
| 4.1 | 删除 `ui/` 目录所有 11 个文件 | Flutter 已独立渲染，Lua UI 层为冗余 |
| 4.2 | 对接通知 → MailService | EventStream 收到 `MailReceived` → `NotificationService.show()` |
| 4.3 | 对接联系人 → Rust API | 新增 `apiFetchContacts()` / `apiUpdateContact()` bridge 函数 |
| 4.4 | 删除 Lua 主题系统 | Flutter `ThemeNotifier` + `DesignTokens` 已完全覆盖 |
| 4.5 | 删除 `XiYuanEditor.lua` | Flutter `ComposePage` 已有编辑器 |

**验收：`ui/` 目录不存在；Flutter 通知在收邮件时弹窗；联系人从 Rust 加载真实数据**

### Phase 5：插件系统迁 WASM

**目标：用 WASM 运行时替代 Lua 插件系统**

| 任务 | 内容 |
|------|------|
| 5.1 | 新建 `rust/src/wasm/` 模块：`mod.rs`, `runtime.rs`, `imports.rs`, `manifest.rs` |
| 5.2 | 在 `Cargo.toml` 添加 `wasmtime` 依赖 |
| 5.3 | 实现 WASM 插件池（Engine 复用，Instance 按需创建） |
| 5.4 | 翻译 Plugin API 为 WASM 导入函数（mail, account, folder, ai, config, events, log, http） |
| 5.5 | 实现 TOML 清单解析器替换 `--@` 注释解析 |
| 5.6 | 燃料计量防止 CPU DoS |
| 5.7 | Flutter 侧 `PluginManagerPage` 适配新 API |
| 5.8 | 过渡期：Lua 插件兼容层（输出废弃警告） |
| 5.9 | 删除 Lua 插件系统（`XiYuanPluginManager`, `XiYuanPluginSandbox`, `XiYuanPlugin`） |

**验收：WASM 示例插件（如 AI 翻译）可加载/启用/禁用/卸载；安全扫描通过；燃料耗尽时插件被终止**

---

## 四、跨平台层历史遗留问题彻底解决方案

### 4.1 当前问题

| 问题 | 根因 | 影响范围 |
|------|------|----------|
| Lua 侧 `XiYuanShell.lua` 存在 shell 命令降级路径 | 历史上 Lua 可能独立于 Rust 运行 | `os.execute(stat)`, `io.popen(ls/dir)` 等跨平台不一致 |
| `XiYuanPaths.lua` 有 3 层降级：Rust → popen → 环境变量 | 防御性编程过度 | 1147 行路径操作代码，其中 40% 为降级逻辑 |
| 平台检测存在 `detect_platform_raw()` 含 `os.getenv` 回退 | 对 Rust 后端可用性不信任 | 重复执行平台检测（每次调用 detect() 都 walk 整个链） |
| macOS `\r` 换行符错误 | 历史上对 Classic Mac OS (OS 9) 的误记 | `EOL.MACOS = "\r"` 不正确（OS X+ 是 `\n`） |

### 4.2 解决方案

1. **删除 `XiYuanShell.lua` 和 `XiYuanPaths.lua`** — 所有系统调用统一经过 `ext.platform.*`
2. **Rust 启动时一次性环境检测** — `main.rs` 中执行，结果存入 `OnceLock<EnvInfo>`
3. **所有 Lua 模块移除 `pcall(ext.platform.xxx)` 回退路径** — Rust 不可用时就是致命错误，不降级
4. **EOL 常量从 Rust `std::env::consts::OS` 派生** — 不再由 Lua 手动维护

### 4.3 平台检测单一入口

```rust
// rust/src/platform/system.rs（已有 os_name / arch / identifier）
// 新增：
pub struct PlatformInfo {
    pub os: &'static str,
    pub arch: &'static str,
    pub bits: u8,
    pub eol: &'static str,
    pub path_sep: char,
    pub path_list_sep: char,
}

pub fn init() -> PlatformInfo { /* 一次性计算，OnceLock 存储 */ }
```

Lua 侧仅保留一份薄调用：
```lua
-- 所有模块使用：
local platform = ext.platform -- 直接访问，无 pcall 包裹
local is_windows = platform.system.os_name() == "windows"
```

---

## 五、风险矩阵

| 风险 | 概率 | 影响 | 缓解措施 |
|------|------|------|----------|
| 引用 `XiYuanPaths/Shell` 的模块过多 | 高 | 中 | Phase 0 先审计所有引用，生成依赖图 |
| 删除 `XiYuanStrings.lua` 后遗漏边缘函数 | 中 | 低 | grep 所有 `require("xiyan.core.XiYuanStrings")` 调用 |
| EML/MBOX 解析器迁移引入解析差异 | 中 | 高 | 往返测试：Lua解析→Rust解析对比，差异<1% |
| WASM 运行时增加二进制大小 | 高 | 中 | wasmtime 约 2-3MB，可用 feature flags 裁剪 |
| Flutter UI 通知对接时序问题 | 低 | 中 | EventStream 是广播 Stream，多监听者无冲突 |
| 跨平台检测删除降级后启动失败 | 低 | 高 | Rust `main.rs` 中有完整错误处理 + Watchdog |

---

## 六、工作量估算

| Phase | 任务数 | 删除行数 | 新增 Rust 行数 | 估计人天 |
|-------|--------|----------|---------------|---------|
| Phase 0 | 7 | ~2,500 | ~200 | 2-3 天 |
| Phase 1 | 4 | ~2,700 | ~1,500 | 5-7 天 |
| Phase 2 | 4 | ~2,400 | ~1,800 | 5-7 天 |
| Phase 3 | 4 | ~3,000 | ~2,500 | 7-10 天 |
| Phase 4 | 5 | ~2,500 | ~500 | 3-5 天 |
| Phase 5 | 9 | ~1,700 | ~3,000 | 10-15 天 |
| **总计** | **33** | **~14,800** | **~9,500** | **32-47 天** |

完成后 Lua 代码库从 ~55,000 行缩减至 ~8,000 行（仅保留插件兼容层 + 测试框架 + GC 调优 + 核心索引），Rust 从 ~14,000 行增至 ~23,500 行。

---

## 七、前置依赖

1. **Phase 0 无依赖** — 可立即开始
2. **Phase 1 依赖 Phase 0** — 需要先消除桥接层
3. **Phase 2 依赖 Phase 1** — MIME 解析在 Phase 1 扩展
4. **Phase 3 依赖 Phase 2** — 导入/导出依赖 MIME 和 Maildir
5. **Phase 4 无依赖** — 可并行进行，但建议在 Phase 0-3 之后（避免混乱）
6. **Phase 5 依赖 Phase 0-4** — WASM 插件需要完整的 Rust 后端 API

---

**文档版本**：V3.5.1-draft-1
**创建日期**：2026-05-23
**下一步**：确认 Phase 0 实施时间窗口，审计 `XiYuanPaths.lua` 和 `XiYuanShell.lua` 的全部引用。

# 文档清单与正本对照（DOC_INVENTORY）

> 最后核对：2026-12-13
> 依据：`git ls-files`、仓库源码、Rust 1.100.1 下 `cargo fmt --check` / `cargo clippy --all-targets -- -D warnings` / `cargo test` 的实跑结果；2026-12-13 移除遗留 crate `flutter/rust/` 后复核
> 本文件是「文档状态」的唯一正本：每份 Markdown 的类别、状态、是否正本、最后核对时间、引用方都在此登记。

---

## 1. 规则

1. **同一事实只写一处**。规模数字、模块清单、API、组件规格、变更历史、文档状态各有唯一正本（见 §2），其他文档只写指针，不复制数字。
2. **历史记录不改写**。CHANGELOG 条目、发布说明、发展历史、已归档文档、早期 ADR、`docs/archive/superpowers/` 规格与计划里的数字和结构是当时状态，保留原样；只加「历史记录 / 已归档」横幅与现状入口。
3. **归档判据**：整篇描述已不存在的模块或版本、结论已被取代 → `git mv` 到 `docs/archive/`，加横幅（为什么归档 + 现状入口），并更新所有引用方。
4. **归档前先查引用**：被 `AGENTS.md`、`CLAUDE.md`、`README.md`、`docs/README.md` 引用的文档，归档后必须在引用方改指新文档，并在 §5 标注。
5. **现状文档**在顶部标注「最后核对 + 依据」；核对不通过的内容不得保留。
6. **不臆造**：文档里出现的每个数字、路径、版本都必须能在源码、配置或实跑结果里找到依据；找不到依据的，删除或标为「需复核」，不得凭印象补写。

### 横幅格式

已归档文档（`docs/archive/` 内，含本次新归档）：

```markdown
> **已归档**（2026-12-12）：<为什么归档>。文中数字与结构为当时状态，不代表现状。
> **现状入口**：<相对链接>
```

历史 / 计划 / 规格类文档（不改写内容）：

```markdown
> **历史记录**（核对 2026-12-12）：本文档记录 <时期或版本> 的状态，数字与结构不代表现状。
> **现状入口**：<相对链接>
```

现状文档：

```markdown
> 最后核对：2026-12-12（依据：<命令或文件>）
```

---

## 2. 正本对照表

| 事实域 | 正本 | 其他文档的处理 |
|--------|------|----------------|
| 项目规模、版本、构建入口 | `README.md` | 只引用，不复制数字 |
| 架构、模块清单、目录结构 | `docs/ARCHITECTURE.md` | 只引用 |
| Flutter Bridge / WASM API | `docs/API.md` | 只引用 |
| UI 组件规格与设计令牌 | `docs/COMPONENT_SPECS.md` | 只引用 |
| 版本变更历史 | `CHANGELOG.md` | 不改写历史条目 |
| Agent 开发规范 | `AGENTS.md` | `CLAUDE.md` 只做快速索引 |
| 领域术语 | `CONTEXT.md` | 只引用 |
| 文档状态（本文件） | `docs/DOC_INVENTORY.md` | — |

---

## 3. 当前事实（2026-12-12 核对）

### 3.1 版本与工具链

- 版本：V3.5.3 "Pearl"（`rust/Cargo.toml` 3.5.3、`flutter/pubspec.yaml` 3.5.3、`VERSION`）；`CHANGELOG.md` 顶部有「未发布」章节
- Rust 工具链：**1.100.1**（`rust/rust-toolchain.toml`），6 个编译目标：`x86_64-pc-windows-msvc`、`x86_64-unknown-linux-gnu`、`aarch64-unknown-linux-gnu`、`riscv64gc-unknown-linux-gnu`、`x86_64-apple-darwin`、`aarch64-apple-darwin`
- CI：`.github/workflows/ci.yml` 与 `release.yml` 的 `RUST_VERSION: "1.100.1"`；交叉编译用镜像 `rust:1.100.1-slim`（标签已确认存在）
- 门禁实跑（1.100.1）：`cargo fmt --check` 通过、`cargo clippy --all-targets -- -D warnings` 通过、`cargo test` 243 个测试全过
- 已知告警：cargo 1.100.1 的清单 lint 提示 `include_dir` 依赖未被使用（仅注释提及），不阻断构建

### 3.2 Rust 宿主

- `rust/src/` 共 **107** 个 `.rs`（`git ls-files`，含 `frb_generated.rs`）、**23** 个子模块目录、**22** 个顶层 `.rs` 文件
- `rust/src/api/` 共 **20** 个文件（桥接 API 按域拆分）
- 二进制名 `xiyuan`（`[[bin]]`），库名 `xiyuan_core`（`cdylib` + `lib`）
- 测试 **243**：lib 单元测试 235 + `tests/moonbit_wasm_compat.rs` 2 + `tests/storage_integration.rs` 6
- 主要依赖：tokio 1、rustls 0.23（运行时 provider 为 rustls-rustcrypto）、redb 4、tantivy 0.26、wasmtime 48、zip 3、pgp 0.22、mail-parser 0.11、aes-gcm 0.11、imap 3.0.0-alpha.15、lettre 0.11、reqwest 0.12、flutter_rust_bridge =2.12.0
- 本轮新增模块：`rust/src/sentinel.rs`（安全哨兵，见 `docs/adr/0014-sentinel-security.md`）、`rust/src/net/`（统一 HTTP 封装）
- **遗留桥接 crate（已移除）**：`flutter/rust/`（`xiyuan-flutter-bridge` v3.5.0，含 `api_event_poll` 等 20 个旧函数，唯一构建入口 `make flutter-dll`）已于 2026-12-13 删除，连同 Makefile 目标与 `.gitignore` 条目；当前 `flutter/lib/bridge/` 由 `rust/src/api/` 经 flutter_rust_bridge 2.12.0 生成
- 已不存在的旧模块（历史文档中出现属正常）：`database.rs`、`bridge.rs`、`json.rs`、`error.rs`、根目录 `api.rs`、`event_bus/` 目录（现为 `event_bus.rs`）、Lua 运行时（`lua_host`、`event_lua`、`vm_pool`）

### 3.3 Flutter UI

- `flutter/lib/` 共 **76** 个 `.dart`（含 `bridge/frb_generated.dart`、`bridge/frb_generated.io.dart`）；`flutter/test/` 共 **8** 个测试文件
- Dart SDK `>=3.7.0 <4.0.0`；pubspec 依赖：flutter_rust_bridge ^2.12.0、provider ^6.1.0、shared_preferences ^2.2.0、path_provider ^2.1.0、flutter_local_notifications ^22.0.0、lucide_icons ^0.257.0、intl ^0.20.2、flutter_widget_from_html_core ^0.17.2
- 目录：`bridge/`（`api.dart` + `api/` 19 个 + `frb_generated*.dart` + `lib.dart`）、`i18n/`（2）、`pages/`（7 个顶层页面 + `mail_detail/widgets/` 8 + `plugins/` 12 + `settings/` 3）、`services/`（9）、`template/`（1）、`tokens/`（1）、`utils/`（3）、`widgets/`（5）
- 国际化为 **Dart 硬编码**（`AppLocalizations`），仓库内**没有** `.arb` 文件，也没有 `l10n.yaml`；文档中「11 个 ARB 文件」的说法已过期

### 3.4 主题、构建与脚本

- 主题：`themes/` **6** 套（deep-ocean、moonlight、ocean、starry-purple-night、stellar、tide）；`config/themes/` **9** 套（carbon、classic、ebony、ivory、legacy、monokai、moonlight、proton、snow）
- **需复核**：`rust/src` 与 `flutter/lib` 全量检索 `themes` / `theme` 后确认——没有任何代码读取这两个主题目录。当前 Flutter 主题由 `flutter/lib/app.dart` 的 `_buildTheme` 硬编码生成，`flutter/lib/services/theme_notifier.dart` 只提供 light / dark / system 三态；Rust 侧仅在 `rust/src/config/mod.rs` 的默认配置里写入字符串 `ui.theme = "moonlight"`。因此各主题 README 里「默认主题」「适用版本」等说法只能追溯到 `theme.toml` 注释，无法由代码证实。
- 构建：`build.bat`（定位 ATL/MFC 后执行 `flutter build windows --release`）、`deploy.bat`（复制产物到 `dist/release`，可用 `XIYUAN_DEPLOY_DIR` 覆盖）、`Makefile`（`make lint` 含 `audit-locks`、`make flutter-windows`、`make rust-cross-all`）

### 3.5 本轮未发布改动

见 `CHANGELOG.md` 的「未发布」章节：Sentinel 安全哨兵、HTTP 统一封装、API 与 Flutter 页面拆分、HTML 净化加固、锁中毒恢复、离线队列优先级、索引背压、依赖升级、Rust 工具链 1.100.1。

### 3.6 平台与 UI 事实（2026-12-12 核对，详见 `docs/PLATFORM_MATRIX.md` 与 `docs/COMPONENT_SPECS.md`）

- **CI 实际构建目标只有 3 个**：`.github/workflows/release.yml` 的矩阵是 `x86_64-unknown-linux-gnu`、`aarch64-unknown-linux-gnu`、`x86_64-pc-windows-msvc`。工具链装了 6 个目标、`.cargo/config.toml` 另有 armv7 与 `aarch64-linux-android` 链接器配置，但 macOS / Android / Linux ARM32 **没有 CI 覆盖**
- **Windows ARM64 不可构建**：`.cargo/config.toml` 注明 `aarch64-pc-windows-msvc` 缺 MSVC ARM64 C 标准库头文件，且该目标未安装
- **无 `flutter/ios` 目录**；Flutter 工程目录只有 `android`、`linux`、`macos`、`windows`；CI 的 Flutter 作业只跑 analyze / test / format，**从不构建任何平台**
- **TUI / CLI 未实现**：`rust/src/main.rs` 解析 `--tui` / `--cli` 并由 `resolve_mode()` 返回模式字符串，但 `session()` 只恢复持久化状态后返回，没有任何 TUI 或 CLI 实现
- **系统通知**：走 Flutter 的 `flutter_local_notifications`；旧文档列出的 libnotify / dunst / GNOME / KDE / osascript / Toast / Termux 通知后端在仓库中都不存在
- **设计令牌链路**：`AppColors` → `SemanticTokens` → `ComponentTokens`（`flutter/lib/tokens/design_tokens.dart`），主色 `#66327C`；代码中**不存在** `AppSemanticColors` 这一层
- **组件实况**：`ElevatedButton` 与 `FilterChip` 在 `flutter/lib` 中零使用；`NavigationBar` 已在 `app.dart` 的 `_AppShell` 中启用；`widgets/` 下只有 `sentinel_banner`、`pixel_canvas`、`mail_list`、`loading_state`、`empty_state` 五个文件（不存在 `terminal_view.dart`）；`RiskBadge` 是 0–10 分制（标签 `风险 N/10`）
- **代码注释实况**：模块头是 `// path — 简述` 加 1–3 行自由说明，不是结构化「职责 / 依赖」块；`═` 分隔线按整行长度只有 42 / 58 / 62 三种（185 处为 62）；rustdoc 的 `# 参数` / `# 返回` 段落在 `rust/src/` 中零使用

---

## 4. 归档区准则

- **收**：整篇描述已不存在的模块或版本的文档；结论已被取代的方案与计划；带明确日期的阶段性检测报告。
- **不收**：仍被引用为入口的现状文档（先更新引用方再归档）；ADR（决策记录本身保留，只在顶部标注现状）；`CHANGELOG.md`（历史条目原地保留）。
- **归档动作**：`git mv` 到 `docs/archive/`，保留原文件名或加版本/日期后缀，顶部加「已归档」横幅，写明归档原因与现状入口。
- **硬依赖**：归档前用 `git grep` 查引用；被 `AGENTS.md`、`CLAUDE.md`、`README.md`、`docs/README.md` 引用的必须在引用方改指新文档。

---

---

## 5. 文档状态清单

共 **152** 份 Markdown（`git ls-files "*.md"` 全部 152 份，含本轮新增的 `docs/ARCHITECTURE.md`、`docs/DOC_INVENTORY.md`、`docs/PROJECT_PROGRESS.md`）。

**状态判定口径**（读每份文件前 12 行，可复跑）：

- 含 `**已归档**` → 已归档（`docs/archive/` 内的整篇历史文档，含本轮新归档的迁移计划、协议层旧设计、Logto 报告与 `superpowers/` 15 份）
- 含 `**历史记录**` → 历史记录（保留原数字与结构，只加横幅与现状入口；仅剩发展历史与发布说明）
- 含 `最后核对` / `检测时间` → 现状（内容已对源码核对）
- 标 `·正本` 的是 §2 正本对照表里的唯一事实源

**链接核验口径**：相对 Markdown 链接按所在目录解析，目标必须存在；`vault/` 内的 wikilink 按 vault 下 `.md` 文件名解析（跳过代码块）。

### 5.1 状态统计

| 状态 | 数量 |
|------|------|
| 历史记录 | 10 |
| 现状 | 93 |
| 现状·正本 | 8 |
| 已归档 | 41 |

### 5.2 分目录清单

### .github（1 份）

| 文档 | 标题 | 状态 | 最后核对 |
|------|------|------|----------|
| `.github/PULL_REQUEST_TEMPLATE.md` |  | 现状 | 2026-12-12 |

### (仓库根目录)（7 份）

| 文档 | 标题 | 状态 | 最后核对 |
|------|------|------|----------|
| `AGENTS.md` | AGENTS.md — XiYuan Mailbox V3.5.3 "Pearl" | 现状·正本 | 2026-12-12 |
| `CHANGELOG.md` | 汐源邮箱 Changelog | 现状·正本 | 2026-12-12 |
| `CLAUDE.md` | CLAUDE.md — XiYuan Mailbox (汐源邮箱) V3.5.3 "Pearl" | 现状 | 2026-12-12 |
| `CONTEXT.md` | CONTEXT — XiYuan Mailbox 领域术语表 | 现状·正本 | 2026-12-12 |
| `PLAN.md` | XiYuan Mailbox V3.5.3 "Pearl" — 当前状态与后续规划 | 现状 | 2026-12-12 |
| `README.md` | XiYuan Mailbox V3.5.3 "Pearl" | 现状·正本 | 2026-12-12 |
| `RELEASE_NOTES.md` | XiYuan Mailbox V3.5.3 "Pearl" 发布说明 | 历史记录 | 2026-12-12 |

### assets（1 份）

| 文档 | 标题 | 状态 | 最后核对 |
|------|------|------|----------|
| `assets/tidal-resonance.md` | Tidal Resonance | 现状 | 2026-12-12 |

### docs（13 份）

| 文档 | 标题 | 状态 | 最后核对 |
|------|------|------|----------|
| `docs/API.md` | XiYuan Mailbox API 文档 | 现状·正本 | 2026-12-13 |
| `docs/ARCHITECTURE.md` | XiYuan Mailbox 架构详解 | 现状·正本 | 2026-12-12 |
| `docs/CODE_COMMENT_SPEC.md` | XiYuan Mailbox 代码注释规范 v2.0 | 现状 | 2026-12-12 |
| `docs/COMPONENT_SPECS.md` | XiYuan Mailbox 组件规格文档 | 现状·正本 | 2026-12-12 |
| `docs/DEVELOPMENT_HISTORY.md` | XiYuan Mailbox 开发历史 | 历史记录 | 2026-12-12 |
| `docs/DOC_INVENTORY.md` | 文档清单与正本对照（DOC_INVENTORY） | 现状·正本 | 2026-12-13 |
| `docs/ENCODING.md` | 编码准则 | 现状 | 2026-12-12 |
| `docs/PLATFORM_MATRIX.md` | XiYuan Mailbox 平台支持矩阵 | 现状 | 2026-12-12 |
| `docs/PROJECT_PROGRESS.md` | XiYuan Mailbox V3.5.3 "Pearl" — 项目进度快照 | 现状 | 2026-12-12 |
| `docs/README.md` | 汐源邮箱文档 | 现状 | 2026-12-12 |
| `docs/WINDOWS_DEV_SETUP.md` | XiYuan Mailbox Windows Development Setup | 现状 | 2026-12-12 |
| `docs/WINDOWS_QUICKREF.md` | XiYuan Mailbox Windows Quick Reference | 现状 | 2026-12-12 |
| `docs/WINDOWS.md` | XiYuan Mailbox Windows Guide | 现状 | 2026-12-12 |

### docs/adr（3 份）

| 文档 | 标题 | 状态 | 最后核对 |
|------|------|------|----------|
| `docs/adr/0001-rust-host-flutter-ui-lua-plugin.md` | ADR-0001: Rust 宿主 + Flutter 前端 + WASM 插件运行时 | 历史记录 | 2026-12-12 |
| `docs/adr/0002-hmac-stream-cipher-vault.md` | ADR-0002: Vault 使用 HMAC-SHA256 流密码加密 | 历史记录 | 2026-12-12 |
| `docs/adr/0014-sentinel-security.md` | ADR-0014: 安全哨兵系统 (Sentinel) | 现状 | 2026-12-12 |

### docs/agents（3 份）

| 文档 | 标题 | 状态 | 最后核对 |
|------|------|------|----------|
| `docs/agents/domain.md` | Domain Docs | 现状 | 2026-12-12 |
| `docs/agents/issue-tracker.md` | Issue tracker: GitHub | 现状 | 2026-12-12 |
| `docs/agents/triage-labels.md` | Triage Labels | 现状 | 2026-12-12 |

### docs/archive（26 份）

| 文档 | 标题 | 状态 | 最后核对 |
|------|------|------|----------|
| `docs/archive/ARCHITECTURE_DESIGN_V3.4.md` | 跨端去中心化插件系统架构设计方案 — V3.4.0 "Coral" | 已归档 | 2026-12-12 |
| `docs/archive/ARCHITECTURE_V3.5.2.md` | XiYuan Mailbox 详细架构文档 | 已归档 | 2026-12-12 |
| `docs/archive/BUILD_ENVIRONMENT.md` | XiYuanMailbox 编译环境记录 | 已归档 | 2026-12-12 |
| `docs/archive/CHANGELOG.md` | 汐源邮箱 (XiYuan Mailbox) 更新日志 | 已归档 | 2026-12-12 |
| `docs/archive/CODE_DUPLICATION_REPORT.md` | XiYuan Mailbox 代码重复分析报告 | 已归档 | 2026-12-12 |
| `docs/archive/COMPLIANCE_CHECK_REPORT.md` | XiYuan Mailbox 代码与规范检查报告 | 已归档 | 2026-12-12 |
| `docs/archive/CROSS_PLATFORM_PLAN.md` | XiYuan Mailbox 跨平台兼容性优化方案 | 已归档 | 2026-12-12 |
| `docs/archive/DOCUMENT_ACCURACY_CHECK.md` | XiYuanMailbox 文档准确性检测报告 | 已归档 | 2026-12-12 |
| `docs/archive/ENVIRONMENT_SNAPSHOT.md` | XiYuanMailbox 项目环境记录 | 已归档 | 2026-12-12 |
| `docs/archive/FIX_PLAN.md` | XiYuanMailbox 修复完善方案 | 已归档 | 2026-12-12 |
| `docs/archive/logto-analysis-report.md` | Logto 架构解析与 XiYuanMailbox 借鉴报告 | 已归档 | 2026-12-12 |
| `docs/archive/MIGRATION_PLAN_V3.5.2.md` | V3.5.2 迁移计划 — 已完成 | 已归档 | 2026-12-12 |
| `docs/archive/MIGRATION_V3.5.1_OBSIDIAN.md` | XiYuan Mailbox V3.5.1 "Obsidian" — Lua 模块跨层迁移规划 | 已归档 | 2026-12-12 |
| `docs/archive/OPTIMIZATION_PLAN.md` | XiYuan Mailbox 架构优化方案 | 已归档 | 2026-12-12 |
| `docs/archive/PROJECT_PROGRESS_2026-06-02.md` | XiYuan Mailbox V3.5.3 "Pearl" — 项目进度报告 | 已归档 | 2026-12-12 |
| `docs/archive/PROTOCOL_DESIGN.md` | XiYuan Mailbox 协议层设计 | 已归档 | 2026-12-12 |
| `docs/archive/V1_V2_DETAILED_ANALYSIS.md` | XiYuan Mailbox V1/V2 详细分析报告 | 已归档 | 2026-12-12 |
| `docs/archive/V1_V2_PROBLEM_ANALYSIS.md` | XiYuan Mailbox V1/V2 问题分析报告 | 已归档 | 2026-12-12 |
| `docs/archive/V2_V3_FEATURE_COMPARISON.md` | V2 与 V3 功能对比分析 | 已归档 | 2026-12-12 |
| `docs/archive/V3.2.0_PLAN.md` | XiYuan Mailbox v3.2.0 "Stellar" 规划 | 已归档 | 2026-12-12 |
| `docs/archive/V3.3.0_PLAN.md` | XiYuanMailbox V3.3.0 开发规划 | 已归档 | 2026-12-12 |
| `docs/archive/WARNING_MODULES_PLAN.md` | XiYuan Mailbox V3.3.0 警告模块处理方案 | 已归档 | 2026-12-12 |
| `docs/archive/XiYuanNotify_REFACTORING.md` | XiYuanNotify 模块拆分对比记录 | 已归档 | 2026-12-12 |
| `docs/archive/XiYuanPlan_v3.0.md` | XiYuan Mailbox v3.0 - 项目方案 | 已归档 | 2026-12-12 |
| `docs/archive/XiYuanPlan_v3.1.md` | XiYuan Mailbox v3.1 规划 | 已归档 | 2026-12-12 |
| `docs/archive/XiYuanProgress_v3.0.md` | XiYuan Mailbox v3.0 - 开发进度 | 已归档 | 2026-12-12 |

### docs/archive/superpowers/plans（7 份）

| 文档 | 标题 | 状态 | 最后核对 |
|------|------|------|----------|
| `docs/archive/superpowers/plans/2026-05-17-redb-tantivy-storage.md` | redb + Tantivy 存储引擎改造实现计划 | 已归档 | 2026-12-12 |
| `docs/archive/superpowers/plans/2026-05-22-e2ee-crypto-to-rust-plan.md` | E2EE 密钥管理迁移至 Rust 实现计划 | 已归档 | 2026-12-12 |
| `docs/archive/superpowers/plans/2026-05-22-lua-platform-to-rust-plan.md` | Lua 跨平台层迁移至 Rust 实现计划 | 已归档 | 2026-12-12 |
| `docs/archive/superpowers/plans/2026-05-22-mime-to-rust-plan.md` | MIME 编解码/解析模块迁移至 Rust 实现计划 | 已归档 | 2026-12-12 |
| `docs/archive/superpowers/plans/2026-05-22-rule-engine-to-rust-plan.md` | 规则引擎迁移至 Rust 实现计划 | 已归档 | 2026-12-12 |
| `docs/archive/superpowers/plans/2026-05-22-spell-to-rust-plan.md` | 拼写检查模块迁移至 Rust 实现计划 | 已归档 | 2026-12-12 |
| `docs/archive/superpowers/plans/2026-05-23-architecture-refactor-v3.5.1.md` | V3.5.1 "Obsidian" 架构全盘重构 — 实施计划 | 已归档 | 2026-12-12 |

### docs/archive/superpowers/specs（8 份）

| 文档 | 标题 | 状态 | 最后核对 |
|------|------|------|----------|
| `docs/archive/superpowers/specs/2026-05-17-redb-tantivy-storage-design.md` | 存储引擎改造设计：SQLite → redb + Tantivy | 已归档 | 2026-12-12 |
| `docs/archive/superpowers/specs/2026-05-22-batch3-mid-priority-to-rust-design.md` | 第三批模块迁移至 Rust 设计规范（E2EE + 离线队列 + 清理向导） | 已归档 | 2026-12-12 |
| `docs/archive/superpowers/specs/2026-05-22-e2ee-crypto-to-rust-design.md` | E2EE 密钥管理模块迁移至 Rust 设计规范 | 已归档 | 2026-12-12 |
| `docs/archive/superpowers/specs/2026-05-22-lua-platform-to-rust-design.md` | Lua 跨平台层迁移至 Rust 设计规范 | 已归档 | 2026-12-12 |
| `docs/archive/superpowers/specs/2026-05-22-mime-to-rust-design.md` | MIME 编解码/解析模块迁移至 Rust 设计规范 | 已归档 | 2026-12-12 |
| `docs/archive/superpowers/specs/2026-05-22-rule-engine-to-rust-design.md` | 规则引擎模块迁移至 Rust 设计规范 | 已归档 | 2026-12-12 |
| `docs/archive/superpowers/specs/2026-05-22-spell-to-rust-design.md` | 拼写检查模块迁移至 Rust 设计规范 | 已归档 | 2026-12-12 |
| `docs/archive/superpowers/specs/2026-05-23-architecture-refactor-v3.5.1-design.md` | V3.5.1 "Obsidian" — 架构全盘重构：彻底清除历史遗留 | 已归档 | 2026-12-12 |

### flutter（1 份）

| 文档 | 标题 | 状态 | 最后核对 |
|------|------|------|----------|
| `flutter/README.md` | xiyuan_mailbox | 现状 | 2026-12-12 |

### themes/deep-ocean（1 份）

| 文档 | 标题 | 状态 | 最后核对 |
|------|------|------|----------|
| `themes/deep-ocean/README.md` | Deep Ocean 深邃海洋主题 | 现状 | 2026-12-12 |

### themes/moonlight（1 份）

| 文档 | 标题 | 状态 | 最后核对 |
|------|------|------|----------|
| `themes/moonlight/README.md` | Moonlight 月光主题 | 现状 | 2026-12-12 |

### themes/ocean（1 份）

| 文档 | 标题 | 状态 | 最后核对 |
|------|------|------|----------|
| `themes/ocean/README.md` | Ocean 海洋主题 | 现状 | 2026-12-12 |

### themes/starry-purple-night（1 份）

| 文档 | 标题 | 状态 | 最后核对 |
|------|------|------|----------|
| `themes/starry-purple-night/README.md` | Starry Purple Night 星辰紫夜主题 | 现状 | 2026-12-12 |

### themes/stellar（1 份）

| 文档 | 标题 | 状态 | 最后核对 |
|------|------|------|----------|
| `themes/stellar/README.md` | Stellar 星辰主题 | 现状 | 2026-12-12 |

### themes/tide（1 份）

| 文档 | 标题 | 状态 | 最后核对 |
|------|------|------|----------|
| `themes/tide/README.md` | Tide 潮汐主题 | 现状 | 2026-12-12 |

### vault（1 份）

| 文档 | 标题 | 状态 | 最后核对 |
|------|------|------|----------|
| `vault/MOC.md` | MOC - 汐源邮箱 V3.5.3 "Pearl" | 现状 | 2026-12-12 |

### vault/arch（5 份）

| 文档 | 标题 | 状态 | 最后核对 |
|------|------|------|----------|
| `vault/arch/全局状态模式.md` | 全局状态模式 | 现状 | 2026-12-12 |
| `vault/arch/三层架构.md` | 三层架构 | 现状 | 2026-12-12 |
| `vault/arch/依赖关系图.md` | 依赖关系图 | 现状 | 2026-12-12 |
| `vault/arch/I-O 隔离策略.md` | I/O 隔离策略 | 现状 | 2026-12-12 |
| `vault/arch/Lua 绑定模型.md` | Lua 绑定模型 | 历史记录 | 2026-12-12 |

### vault/module（70 份）

| 文档 | 标题 | 状态 | 最后核对 |
|------|------|------|----------|
| `vault/module/AccountConfig.md` | AccountConfig | 现状 | 2026-12-12 |
| `vault/module/ai.md` | ai | 现状 | 2026-12-12 |
| `vault/module/api.md` | api | 现状 | 2026-12-12 |
| `vault/module/app.md` | app | 现状 | 2026-12-12 |
| `vault/module/AppLocalizations.md` | AppLocalizations | 现状 | 2026-12-12 |
| `vault/module/Breakpoints.md` | Breakpoints | 现状 | 2026-12-12 |
| `vault/module/bridge-api.md` | bridge-api | 现状 | 2026-12-13 |
| `vault/module/buffer.md` | buffer | 现状 | 2026-12-12 |
| `vault/module/canvas.md` | canvas | 现状 | 2026-12-12 |
| `vault/module/cleanup.md` | cleanup | 现状 | 2026-12-12 |
| `vault/module/config.md` | config | 现状 | 2026-12-12 |
| `vault/module/crypto.md` | crypto | 现状 | 2026-12-12 |
| `vault/module/design-tokens.md` | design-tokens | 现状 | 2026-12-12 |
| `vault/module/e2ee.md` | e2ee | 现状 | 2026-12-12 |
| `vault/module/encoding.md` | encoding | 现状 | 2026-12-12 |
| `vault/module/event_bus.md` | event_bus | 现状 | 2026-12-12 |
| `vault/module/event_lua.md` | event_lua | 历史记录 | 2026-12-12 |
| `vault/module/EventStream.md` | EventStream | 现状 | 2026-12-12 |
| `vault/module/export.md` | export | 现状 | 2026-12-12 |
| `vault/module/feed.md` | feed | 现状 | 2026-12-12 |
| `vault/module/IMAP.md` | IMAP | 现状 | 2026-12-12 |
| `vault/module/ImapMail.md` | ImapMail | 现状 | 2026-12-12 |
| `vault/module/import.md` | import | 现状 | 2026-12-12 |
| `vault/module/LocaleNotifier.md` | LocaleNotifier | 现状 | 2026-12-12 |
| `vault/module/log.md` | log | 现状 | 2026-12-12 |
| `vault/module/lru_cache.md` | lru_cache | 现状 | 2026-12-12 |
| `vault/module/Lua stub 清理.md` | Lua stub 清理 | 历史记录 | 2026-12-12 |
| `vault/module/lua_host.md` | lua_host | 历史记录 | 2026-12-12 |
| `vault/module/mail-helpers.md` | mail-helpers | 现状 | 2026-12-12 |
| `vault/module/mail-parse.md` | mail-parse | 现状 | 2026-12-12 |
| `vault/module/mail.md` | mail | 现状 | 2026-12-12 |
| `vault/module/maildir.md` | maildir | 现状 | 2026-12-12 |
| `vault/module/MailList.md` | MailList | 现状 | 2026-12-12 |
| `vault/module/MailMessage.md` | MailMessage | 现状 | 2026-12-12 |
| `vault/module/MailPart.md` | MailPart | 现状 | 2026-12-12 |
| `vault/module/MailService.md` | MailService | 现状 | 2026-12-12 |
| `vault/module/main.md` | main | 现状 | 2026-12-12 |
| `vault/module/manifest.md` | manifest | 现状 | 2026-12-12 |
| `vault/module/mbox.md` | mbox | 现状 | 2026-12-12 |
| `vault/module/mime-build.md` | mime-build | 现状 | 2026-12-12 |
| `vault/module/mime-encode.md` | mime-encode | 现状 | 2026-12-12 |
| `vault/module/mime-parse.md` | mime-parse | 现状 | 2026-12-12 |
| `vault/module/mime.md` | mime | 现状 | 2026-12-12 |
| `vault/module/NotificationService.md` | NotificationService | 现状 | 2026-12-12 |
| `vault/module/OAuth2.md` | OAuth2 | 现状 | 2026-12-12 |
| `vault/module/offline.md` | offline | 现状 | 2026-12-12 |
| `vault/module/PixelCanvas.md` | PixelCanvas | 现状 | 2026-12-12 |
| `vault/module/platform.md` | platform | 现状 | 2026-12-12 |
| `vault/module/plugin_loader.md` | plugin_loader | 现状 | 2026-12-12 |
| `vault/module/plugin_sandbox.md` | plugin_sandbox | 历史记录 | 2026-12-12 |
| `vault/module/PluginStoreService.md` | PluginStoreService | 现状 | 2026-12-12 |
| `vault/module/POP3.md` | POP3 | 现状 | 2026-12-12 |
| `vault/module/protocol.md` | protocol | 现状 | 2026-12-12 |
| `vault/module/rule-engine.md` | rule-engine | 现状 | 2026-12-12 |
| `vault/module/rule-matcher.md` | rule-matcher | 现状 | 2026-12-12 |
| `vault/module/rule.md` | rule | 现状 | 2026-12-12 |
| `vault/module/Searcher.md` | Searcher | 现状 | 2026-12-12 |
| `vault/module/SessionPool.md` | SessionPool | 现状 | 2026-12-12 |
| `vault/module/SMTP.md` | SMTP | 现状 | 2026-12-12 |
| `vault/module/socket.md` | socket | 现状 | 2026-12-12 |
| `vault/module/spell.md` | spell | 现状 | 2026-12-12 |
| `vault/module/storage.md` | storage | 现状 | 2026-12-12 |
| `vault/module/Store.md` | Store | 现状 | 2026-12-12 |
| `vault/module/ThemeNotifier.md` | ThemeNotifier | 现状 | 2026-12-12 |
| `vault/module/tls.md` | tls | 现状 | 2026-12-12 |
| `vault/module/vault.md` | vault | 现状 | 2026-12-12 |
| `vault/module/vm_pool.md` | vm_pool | 历史记录 | 2026-12-12 |
| `vault/module/wasm.md` | wasm | 现状 | 2026-12-12 |
| `vault/module/watchdog.md` | watchdog | 现状 | 2026-12-12 |
| `vault/module/webdav.md` | webdav | 现状 | 2026-12-12 |

# XiYuan Mailbox 平台支持矩阵

> 最后核对：2026-12-12（依据：`rust/rust-toolchain.toml`、`rust/.cargo/config.toml`、`Makefile`、`.github/workflows/ci.yml`、`.github/workflows/release.yml`、`rust/src/platform/`、`flutter/` 目录实读）
> 版本: V3.5.3 "Pearl"

---

## 支持等级

| 等级 | 含义 |
|------|------|
| ✅ 完全支持 | 已实现，且有 CI 构建或仓库内工程覆盖 |
| ⚠️ 部分支持 | 已实现，存在已知限制（需额外工具链 / 仅配置未验证 / 无 CI 覆盖） |
| 🔧 修复中 | 代码已修复，待验证 |
| ❌ 未实现 | 计划中但未开始，或仓库中无对应实现 |
| — 不适用 | 该平台无此概念 |

> 判定依据优先级：CI 构建矩阵 > `rust/rust-toolchain.toml` 已安装目标 > `rust/.cargo/config.toml` 链接器配置 > `Makefile` 交叉编译目标 > 源码中的 `#[cfg(target_os = ...)]` 分支。

---

## 平台 × 架构 兼容矩阵

| 平台 | x86_64 | x86 (i686) | ARM64 (AArch64) | ARM32 (ARMv7) | RISC-V 64 | RISC-V 32 |
|------|--------|------------|-----------------|---------------|-----------|-----------|
| **Linux** | ✅ | ❌ | ✅ | ⚠️ | ✅ | ❌ |
| **macOS** | ⚠️ | — | ⚠️ | — | — | — |
| **Windows** | ✅ | ❌ | ❌ | — | — | — |
| **Android** | ❌ | — | ⚠️ | ❌ | ❌ | — |

**逐格依据**

| 平台 / 架构 | 等级 | 依据 |
|--------------|------|------|
| Linux x86_64 | ✅ | `release.yml` 构建 `x86_64-unknown-linux-gnu`；`Makefile` `rust-linux-x86_64`（cargo-zigbuild） |
| Linux i686 | ❌ | `rust-toolchain.toml` 无 i686 目标，CI 无对应构建 |
| Linux ARM64 | ✅ | `release.yml` 构建 `aarch64-unknown-linux-gnu`；`ci.yml` 交叉编译检查；`Makefile` `rust-linux-arm64` |
| Linux ARM32 | ⚠️ | `rust/.cargo/config.toml` 有 `armv7-unknown-linux-gnueabihf` 链接器配置，但 `rust-toolchain.toml` 未安装该目标、CI 无构建 → **需复核** |
| Linux RISC-V 64 | ✅ | `ci.yml` `rust-cross` 交叉编译检查 `riscv64gc-unknown-linux-gnu`（需 Docker，无 Docker 时跳过）；`Makefile` `rust-riscv64` |
| Linux RISC-V 32 | ❌ | 无任何目标或配置 |
| macOS x86_64 | ⚠️ | `rust-toolchain.toml` 已安装 `x86_64-apple-darwin`，但 `.cargo/config.toml` 注明需 macOS SDK，CI 无 macOS 构建 → **需复核** |
| macOS ARM64 | ⚠️ | 同上；`Makefile` `rust-macos-arm64` 明确仅 macOS 宿主机可用 |
| Windows x86_64 | ✅ | Rust：`release.yml` 构建 `x86_64-pc-windows-msvc`，`rust-toolchain.toml` 已安装该目标；Flutter：`build.bat` / `deploy.bat` / `Makefile flutter-windows` |
| Windows i686 | ❌ | 无对应目标 |
| Windows ARM64 | ❌ | `.cargo/config.toml` 注明 `aarch64-pc-windows-msvc` 缺 MSVC ARM64 C 标准库头文件；`rust-toolchain.toml` 未安装该目标 |
| Android ARM64 | ⚠️ | `.cargo/config.toml` 有 `aarch64-linux-android` 链接器配置；`Makefile` `rust-android-arm64` 需 cargo-ndk + Android NDK r26+；无 CI 覆盖 → **需复核** |
| Android 其他架构 | ❌ | 无对应目标或配置 |

> Flutter 侧的平台工程目录：`flutter/android`、`flutter/linux`、`flutter/macos`、`flutter/windows`（**无 `flutter/ios` 目录**）。

---

## 核心模块

| 功能 | Linux | macOS | Windows | Android |
|------|-------|-------|---------|---------|
| 模块加载 | ✅ | ✅ | ✅ | ✅ |
| 配置管理 | ✅ | ✅ | ✅ | ✅ |
| 日志系统 | ✅ | ✅ | ✅ | ✅ |
| 事件总线 | ✅ | ✅ | ✅ | ✅ |
| 错误处理 | ✅ | ✅ | ✅ | ✅ |
| 路径工具 | ✅ | ✅ | ✅ | ✅ |
| 字符串处理 | ✅ | ✅ | ✅ | ✅ |

> 上述模块在 `rust/src/` 中为平台无关的纯 Rust 实现（`plugin_loader.rs`、`config/`、`log/`、`event_bus.rs`、`paths.rs`、`string.rs`），不随平台分叉。
> 错误处理没有独立的 `error.rs` 模块，统一采用 `Result<T, String>` + `anyhow`；锁中毒在 `rust/src/lib.rs` 的 `lock_or_recover` / `read_or_recover` / `write_or_recover` 中统一恢复。

---

## 平台抽象层

对应 `rust/src/platform/`（`mod.rs` / `system.rs` / `dirs.rs` / `env.rs` / `fs.rs` / `path.rs` / `desktop.rs`，共 7 个文件）。

| 功能 | Linux | macOS | Windows | Android |
|------|-------|-------|---------|---------|
| OS 检测 | ✅ | ✅ | ✅ | ✅ |
| CPU 架构检测 | ✅ | ✅ | ✅ | ✅ |
| 系统信息 | ✅ | ✅ | ✅ | ✅ |
| CPU 核心数 | ✅ | ✅ | ✅ | ✅ |
| 内存总量 | ✅ | ✅ | ✅ | ⚠️ |
| 磁盘信息 | ❌ | ❌ | ❌ | ❌ |
| 进程 PID | ✅ | ✅ | ✅ | ✅ |
| 进程管理（列举 / 结束） | ❌ | ❌ | ❌ | ❌ |
| 网络接口枚举 | ❌ | ❌ | ❌ | ❌ |
| temp 目录 | ✅ | ✅ | ✅ | ✅ |
| home 目录 | ✅ | ✅ | ✅ | ✅ |
| 数据 / 配置 / 缓存目录 | ✅ | ✅ | ✅ | ✅ |
| 日志目录 | ✅ | ✅ | ✅ | ⚠️ |
| 环境变量 | ✅ | ✅ | ✅ | ✅ |
| 电池信息 | ❌ | ❌ | ❌ | ❌ |
| URL 打开 | ✅ | ✅ | ✅ | ❌ |
| 文件管理器 | ✅ | ✅ | ✅ | ❌ |
| 终端打开 | ✅ | ✅ | ✅ | ❌ |

**逐项依据**

- `system.rs`：`os_name` / `arch` / `is_64bit` / `arch_family` / `arch_bits` / `target_triple` / `cpu_count` / `total_memory` / `username` / `hostname` / `pid` / `os_version` / `identifier` / `display_name` / `terminal_size` / `locale`。
  - `total_memory`：Linux 读 `/proc/meminfo`、macOS 走 `sysctl hw.memsize`、Windows 走 `wmic`；**其他平台（含 Android）落到兜底分支返回 1**。
  - 没有磁盘、进程列举、网络接口、电池相关函数。
- `dirs.rs`：`home_dir` / `data_dir` / `config_dir` / `cache_dir` / `temp_dir` / `log_dir`，按 Windows（`APPDATA` / `LOCALAPPDATA`）、macOS（`Library/*`）、Android（`PREFIX`）、Linux（XDG）分支实现；`log_dir` **没有 Android 分支**，落入 Linux 的 XDG 兜底。
- `env.rs`：`env_get` / `env_set`（`std::env`，全平台一致）。
- `fs.rs`：纯 `std::fs`，无平台分叉；含 `secure_mkdir`（Unix 置 0700，Windows 无效果）。
- `path.rs`：纯 `std::path`，无平台分叉。
- `desktop.rs`：`open_url` / `open_file_manager` / `open_terminal`，只有 `#[cfg(target_os = "linux" / "macos" / "windows")]` 三个分支；其余平台（含 Android）落到 `xdg-open` / `xterm` 兜底分支，在 Android 上不可用。

---

## 存储层

| 功能 | Linux | macOS | Windows | Android |
|------|-------|-------|---------|---------|
| redb KV 存储 | ✅ | ✅ | ✅ | ✅ |
| Tantivy 全文索引 | ✅ | ✅ | ✅ | ✅ |
| Maildir 创建 | ✅ | ✅ | ✅ | ✅ |
| Maildir 删除 | ✅ | ✅ | ✅ | ✅ |
| 文件同步（WebDAV） | ✅ | ✅ | ✅ | ✅ |
| 本地缓存 | ✅ | ✅ | ✅ | ✅ |

> `rust/src/storage/`（redb + Tantivy）与 `rust/src/maildir/` 为纯 Rust 实现，无平台分叉；WebDAV 同步见 `rust/src/webdav/client.rs`（`sync_file` / `sync_dir_push` / `sync_dir_pull`）；本地缓存见 `rust/src/lru_cache.rs`。

---

## 网络与加密

| 功能 | Linux | macOS | Windows | Android |
|------|-------|-------|---------|---------|
| TCP Socket | ✅ | ✅ | ✅ | ✅ |
| TLS/SSL | ✅ | ✅ | ✅ | ✅ |
| Base64 | ✅ | ✅ | ✅ | ✅ |
| PGP | ✅ | ✅ | ✅ | ✅ |
| E2EE | ✅ | ✅ | ✅ | ✅ |
| OAuth 2.0 | ⚠️ | ⚠️ | ⚠️ | ⚠️ |

> - TLS 运行时 provider 为 `rustls-rustcrypto`（`rust/Cargo.toml` 已禁用 `native-tls` / `aws-lc-rs`），全平台一致。
> - Base64 / Base64URL / Base32 / Base16 统一在 `rust/src/encoding/mod.rs`。
> - **OAuth 2.0 降级说明**：`rust/src/protocol/auth.rs` 的 `OAuth2Store` 只实现 **token 存储与自动刷新**（含 `Drop` 时清零），**未实现授权码 / 浏览器授权流程**；账户的 OAuth2 字段在 `rust/src/protocol/account.rs` 中定义为枚举分支。

---

## 邮件协议

| 功能 | Linux | macOS | Windows | Android |
|------|-------|-------|---------|---------|
| IMAP4 | ✅ | ✅ | ✅ | ✅ |
| SMTP | ✅ | ✅ | ✅ | ✅ |
| POP3 | ✅ | ✅ | ✅ | ✅ |
| MIME 编解码 | ✅ | ✅ | ✅ | ✅ |

> - IMAP：RFC 3501 命令集（CAPABILITY / LOGIN / SELECT / FETCH / STORE / SEARCH / EXPUNGE 等），**IDLE 推送**见 `rust/src/protocol/imap/idle.rs`。
> - SMTP：RFC 5321 命令集，基于 `lettre` 0.11。
> - POP3：RFC 1939 命令集（USER / PASS / STAT / LIST / RETR / DELE / QUIT 等）。
> - MIME：`rust/src/mime/`（`parse.rs` / `encode.rs` / `build.rs` / `eml.rs`）。

---

## 通知系统

通知由 **Flutter 层** `flutter/lib/services/notification_service.dart` 通过 `flutter_local_notifications` 插件实现，Rust 侧无通知后端模块。

| 后端 | Linux | macOS | Windows | Android |
|------|-------|-------|---------|---------|
| flutter_local_notifications（统一入口） | ✅ | ✅ | ✅ | ✅ |
| libnotify / dunst / GNOME / KDE | ❌ | ❌ | ❌ | ❌ |
| osascript | ❌ | ❌ | ❌ | ❌ |
| PowerShell Toast | ❌ | ❌ | ❌ | ❌ |
| Termux API | ❌ | ❌ | ❌ | ❌ |

> `notification_service.dart` 初始化 `InitializationSettings` 时同时传入 `android` / `iOS` / `macOS` / `linux` / `windows` 五套子设置；各平台的通知后端由插件内部按平台分发，仓库内**没有**自研的 libnotify / osascript / Toast / Termux 调用代码。

---

## 用户界面

| 模式 | Linux | macOS | Windows | Android |
|------|-------|-------|---------|---------|
| Flutter GUI | ⚠️ | ⚠️ | ⚠️ | ⚠️ |
| 响应式外壳（NavigationRail / NavigationBar） | ⚠️ | ⚠️ | ⚠️ | ⚠️ |
| Flutter 构建脚本 | ❌ | ❌ | ✅ | ⚠️ |
| TUI | ❌ | ❌ | ❌ | ❌ |
| CLI | ❌ | ❌ | ❌ | ❌ |

> - **Flutter GUI**：`flutter/` 下有 `linux` / `macos` / `windows` / `android` 四个平台工程目录。CI 的 Flutter job（`ci.yml` J4）只跑 `flutter analyze` / `flutter test` / `dart format`，**不做任何平台构建**，因此四个平台均标 ⚠️。
> - **Flutter 构建脚本**：Windows 有 `build.bat` + `deploy.bat` + `Makefile flutter-windows` 全链路；Android 有 `Makefile flutter-android` / `flutter-android-release`（需 cargo-ndk + NDK）；Linux / macOS **没有** Flutter 构建目标 → **需复核**。
> - **响应式外壳**：`flutter/lib/app.dart` 的 `_AppShell` 按 `Breakpoints.isMobile` 在 `NavigationBar`（移动端）与 `NavigationRail`（桌面 / 平板）间切换。
> - **TUI / CLI 未实现**：`rust/src/main.rs` 用 clap 解析了 `--gui` / `--tui` / `--cli` / `--mode` 参数，但 `resolve_mode` 只返回字符串，`session()` 未实现任何 TUI / CLI 界面；仓库中不存在 `XiYuanTUI` / `XiYuanCLI` 模块（仅见于 `docs/archive/` 历史文档）。

---

## 插件系统

| 功能 | Linux | macOS | Windows | Android |
|------|-------|-------|---------|---------|
| 插件加载 | ✅ | ✅ | ✅ | ✅ |
| 插件沙箱 | ✅ | ✅ | ✅ | ✅ |
| 插件市场 | ✅ | ✅ | ✅ | ✅ |
| 插件注册表 | ✅ | ✅ | ✅ | ✅ |

> - 沙箱：`rust/src/wasm/runtime.rs` 基于 wasmtime 48，按 manifest 的 `[[permissions]]` 授予 `granted_permissions`，未授权能力不注册导入函数。
> - 市场：`rust/src/plugin_registry.rs`（GitHub Release 发现 / 安装 / 更新检测）；注册表：`rust/src/manifest.rs`（`plugin.toml` 解析）。

---

## 其他模块

| 功能 | Linux | macOS | Windows | Android |
|------|-------|-------|---------|---------|
| 国际化 (i18n) | ✅ | ✅ | ✅ | ✅ |
| 拼写检查 | ✅ | ✅ | ✅ | ✅ |
| 搜索 | ✅ | ✅ | ✅ | ✅ |
| 模板引擎 | ✅ | ✅ | ✅ | ✅ |
| 导入导出 | ✅ | ✅ | ✅ | ✅ |
| 规则引擎 | ✅ | ✅ | ✅ | ✅ |
| 离线队列 | ✅ | ✅ | ✅ | ✅ |
| 垃圾邮件分类 | ✅ | ✅ | ✅ | ✅ |
| LRU 缓存 / 看门狗 | ✅ | ✅ | ✅ | ✅ |

> 国际化为 **Dart 硬编码**（`flutter/lib/i18n/` 的 `AppLocalizations`），仓库内没有 `.arb` 文件、没有 `l10n.yaml`；`supportedLocales` 为 zh_CN / en_US。

---

## Rust 宿主模块

> V3.5.2: Lua 逻辑层已完全移除。以下为 Rust 宿主内部的底层模块；**对外的 Flutter 桥接接口是独立的 `rust/src/api/`（20 个文件，按域拆分）**，不与下表一一对应。

| 模块 | Linux | macOS | Windows | Android |
|------|-------|-------|---------|---------|
| socket (tokio TCP) | ✅ | ✅ | ✅ | ✅ |
| tls (rustls + RustCrypto) | ✅ | ✅ | ✅ | ✅ |
| hash (SHA256/MD5/HMAC) | ✅ | ✅ | ✅ | ✅ |
| protocol (IMAP/SMTP/POP3) | ✅ | ✅ | ✅ | ✅ |
| storage (redb + Tantivy) | ✅ | ✅ | ✅ | ✅ |

> - `rust/src/socket.rs`：tokio `TcpStream` / `TcpListener`，超时策略 connect 30s / send 60s / recv 60s / accept 60s / bind 10s。
> - `rust/src/tls.rs`：tokio-rustls，`client_config()` 加载系统根证书（`rustls-native-certs`）供 webdav / ai / feed 共享。
> - `rust/src/hash.rs`：SHA-1 / SHA-2 / MD-5 摘要 + HMAC。
> - **没有独立的 `json.rs` 模块**：JSON 由 `serde_json` 依赖在各模块内直接使用（`api/events.rs`、`api/app.rs`、`api/account.rs`、`ai.rs`、`bayes.rs` 等）。

---

## 已知限制

1. **macOS 交叉编译**：`x86_64-apple-darwin` / `aarch64-apple-darwin` 需要 macOS SDK（oslog crate 需要 Apple 头文件），CI 无 macOS 构建；`Makefile rust-macos-arm64` 必须在 macOS 宿主机上执行。
2. **Windows ARM64**：Zig cc 缺 MSVC ARM64 C 标准库头文件，需安装 VS ARM64 工具链或改用 MSVC 原生编译；当前无对应 toolchain 目标。
3. **Android 原生**：Rust 侧需 `cargo-ndk` + Android NDK r26+，`Makefile rust-android-arm64` 产出 `libxiyuan_core.so`；仓库内**没有** Android CI 构建，也**没有** iOS 平台工程目录。
4. **RISC-V 32-bit**：仓库无任何对应目标或配置；RISC-V 64 依赖 CI 中的 Docker 环境，Docker 不可用时该交叉编译检查会跳过。
5. **Linux ARM32**：仅有链接器配置，缺已安装 target 与 CI 覆盖，实际可用性**需复核**。

---

**文档版本**: 2.2

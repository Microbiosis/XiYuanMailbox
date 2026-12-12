# XiYuan Mailbox 架构详解

> 最后核对：2026-12-12（依据：仓库源码 `rust/src/`、`flutter/lib/`、`rust/Cargo.toml`、`flutter/pubspec.yaml`、CI 配置与 1.100.1 实跑结果）
> 本文件是架构、模块清单与目录结构的唯一正本；规模数字以 [README.md](../README.md) 为准，文档状态见 [DOC_INVENTORY.md](./DOC_INVENTORY.md)。
> 旧版（V3.5.2 描述，含已不存在的 `database.rs`、`bridge.rs`、`json.rs`、`error.rs`）已归档到 [archive/ARCHITECTURE_V3.5.2.md](./archive/ARCHITECTURE_V3.5.2.md)。

---

## 1. 概览

| 项 | 值 |
|----|-----|
| 版本 | V3.5.3 "Pearl" |
| 架构 | Rust 宿主 → Flutter UI（双层，单向依赖） |
| Rust 宿主 | `rust/src/` 107 个 `.rs`、23 个子模块目录、22 个顶层 `.rs` 文件 |
| 桥接 API | `rust/src/api/` 20 个文件 |
| Flutter UI | `flutter/lib/` 76 个 `.dart`、`flutter/test/` 8 个测试文件 |
| 工具链 | Rust 1.100.1（`rust/rust-toolchain.toml`，6 个编译目标） |
| 测试 | Rust 243（235 单元 + 8 集成） |

### 1.1 硬约束

1. **Flutter 永远不直连外部** — 一切经 Rust 与 flutter_rust_bridge。
2. **入口是 Rust `main.rs`** — 二进制名 `xiyuan`，库名 `xiyuan_core`（`cdylib` + `lib`）。
3. **工具链锁定** — `rust/rust-toolchain.toml` + CI `RUST_VERSION`。
4. **禁止硬编码平台路径** — 系统路径一律经 `rust/src/platform/` 与 `rust/src/paths.rs`。
5. **模块名唯一** — Rust 模块名不重复。
6. **纯 Rust TLS** — rustls + RustCrypto，禁止 native-tls。

---

## 2. 双层架构与数据流

```
Flutter UI (Dart)  ──flutter_rust_bridge 2.12──►  Rust 宿主 (xiyuan_core)
     │                                                  │
     │ 直通轨：api/* → storage / protocol / wasm        │
     │                                                  │
     ◄────────── 事件流：EventBus → api/events → Dart Stream
```

- **直通轨**：Flutter 调用 `rust/src/api/` 暴露的函数，Rust 直接读写 redb / tantivy / 协议层。
- **事件流**：`rust/src/event_bus.rs`（tokio broadcast）→ `rust/src/api/events.rs` → Dart `Stream`，零轮询推送；旧的 `api_event_poll` 已删除。
- **双入口**：二进制模式由 `main.rs` 启动；Flutter 模式由 `api_init_with_root` 初始化存储、哨兵与事件总线。

---

## 3. 目录结构

```
XiYuanMailbox/
├── rust/                     # Rust 宿主
│   ├── Cargo.toml            # xiyuan-core 3.5.3
│   ├── rust-toolchain.toml   # 工具链锁定 1.100.1
│   └── src/
│       ├── main.rs           # 二进制入口
│       ├── lib.rs            # 库入口 + 模块注册（42 个 pub mod）
│       ├── api/              # Flutter 桥接 API（20 文件）
│       ├── protocol/         # IMAP / SMTP / POP3 / auth / account / pool
│       ├── storage/          # redb + tantivy（Write Actor）
│       ├── mime/ mail/       # MIME 编解码、邮件模型与解析
│       ├── crypto/ e2ee/ vault.rs pgp.rs   # 密钥、E2EE、保险库、OpenPGP
│       ├── wasm/ plugin_loader.rs plugin_registry.rs manifest.rs   # 插件运行时与仓库
│       ├── sentinel.rs       # 安全哨兵
│       ├── net/              # 统一 HTTP 封装
│       ├── rule/ spell/ offline/ cleanup/ webdav/ import/ export/ mbox/ maildir/
│       ├── platform/ paths.rs config/ log/   # 平台、路径、配置、日志
│       ├── event_bus.rs ai.rs bayes.rs canvas.rs watchdog.rs ...
│       └── frb_generated.rs  # FRB 生成代码
├── flutter/                  # Flutter UI（Dart）
│   ├── lib/bridge/           # api.dart + api/（19）+ frb_generated*.dart + lib.dart
│   ├── lib/pages/            # 7 个顶层页面 + mail_detail/ plugins/ settings/
│   ├── lib/services/         # 9 个状态管理服务
│   ├── lib/widgets/ lib/utils/ lib/i18n/ lib/tokens/ lib/template/
│   └── test/                 # 8 个测试文件
├── themes/                   # 主题 6 套
├── config/                   # 运行时配置（config/themes 另有 9 套）
├── docs/                     # 文档（archive/ 为归档区）
├── build.bat / deploy.bat    # Windows 发布构建与部署
└── Makefile                  # 构建、门禁与交叉编译目标
```

---

## 4. Rust 模块清单

| 分组 | 模块 | 路径 | 说明 |
|------|------|------|------|
| 桥接 | 桥接 API | `api/` | 按域拆分：app、events、idle、models、template、plugin_*、storage、contact、account、ai、canvas、cleanup、e2ee、export、offline、rule |
| 协议 | 邮件协议 | `protocol/` | `imap/`（含 IDLE）、`smtp/`、`pop3/`、`auth.rs`、`account.rs`、`pool.rs` |
| 存储 | 存储与检索 | `storage/` | `store.rs`（Write Actor）、`search.rs`（tantivy）、`schema.rs`、`types.rs` |
| 邮件 | MIME / 邮件 | `mime/`、`mail/` | 解析、编码、组装；地址解析、回复转发 |
| 安全 | 哨兵 / 保险库 / 密钥 | `sentinel.rs`、`vault.rs`、`crypto/` | 失败锁定与限流、BYOK 保险库、密钥存储 |
| 安全 | E2EE / OpenPGP | `e2ee/`、`pgp.rs` | 端到端加密会话、PGP 密钥与加解密 |
| 插件 | WASM 运行时 | `wasm/` | wasmtime 48 引擎池、燃料计量、epoch 中断、内存限制、权限校验 |
| 插件 | 加载与仓库 | `plugin_loader.rs`、`plugin_registry.rs`、`manifest.rs` | 安装管线、GitHub Release 发现/更新、清单与风险评估 |
| 网络 | HTTP / 套接字 / TLS | `net/`、`socket.rs`、`tls.rs` | reqwest blocking 封装（60s 超时）、TCP、rustls + RustCrypto |
| 功能 | 规则 / 拼写 / 离线 / 清理 | `rule/`、`spell/`、`offline/`、`cleanup/` | 匹配与执行、词典建议、离线队列、存储清理 |
| 功能 | 同步 / 导入导出 / 本地格式 | `webdav/`、`import/`、`export/`、`mbox/`、`maildir/` | 多端同步、CSV/VCF/ICS/EML/MBOX |
| 基础 | 事件 / AI / 贝叶斯 / 画布 / 看门狗 | `event_bus.rs`、`ai.rs`、`bayes.rs`、`canvas.rs`、`watchdog.rs` | 事件广播、Ollama/OpenAI、垃圾过滤、像素画布、心跳监控 |
| 基础 | 平台 / 路径 / 配置 / 日志 | `platform/`、`paths.rs`、`config/`、`log/` | 系统调用抽象、数据根路径、TOML 配置、tracing 轮转 |
| 基础 | 工具 | `buffer.rs`、`encoding/`、`hash.rs`、`lru_cache.rs`、`string.rs` | 缓冲区、编码、哈希、LRU 缓存、字符串工具 |

---

## 5. 存储与检索

- **双核写引擎（Write Actor）**：`storage/store.rs` — 红写（redb）同步落盘、立即 commit；蓝写（tantivy）异步微批，由 Indexer 守护按 500ms / 1000 条触发提交。
- **读路径**：通过 `Arc<Database>` 的 MVCC 读事务，不阻塞写。
- **背压**：写通道满时退化为阻塞发送；在 Tokio 上下文中返回 `BlockingInAsyncContext` 错误而非 panic。
- **redb 表**（`storage/schema.rs`，共 9 张）：`mails`、`accounts`、`contacts`、`offline_ops`、`rules`、`settings`、`_meta`、`sentinel_activities`、`sentinel_policies`（注意常量名 `TABLE_OFFLINE` / `TABLE_META` 对应的实际表名是 `offline_ops` / `_meta`）。
- **检索**：`storage/search.rs` 提供全文检索与高级查询语法（`from:`、`subject:`、`has_attachment:`、`before:` 等），返回真实命中总数。

---

## 6. 事件总线

`event_bus.rs` 定义 17 种事件：

`MailReceived`、`MailDeleted`、`MailUpdated`、`MailSent`、`FolderSyncStarted`、`FolderSyncComplete`、`AccountStateChanged`、`FullResync`、`SystemShutdown`、`HealthPing`、`KeyGenerated`、`KeyImported`、`MailEncrypted`、`MailDecrypted`、`OfflineOpReplayed`、`SentinelBlocked`、`SentinelActivityReported`。

- 未初始化时 `subscribe()` 自动初始化；`publish()` 在锁毒化时恢复而非丢事件。
- 订阅者滞后导致丢事件时发 `FullResync`，要求客户端全量刷新。

---

## 7. 插件系统

- **运行时**：`wasm/runtime.rs` 全局复用 wasmtime 引擎，开启燃料计量（防 CPU DoS）与 epoch 中断（超时终止），并用 `ResourceLimiter` 限制单插件内存。
- **权限**：宿主函数运行时校验 `mail.read`、`notification` 等权限；内部键（`__*__`）禁止插件读写。
- **功能键**：清单 `[[actions]]` 声明插件在邮件详情页/撰写页/工具栏注册的按钮。
- **仓库**：`plugin_registry.rs` 通过 GitHub Releases API 发现插件、按 tag 比对更新。
- **安装**：单一核心管线 `install_from_prepared_dir`，入口为 URL / 本地路径 / ZIP / TOML。

---

## 8. 安全

- **TLS**：rustls 0.23，运行时 provider 为 rustls-rustcrypto；ring 仅作为传递依赖存在，不在代码路径上。
- **保险库**：`vault.rs` BYOK 密钥派生（AES-256-GCM），`encrypt` 返回 `Result`，`Drop` 在锁毒化时仍擦除敏感数据。
- **安全哨兵**：`sentinel.rs`（设计见 [ADR-0014](./adr/0014-sentinel-security.md)）— 失败尝试计数锁定 + 发送速率限制；Fail Open、目标 SHA-256 哈希落盘、动作池隔离、redb 单事务原子预留。
- **HTML 净化**：Flutter 侧 `utils/html_sanitizer.dart` 处理无引号事件属性、`srcset`、`javascript:` 变体，并对 `onTapUrl` 做白名单。
- **锁中毒恢复**：`lib.rs` 提供 `lock_or_recover` / `read_or_recover` / `write_or_recover`，全库替换 `.lock().unwrap()`；`make audit-locks` 防回归。

---

## 9. 路径与配置

- `paths.rs` 是持久化目录的唯一权威：`data/`、`config/`、`logs/`、`plugins/` 全部由数据根派生。
- 数据根来源：二进制模式 `main.rs --data-root`（默认 `.`）；Flutter 模式 `api_init_with_root`，桌面端取 application-support 目录，可用环境变量 `XiYuanDataRoot` 覆盖。

---

## 10. 构建与门禁

```bash
cd rust
cargo build --release                        # 构建 xiyuan + xiyuan_core
cargo test                                   # 243 个测试
cargo clippy --all-targets -- -D warnings    # CI 门禁
cargo fmt --check
```

- Windows 发布构建：`build.bat`（定位 ATL/MFC 后执行 `flutter build windows --release`）、`deploy.bat`（复制到 `dist/release`，可用 `XIYUAN_DEPLOY_DIR` 覆盖）。
- Makefile：`make lint`（clippy + fmt + `audit-locks`）、`make flutter-windows`、`make rust-cross-all`（Linux x86_64/ARM64、RISC-V、Android ARM64）。
- CI：`.github/workflows/ci.yml`（Rust 编译/Clippy/测试、交叉编译、覆盖率、Flutter 分析与测试、合规与安全审计、文档检查）与 `release.yml`（按 tag 构建三平台产物）。

---

## 11. 相关文档

| 文档 | 说明 |
|------|------|
| [README.md](../README.md) | 项目概览与规模数字 |
| [API.md](./API.md) | Flutter Bridge / WASM 插件 API |
| [COMPONENT_SPECS.md](./COMPONENT_SPECS.md) | UI 组件规格与设计令牌 |
| [DOC_INVENTORY.md](./DOC_INVENTORY.md) | 文档清单与正本对照 |
| [adr/](./adr/) | 架构决策记录 |
| [CHANGELOG.md](../CHANGELOG.md) | 版本变更历史 |

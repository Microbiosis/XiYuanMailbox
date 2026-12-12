# V3.5.1 "Obsidian" — 架构全盘重构：彻底清除历史遗留

> **已归档**（2026-12-12）：「V3.5.1 "Obsidian" 架构全盘重构设计」已完成，结论已被当前实现取代。文中数字与结构为当时状态，不代表现状。
> **现状入口**：[架构与模块](../../../ARCHITECTURE.md) ｜ [文档状态](../../../DOC_INVENTORY.md)

> 状态：已确认 | 日期：2026-05-23 | 审查：架构审计通过

## 动机

V3.5.0 完成了 9 个功能模块的 Rust 迁移，但留下了三个结构性债务：

1. **平台检测碎片化** — 同一逻辑 6 处独立实现，16 文件绕过抽象层裸调 io.popen/os.execute
2. **协议层停滞** — IMAP/SMTP/POP3 仍在 Lua 中用命令字符串拼装，PGP shell out 到系统 gpg
3. **UI 层职责混乱** — 通知/声音/TUI 留在 Lua，徒增跨层复杂度

架构审计综合得分 50/100。本设计一次性解决所有问题。

## 原则

- **不搞向后兼容** — 旧代码直接删除，无过渡期，无 deprecation，无 shim
- **每个功能只在最合适的层存在一次** — Rust 做系统/协议/加密，Flutter 做 UI/通知，Lua 做纯逻辑
- **删除优先于新增** — 净减少 ~8,400 行

## Phase 1: Rust 统一平台层

### 1.1 Rust 增强

文件: `rust/src/platform/system.rs` (新增 3 函数)

| 函数 | 实现 | 替换 |
|------|------|------|
| `terminal_size()` | `terminal_size` crate → `{cols, rows}` | `XiYuanTUI:217` io.popen |
| `locale()` | `sys-locale` crate → `"zh-CN"` | `XiYuanI18n:143` reg query |
| `env_var(name)` | `std::env::var` 安全封装 → `String \| nil` | 各处 `os.getenv` |

文件: `rust/src/platform/fs.rs` (新增 4 函数)

| 函数 | 实现 | 替换 |
|------|------|------|
| `create_dir(path)` | `std::fs::create_dir_all` | `XiYuanLog:233` os.execute mkdir |
| `list_dir(path)` | `std::fs::read_dir` → 文件名数组 | `XiYuanMaildir:817` io.popen |
| `is_dir(path)` | `std::fs::metadata` | 各处 |
| `is_file(path)` | `std::fs::metadata` | 各处 |

### 1.2 Lua 精简

| 文件 | 操作 |
|------|------|
| `XiYuanShell.lua` | 删除 io.popen 降级分支，`Shell.os()` 仅调用 `ext.platform.system.os_name()` |
| `XiYuanPaths.lua` | 删除 `get_os()`、删除硬编码路径、全部委托 `ext.platform.dirs.*` |
| `core/paths/detect.lua` | 删除 |
| `core/paths/query.lua` | 删除 |
| `core/paths/dirs.lua` | 删除 |
| 16 个裸 io.popen 文件 | 改为 `ext.platform.system.*` 或 `ext.platform.fs.*` |
| 8 个裸 os.execute 文件 | 改为 `ext.platform.fs.*` |

### 1.3 依赖变更

```
之前: Search → Utils → Paths → Shell → ext.platform.system (5 层)
之后: Search → ext.platform.system (1 层)
```

---

## Phase 2: Rust 功能模块迁移

### 2a. PGP

文件: `rust/src/pgp.rs` (已有骨架，完整实现)

Crate: `sequoia-openpgp`

```rust
// ext.pgp.* Lua API
encrypt(plaintext, pubkey_armored) → armored_ciphertext
decrypt(ciphertext, seckey_armored) → plaintext
sign(data, seckey_armored) → armored_signature
verify(data, signature, pubkey_armored) → bool
generate_key(userid) → {public_key, secret_key}
import_key(armored) → key_id
list_keys() → [{id, userid, created_at}]
```

删除: `src/xiyan/crypto/XiYuanPGP.lua` (884 行)

### 2b. 协议层

新模块: `rust/src/protocol/`

```
protocol/
  mod.rs          → 注册 ext.mail.*, SessionPool 管理
  account.rs      → AccountConfig 结构体
  auth.rs         → OAuth2 令牌刷新 (oauth2 crate)
  pool.rs         → SessionPool { imap, smtp } + 连接复用/超时/重连
  imap/
    mod.rs        → ImapSession: connect, login, list, fetch, search, idle, set_flags
    types.rs      → ImapMail, ImapFolder, FetchOptions, SearchQuery
  smtp/
    mod.rs        → SmtpSession: connect, auth, send
  pop3/
    mod.rs        → Pop3Session: connect, login, list, retr, dele
```

Crates: `async-imap`, `lettre`, `async-native-tls`, `oauth2`

Lua API (收缩为高层):

```lua
-- config: {email, name, imap_host, imap_port, smtp_host, smtp_port,
--          auth: {password = "..."} | {oauth2 = {token, refresh_url}}}
ext.mail.connect(config)  → session_id
ext.mail.disconnect(sid)  → ok
ext.mail.fetch(sid, folder, opts)  → [{id, from, subject, body, date, flags, ...}]
ext.mail.send(sid, envelope)       → message_id
ext.mail.search(sid, query)        → [id, ...]
ext.mail.set_flags(sid, ids, flags)→ ok
ext.mail.sync(sid, folder)         → {new, deleted, changed}
```

删除:
- `protocol/XiYuanIMAP.lua`, `XiYuanIMAPCommand.lua`, `XiYuanIMAPResponse.lua`, `XiYuanIMAPUtils.lua`
- `protocol/XiYuanSMTP.lua`, `protocol/XiYuanPOP3.lua`, `protocol/XiYuanProtocol.lua`, `protocol/XiYuanOAuth2.lua`
- `service/XiYuanNetClient.lua`
- 重写: `service/XiYuanAccount.lua`, `service/XiYuanMail.lua` (改用 `ext.mail.*`)

---

## Phase 3: Flutter 接管 UI 层

### 3a. 桌面通知

Flutter 用 `flutter_local_notifications` 包。

Rust 暴露 `ext.notify.trigger(title, body, urgency)` → event_bus → Flutter event stream → 本地通知。

删除: `ui/notify/XiYuanNotifyDesktop.lua` (500+ 行)

### 3b. TUI 终端界面

当前 3,076 行 Lua TUI → 在 Flutter 中以终端模拟 widget 实现，嵌入现有 app。

Flutter 新增:
- `lib/widgets/terminal_view.dart` — VT100/ANSI 序列渲染、光标跟踪、颜色
- `lib/services/terminal_service.dart` — 命令解析与路由 (→ Rust ext.mail.*)
- 终端命令行的 Tab 补全、历史记录由 Flutter 本地实现

删除:
- `ui/XiYuanTUI.lua`, `ui/XiYuanTUIApp.lua`
- `ui/cli/XiYuanCLI.lua`, `ui/cli/XiYuanCLICommands.lua`, `ui/cli/XiYuanCLIOutput.lua`, `ui/cli/index.lua`

### 3c. GUI 平台检测

Flutter 原生 `dart:io` `Platform.isWindows` / `Platform.isMacOS` / `Platform.isLinux`。

删除: `XiYuanGUIApp.lua` 中的 `io.popen("uname -s")`

### 3d. 终端尺寸

Rust `ext.platform.system.terminal_size()` → Flutter 通过 bridge 获取。

---

## Phase 4: 清理收尾

### 删除以下 Lua 源文件

| 文件 | 原因 |
|------|------|
| `src/xiyan/core/paths/detect.lua` | Phase 1: Rust 取代 |
| `src/xiyan/core/paths/query.lua` | Phase 1: Rust 取代 |
| `src/xiyan/core/paths/dirs.lua` | Phase 1: Rust 取代 |
| `src/xiyan/offline/index.lua` | 死代码 (返回 `{}`) |
| `src/xiyan/crypto/XiYuanPGP.lua` | Phase 2a: Rust pgp |
| `src/xiyan/protocol/XiYuanIMAP.lua` | Phase 2b |
| `src/xiyan/protocol/XiYuanIMAPCommand.lua` | Phase 2b |
| `src/xiyan/protocol/XiYuanIMAPResponse.lua` | Phase 2b |
| `src/xiyan/protocol/XiYuanIMAPUtils.lua` | Phase 2b |
| `src/xiyan/protocol/XiYuanSMTP.lua` | Phase 2b |
| `src/xiyan/protocol/XiYuanPOP3.lua` | Phase 2b |
| `src/xiyan/protocol/XiYuanProtocol.lua` | Phase 2b |
| `src/xiyan/protocol/XiYuanOAuth2.lua` | Phase 2b |
| `src/xiyan/service/XiYuanNetClient.lua` | Phase 2b |
| `src/xiyan/ui/notify/XiYuanNotifyDesktop.lua` | Phase 3a |
| `src/xiyan/ui/XiYuanTUI.lua` | Phase 3b |
| `src/xiyan/ui/XiYuanTUIApp.lua` | Phase 3b |
| `src/xiyan/ui/cli/XiYuanCLI.lua` | Phase 3b |
| `src/xiyan/ui/cli/XiYuanCLICommands.lua` | Phase 3b |
| `src/xiyan/ui/cli/XiYuanCLIOutput.lua` | Phase 3b |
| `src/xiyan/ui/cli/index.lua` | Phase 3b |

### 删除以下测试文件

| 文件 | 原因 |
|------|------|
| `tests/unit/org/test_rule.lua` | 空壳存根 |
| `tests/unit/spell/test_spell.lua` | 空壳存根 |
| `tests/unit/tools/test_cleanup.lua` | 空壳存根 |
| `tests/unit/platform/test_platform.lua` | 空壳存根 |
| `tests/unit/security/test_security.lua` | 空壳存根 |
| `tests/unit/protocol/test_protocol.lua` | 协议全迁 Rust |

### 更新构建文件

- `Makefile` — 移除 test-unit 中的过期条目；移除 test-all 循环中对应的目录
- `tests/run.lua` — 移除对应条目

---

## 受影响模块总览

| 层 | 删除文件数 | 新增文件数 | 修改文件数 | 净代码变化 |
|----|:---:|:---:|:---:|:---:|
| Rust | 0 | 10 | 4 | +2,800 |
| Lua | 27 | 0 | 18 | -10,000 |
| Flutter | 0 | 4 | 2 | +800 |
| 测试 | 6 | 0 | 2 | -2,000 |
| **合计** | **33** | **15** | **26** | **−8,400** |

## 测试策略

- Rust 新模块每函数至少 1 个单元测试
- Lua 侧依赖 Rust 模块处用 pcall 包裹，VM 池借出独立 VM 测试
- Flutter 新页面至少 1 个 widget test
- `cargo test` + `make test` 必须在每个 Phase 结束时全部通过

## 风险与缓解

| 风险 | 缓解 |
|------|------|
| 全迁策略一次性改动大 | 按 Phase 逐个提交，每步独立可测可回滚 |
| async-imap/lettre 行为与旧 Lua 协议不一致 | 每个协议函数写集成测试对比预期输出 |
| TUI 从 Lua 迁 Flutter 丢失终端原生体验 | Flutter terminal_view 使用 xterm.js 级别 VT100 模拟 |
| OAuth2 流程迁移破坏现有认证 | 保留 `XiYuanOAuth.lua`（简短工具模块），仅删 `XiYuanOAuth2.lua`（协议实现） |

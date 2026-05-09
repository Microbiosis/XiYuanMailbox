# XiYuan Mailbox V3.4.0 "Coral" — 实施规划

## 当前状态

| 层 | 完成度 | 关键缺口 |
|----|--------|---------|
| Lua 业务逻辑 | ~95% | ext.mail_* 全局函数未注册 |
| Rust 宿主 | ~85% | frb 代码生成未执行、Lua VM 池未启用、两个 VM 单例未合并 |
| Flutter UI | ~50% | MailService 未连接 Rust、设置页空回调、PixelCanvas MethodChannel 未对接 |
| EventBus | ✅ 已实现 | 核心就绪，待集成到完整流程 |

## 优先级排序

### P0 — 打通 Flutter ↔ Rust 链路

**目标：Flutter 界面显示 Rust/Lua 返回的真实数据**

1. 执行 `flutter_rust_bridge_codegen generate`
   - 输入：`rust/src/api.rs` 中的 `api_init / api_fetch_inbox / api_fetch_mail / api_send_mail / api_search_mails / api_account_info / api_event_poll / api_event_publish`
   - 输出：`flutter/lib/bridge/rust_bridge.dart`（XiYuanApi 类 + FFI 绑定）
   - 状态：`api.rs` 已完成，仅差执行 codegen

2. 连接 Flutter MailService
   - `main.dart`：取消注释 `XiYuanApi.init()`，传入 `MailService`
   - `mail_service.dart`：取消注释所有 `_api.xxx()` 调用
   - 验证：收件箱显示占位数据 → 后续换 Lua 真实数据

### P1 — 注册 Lua 侧 ext.mail_* 函数

**目标：Lua 业务层能响应 Rust 的邮件查询**

当前 `api.rs` 调用 `ext.mail_list()` 等函数，`lib.rs` 有 Rust 侧占位实现。需要 Lua 侧真正注册这些全局函数，桥接到 `xiyan.service.XiYuanMail` 等已有服务类。

```
方案 A（推荐）：写一个 ext_mail.lua 适配模块
  ext.mail_list   → require("xiyan.service.XiYuanMail").list()
  ext.mail_get    → require("xiyan.service.XiYuanMail").get()
  ext.mail_send   → require("xiyan.service.XiYuanMail").send()
  ...

方案 B：Rust 侧直接用 mlua 调用 require("xiyan.service.XiYuanMail")
  优点：跳过全局函数层
  缺点：Rust 需要知道 Lua 模块路径
```

### P2 — 合并 Lua VM 单例 + 启用 VmPool

**问题**：`bridge.rs`（C ABI FFI）和 `lua_host.rs`（frb API）各自创建了独立的 Lua VM，`main.rs` 还有第三个。

**方案**：统一为 `LuaHost::global()`，其他模块通过它获取 VM。

**VmPool**：`lib.rs` 已有骨架（channel + 线程池），但 `acquire()` 每次都新建 VM。改造为真正的池——预创建 N 个 VM，`acquire()` 借出一个，用完归还。

### P3 — Flutter ↔ Rust 实时事件流

**目标**：Rust EventBus → frb Stream → Flutter UI 自动刷新

当前 `api_event_poll()` 是拉模式（Flutter 定时轮询）。frb 支持 Rust `Stream` 映射为 Dart `Stream`。

```rust
// api.rs 新增
pub fn api_event_stream() -> impl Stream<Item = Vec<u8>> {
    // 订阅 EventBus，序列化为 JSON 字节流
}
```

### P4 — UI 功能补全

1. 设置页
   - 深色模式切换 → ThemeMode 状态管理
   - 账户管理 → 调用 `api_account_info()`
   - 安全与加密 → 展示 E2EE/PGP 状态

2. 邮件详情页
   - `_MailTile._showDetail` 目前是 AlertDialog → 改为独立页面
   - 显示附件列表、标签、已读/星标切换

3. PixelCanvas 对接
   - Rust 侧注册 `xiyuan.canvas` MethodChannel handler
   - 调用 `canvas_lua::register()` 已就绪

### P5 — 跨平台/跨架构编译

| 目标 | 工具 | 状态 |
|------|------|------|
| Windows x86_64 | MSVC | ✅ 可编译 |
| Linux x86_64 | GNU | `.cargo/config.toml` 已配置 |
| Linux ARM64 | GNU | `.cargo/config.toml` 已配置 |
| macOS x86_64/ARM64 | Apple Clang | `.cargo/config.toml` 已配置 |
| Windows ARM64 | MSVC | `.cargo/config.toml` 已配置 |
| RISC-V Linux | GNU | `.cargo/config.toml` 已配置 |
| Android ARM64 | NDK | 需配置 Flutter + frb 交叉编译 |

**交叉编译方案**：推荐 `cargo-zigbuild`（Zig 自带跨平台 C 编译器，解决 mlua vendored 的 C 编译问题）。

**已做**：`rust-toolchain.toml` 锁定 Rust 1.85。

### P6 — Android 移动端适配

- 路径：Flutter 启动时通过 `path_provider` 获取沙箱路径，frb 传给 Rust
- Lua 模块嵌入：已有的 `include_dir!` 编译期嵌入方案在 Android 上同样有效
- 生命周期：Flutter 监听 AppLifecycleState，通过 EventBus 的 SystemShutdown/HealthPing 控制 Rust 休眠/唤醒
- 响应式 UI：当前 Flutter 布局未写死宽高，适配移动端需增加 LayoutBuilder + 断点

## 架构原则（不可妥协）

1. **Flutter 永远不直连 Lua** — 必经 Rust 和 frb
2. **Lua VM 不跨线程共享** — 每线程一个 VM，或每次任务新建
3. **耗时不阻塞 UI** — Rust 侧异步操作在 tokio spawn_blocking 中执行
4. **无中心化后端** — 所有数据在用户设备，IMAP/SMTP 由用户提供
5. **入口是 Rust main.rs** — 不是 Lua，Rust 负责环境预检、崩溃恢复、Watchdog

## 依赖版本（已固化）

```toml
mlua = { version = "0.11.6", features = ["lua55", "send"] }
rusqlite = { version = "0.31", features = ["bundled"] }
rustls = { version = "0.23", default-features = false, features = ["ring", "std", "tls12"] }
tokio-rustls = { version = "0.26", default-features = false, features = ["ring", "tls12", "logging"] }
flutter_rust_bridge = { version = "2", optional = true }
```

Rust 工具链：`1.85`（`rust-toolchain.toml`）

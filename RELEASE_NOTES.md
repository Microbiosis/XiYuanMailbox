# XiYuan Mailbox V3.4.0 "Coral" 发布说明

**发布日期**: 2026-05-07
**代号**: Coral (珊瑚)
**版本**: 3.4.0

---

## 重要更新

### Rust 宿主机替代 C/C++ 扩展

项目由纯 Lua + C/C++ 扩展架构升级为 **Rust 宿主机 + Lua 5.5 逻辑层**：

- **Rust 运行时** 成为项目唯一宿主机，入口 `rust/src/main.rs`
- **Lua 5.5 内嵌** 通过 `mlua 0.11.6` vendored 静态链接，零外部 Lua 依赖
- **异步运行时** Tokio（full features），支持真正的非阻塞 I/O
- 28 个 Rust 模块：lua_host, database, tls, socket, event_bus, vault, bayes, watchdog 等

### Flutter ↔ Rust 类型安全桥接

- **flutter_rust_bridge V2** 替代手写 C FFI
- Dart 与 Rust 间复杂数据结构零拷贝传输
- 双端 Future 异步对齐
- `api.rs` 统一桥接接口，`flutter/lib/bridge/` 自动生成 Dart 类型绑定

### 事件总线 (EventBus)

- Rust 侧实现事件总线核心（`event_bus.rs`）
- 支持 Lua ↔ Rust ↔ Flutter 三端双向事件传递
- Flutter 通过 frb Stream 订阅实时事件，UI 自动刷新

### 插件安全沙箱

四级安全验证管道：
1. 静态语法扫描 — 临时 Lua VM 预检
2. 权限 Manifest 解析 — 提取声明权限
3. UI 拦截授权 — Flutter 弹窗用户确认
4. 沙箱封存 — 受限 _ENV，剥夺 io/os 权限

### 跨架构编译

- 支持 7 个目标架构：x86_64 (Windows/Linux/macOS)、ARM64 (Linux/macOS/Windows)、RISC-V Linux
- `rust-toolchain.toml` 锁定 Rust 1.85
- 推荐 `cargo-zigbuild` 交叉编译

### Android 移动端支持

- Flutter 生命周期与 Rust 休眠/唤醒同步
- 路径解耦：path_provider → frb → Rust
- 响应式 UI：LayoutBuilder + 断点

---

## 升级指南

### 从 v3.3.0 升级

v3.4.0 是架构性大版本：

- **安装方式变更**：不再使用 `luarocks`，改用 `cargo build`
- **入口变更**：从 `lua src/xiyan/init.lua` 变为 `cargo run` 或 Flutter 启动
- **Lua 侧 API 兼容**：`xiyan.*` 模块路径保持不变，Lua 逻辑层向后兼容
- **配置兼容**：`XiYuan.toml`、`config/` 目录格式不变

### 新增依赖

| 组件 | 说明 |
|------|------|
| Rust 1.85+ | rust-toolchain.toml 锁定版本 |
| Flutter 3.x+ | GUI 模式（可选） |

---

## 已知问题

- Flutter ↔ Rust 实时事件流（frb Stream）已完成 API，待完整集成测试
- Lua VM 池（VmPool）骨架已就绪，预创建和回收逻辑待完善

---

## 致谢

感谢所有参与 V3.4.0 "Coral" 开发的团队成员。

---

*XiYuan Mailbox Team*
*2026年5月*

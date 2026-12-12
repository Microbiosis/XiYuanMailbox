# 跨端去中心化插件系统架构设计方案 — V3.4.0 "Coral"

> **已归档**（2026-12-12）：记录 V3.4.0 "Coral" 的跨端去中心化插件系统架构设计方案，该方案已被后续版本取代。文中数字与结构为当时状态，不代表现状。
> **现状入口**：[ARCHITECTURE.md](../ARCHITECTURE.md)

## 1. 底层与前端架构 (Rust ↔ Flutter)

- **Rust 为绝对宿主：** 真正的入口为 Rust main.rs（或移动端的 .so 加载点）。由 Rust 负责分配内存、初始化配置，并拉起 UI 层和逻辑层。
- **前端桥梁：** 采用 flutter_rust_bridge (frb) V2，淘汰手写 C FFI。实现 Dart 与 Rust 间复杂数据结构的零拷贝传输，且双端 Future 异步完美对齐。
- **零拷贝渲染：** 对于 pixel_canvas 生成的图表或像素数据，严禁通过常规 FFI 传输巨型 Vec<u8>。必须利用 Flutter 的 TextureRegistry 共享内存，实现零拷贝渲染。
- **生命周期同步：** 由 Flutter 监听移动端后台状态变化。退入后台时，指令 Rust 挂起 IMAP 轮询；恢复前台时，指令 Rust 断线重连。
- **响应式 UI：** 弃用绝对坐标。前端采用 LayoutBuilder 彻底贯彻响应式设计；PC 端呈现三栏经典视图，手机端自动折叠为单栏加抽屉结构。
- **路径解耦：** 彻底抛弃硬编码路径。统一由 Flutter 层通过 path_provider 获取系统合法文档目录，并在系统启动时注入给 Rust 核心。

## 2. 插件引擎与并发控制

- **破除看门狗阻塞假死：** debug.sethook 无法监控 Rust 侧的阻塞 I/O。必须在 Rust 侧对所有跨越 C FFI 的网络和数据库操作强加 Tokio 的 Timeout 超时控制。
- **根除 WAL 写锁冲突：** 多个 Lua VM 并发修改 SQLite 会导致报错。必须引入单一的"数据库写入 Actor（线程）"，所有 VM 的修改请求通过消息队列排队处理。
- **隔离 VM 池状态：** 从架构层面规定 Lua 业务模块必须为"无状态 (Stateless)"。任何持久化数据必须写回 Rust/SQLite。

## 3. 安全防线与极端沙箱化

### 3.1 统一的安全验证管道 (The Pipeline)

1. **静态语法扫描：** Rust 拉起一个一次性的临时 Lua VM，尝试 load() 但不进行 pcall() 执行。
2. **权限元数据解析 (Manifest)：** 利用正则或 Lua AST 解析器，提取代码头部的注释声明（--@name, --@permission）。
3. **拦截与用户授权 (UI Intercept)：** Rust 暂停处理，将解析出的插件名和权限要求返回给 Flutter。
4. **沙箱封存：** 用户同意后，Rust 将代码写入本地沙箱，并在后续主流程中为其分配受限的 _ENV。

### 3.2 多维防爆盾策略

- **域名反转绑定机制：** 强制规定插件的 ID 必须是反转域名格式（如 com.github.username.plugin_name）。
- **Lua 运行时环境隔离：** 使用极其干净的 _ENV，彻底剥夺脚本访问本地文件系统 (io) 和系统命令 (os.execute) 的权限。
- **超时与内存绞杀：** 一旦发现劣质脚本陷入死循环，Rust 的 Watchdog 机制将立即通过 catch_unwind 将其强行终止。

## 4. 去中心化分发与扩展应用

### 4.1 核心安装与订阅模式

- **直链解析安装 (URL Install)**
- **配置分享代码 (Snippet Share)**
- **本地拖拽与文件导入 (Local Import)**
- **去中心化的"订阅源"模式：** 架构底层提供"订阅聚合引擎"，前端提供"订阅源管理器"和"聚合商店"。

### 4.2 多端配置同步 (拥抱 WebDAV)

- 在 Rust 中引入 webdav-client 模块。
- 用户填入个人的 WebDAV 账号（如坚果云、自建 NAS 等）。
- Rust 实时监控 plugins/ 目录和 settings.db 的变化，自动利用 L5 层加密体系加密后推送到用户的 WebDAV 空间。

### 4.3 自带密钥 (BYOK) 的本地智能

- 在 L6（基础层）的加密数据库中，开辟专用的"密钥金库 (API Keys Vault)"。
- **云端大语言模型：** 用户填入 OpenAI、DeepSeek 等 API Key。Lua 插件只需调用 ai.ask()，底层自动携带用户的 Key 发起请求。
- **本地大模型支持：** 支持接入本地的 Ollama 端口（如 localhost:11434），彻底实现离线且隐私安全的 AI 处理。

---

## 附录：6 大致命陷阱与排雷方案

| # | 陷阱 | 当前状态 | 实现位置 |
|---|------|----------|----------|
| 1 | 看门狗与 Rust 阻塞的"盲区" | ✅ 已排雷 | `socket.rs` — 所有 I/O 操作强制 `tokio::time::timeout` |
| 2 | 多 VM 池"幽灵状态" | ✅ 已排雷 | `lib.rs` — v4 架构采用瞬态 VM，每次新建，零状态泄漏 |
| 3 | 静态嵌入与插件市场冲突 | ✅ 已排雷 | `main.rs` — "双轨制加载"：核心 include_dir! + 外部文件动态加载 |
| 4 | SQLite WAL 写锁竞争 | ✅ 已排雷 | `database.rs` — 单一 Write Actor 线程，消息通道排队写入 |
| 5 | 崩溃热重启"资源黑洞" | ✅ 已排雷 | `main.rs` — `panic_cleanup()` 钩子：DB checkpoint + 锁释放 + EventBus 通知 |
| 6 | 像素画布 FFI 性能深渊 | ⚠️  已设计 | `canvas.rs` — C FFI 零拷贝指针传递（`xiyuan_canvas_lock/unlock`），Texture widget 待对接 |

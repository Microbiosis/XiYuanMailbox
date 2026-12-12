# 汐源邮箱 Changelog

所有重要的版本更新将记录在此文件中。遵循 [Keep a Changelog](https://keepachangelog.com/zh-CN/1.0.0/) 规范。

> 最后核对：2026-12-12（「未发布」章节依据本轮实跑结果；历史版本条目为当时记录，不改写）

## [未发布] 全面优化

### 行为变更
- **离线队列出队顺序** — 改为 priority 降序（数值越大越先执行），原实现为反序；队列改用 `VecDeque`
- **搜索结果 `total`** — 返回真实命中数（原最多等于 limit）
- **插件目录统一** — 全部路径收敛到 `data_root/plugins`（原部分为 CWD 相对路径）
- **Sentinel 磁盘记录** — 键改为 `{target_hash}:{action}:{created_at}-{rand}` 前缀格式，旧记录清空（安全计数，可接受）
- **删除 `api_event_poll`** — 推模式 EventStream 早已替代
- **插件元数据解析失败** — 由 `unwrap_or_default()` 改为 `warn!` + 跳过
- **索引写入** — 通道满时不再静默丢弃，改为告警；索引 Actor 改用定时提交
- **存储 API 异步化** — `apiStorageToggleRead/Star/Delete/FetchMail/FetchInbox/SearchQuery` 去掉 `frb(sync)`，Dart 侧 `await`

### 健壮性
- **锁中毒面清零** — 全库 88 处 `.lock()/.read()/.write().unwrap()` 替换为 `lock_or_recover`/`read_or_recover`/`write_or_recover`；`Makefile audit-locks` 防回归
- **bayes 三锁合一** — 词表与样本总数合并为 `RwLock<BayesModel>`，消除撕裂读
- **vault 加密** — `encrypt` 返回 `Result`，不再 panic；`Drop` 在锁毒化时仍擦除敏感数据
- **event_bus** — `subscribe()` 未初始化时自动初始化；`publish()` 毒化时恢复而非丢事件
- **Store 背压** — `send_cmd` 通道满时退化为阻塞发送，Tokio 上下文中返回明确错误而非 panic
- **HTTP 统一** — 新建 `net/http.rs`，移除 `feed.rs` 手写 HTTP（`Handle::current()` panic、chunked 截断、302 死代码）

### 性能
- **Sentinel** — 前缀键区间扫描替代全表扫描，策略缓存 60s，周期性清理过期记录
- **规则/离线队列** — redb 写操作移出内存锁，避免阻塞读取
- **`storage_mail_to_info`** — 改为所有权传递，去掉每封邮件约 15 次 String clone

### Flutter UI 结构
- **`api/mod.rs`** 1846 → 约 540 行，拆分为 `models`/`app`/`events`/`idle`/`template`/`plugin_install`/`plugin_lifecycle`/`plugin_actions`/`plugin_repo`
- **`plugin_manager.dart`** 1444 行 → 10 个文件；`PluginStoreService` 构造期副作用移入 `init()`
- **`mail_detail.dart`** 拆分为 8 个文件；状态改为 `ValueNotifier` 局部化；HTML 净化加固（无引号事件属性、srcset、`javascript:` 变体、`onTapUrl` 白名单）
- **`settings.dart`** 拆分；AI 配置对话框改为自持并释放 controller
- 新增 `utils/formatters.dart`、`widgets/empty_state.dart`、`widgets/loading_state.dart`

### 依赖
- `zip` 2→3、`mail-parser` 0.9→0.11、`pgp` 0.19→0.22、`wasmtime` 45→48、`aes-gcm` 0.10→0.11 + 全套兼容更新
- **阻塞**：`imap` 3.0 稳定版尚未发布；`rand` 0.9 因 `rand_core` 多版本共存暂缓

### 测试
- Rust 214 → 243（235 单元 + 8 集成；+并发 bayes、毒化锁、前缀扫描、过期清理、队列优先级、引号解析）
- Flutter 测试文件 8 个（+HTML 净化攻击向量、格式化工具、Sentinel 服务）

### 工具链
- Rust 1.95.0 → **1.100.1**（`rust/rust-toolchain.toml` + CI `RUST_VERSION`；交叉编译镜像 `rust:1.100.1-slim`）
- 修复 1.100.1 新增 Clippy lint 3 处：`canvas.rs` 的 `chunks_exact_mut` → `as_chunks_mut`、`canvas.rs` 与 `crypto/keystore.rs` 的 `for_kv_map`
- 已知告警：cargo 清单 lint 提示 `include_dir` 依赖未被使用（不阻断构建）

### 移除
- 删除遗留桥接 crate `flutter/rust/`（`xiyuan-flutter-bridge` v3.5.0，5 个文件），连同 Makefile 的 `flutter-dll` 目标与 `.gitignore` 的 `flutter/rust/target/` 条目；该 crate 不被任何代码或 CI 使用，`flutter/lib/bridge/` 由 `rust/src/api/` 经 flutter_rust_bridge 2.12.0 生成

### 文档
- 全量更新：仓库内 1.95 版本表述统一为 1.100.1；AGENTS / CLAUDE / CONTEXT / README / Windows 文档对齐当前事实
- 新增 `docs/DOC_INVENTORY.md`（文档状态与正本对照的唯一正本，含 152 份 Markdown 的状态清单）
- 新写 `docs/ARCHITECTURE.md` 与 `docs/PROJECT_PROGRESS.md`；重写 `docs/README.md` 索引
- 重写 `docs/API.md`：覆盖 Rust 侧 170 个 `pub fn api_*` 与 Dart 侧 163 个绑定，删除旧文档中并不存在的 7 个错误码，补齐 12 个此前未记录的域
- 重写 `docs/COMPONENT_SPECS.md`（令牌链路改为 `AppColors → SemanticTokens → ComponentTokens`，删除不存在的 `TerminalView` / `PluginCard`，`RiskBadge` 改为 0–10 分制）与 `docs/PLATFORM_MATRIX.md`（逐格按 CI 与工具链重建，修正 i686 / Windows ARM64 / macOS / Android 等级，通知与 TUI/CLI 改为实际实现）
- 修订 `docs/CODE_COMMENT_SPEC.md` 的示例与分隔线宽度统计；`docs/ENCODING.md` 补核对标注
- 归档过期整篇（归档区共 41 份）：旧版 `docs/ARCHITECTURE.md` → `docs/archive/ARCHITECTURE_V3.5.2.md`、旧版 `docs/PROJECT_PROGRESS.md` → `docs/archive/PROJECT_PROGRESS_2026-06-02.md`、`MIGRATION_PLAN.md` → `docs/archive/MIGRATION_PLAN_V3.5.2.md`、`docs/MIGRATION_V3.5.1_OBSIDIAN.md`、`docs/logto-analysis-report.md`、`docs/PROTOCOL_DESIGN.md`，以及 `docs/superpowers/` 整目录（15 份规格与计划）→ `docs/archive/superpowers/`；引用方（`docs/README.md`、ADR-0014、归档文档内部路径）同步改指
- 历史 / 计划 / 规格 / 归档文档统一加「历史记录 / 已归档」横幅与现状入口，不改写历史数字（归档区 41 份 + ADR 与 agents 文档）
- 知识库与外围文档：`vault/MOC.md`、`vault/arch/` 5 份、`vault/module/` 70 份、`themes/*/README.md` 6 份、`flutter/README.md`、`assets/tidal-resonance.md`、`.github/PULL_REQUEST_TEMPLATE.md` 对齐源码并补核对标注
- 修复全仓 Markdown 断链（相对链接与 vault 内 wikilink），并把无法由代码证实的说法标为「需复核」（主题目录无加载方、`AGENTS.md` 的 4 个自定义分诊标签尚未创建、ADR-0002 的 AES-256-GCM 迁移状态已过期）

## [V3.5.3] "Pearl" 珍珠 - 2026-06-01

### 新功能
- **IMAP IDLE 推送** — `protocol/imap/idle.rs`，后台独立线程长连接，RFC 2177 合规（29 分钟超时），新邮件通过 EventBus 广播 `MailReceived` 事件
- **HTML 邮件渲染** — `MailInfo` 新增 `body_html`/`body_text` 双字段，Flutter 用 `HtmlWidget` 安全渲染 HTML，AI/回复/转发使用纯文本
- **模板引擎** — `rust/src/template/mod.rs` 完整 Mustache-like 引擎，支持 `{{var}}`/`{{{raw}}}`/`{{#if}}`/`{{#each}}`/`{{else}}`/`{{>partial}}`/`{{!-- comment --}}`，16 个测试
- **插件功能键** — `manifest.rs` 新增 `ActionDecl`（`[[actions]]` 声明），插件可在邮件详情页/撰写页/工具栏注册自定义按钮
- **插件生命周期 API** — `api_plugin_list`/`api_plugin_uninstall`/`api_plugin_enable`/`api_plugin_disable`
- **插件仓库管理** — `plugin_registry.rs`，GitHub Release 资产直下（非 ZIP 全量下载），版本 tag 比对更新检测
- **插件安装重构** — 单一核心管线 `install_from_prepared_dir`，四种入口（URL/本地路径/ZIP/TOML），Flutter 侧统一 `_runInstall` + 通用输入对话框
- **Vault 密钥派生** — 自定义 PBKDF2 替换为 `pbkdf2` crate 标准实现

### WASM 安全加固
- **写缓冲区溢出修复** — 所有主机函数新增 `out_capacity` 参数，`write_bytes_safe()` 双层校验（线性内存 + 容量）
- **Fuel 盲区修复** — `host_call_elapsed_ms` 累计超时（2000ms）+ Epoch 中断，防止慢查询阻塞宿主
- **主机函数权限校验** — `check_permission()` 运行时强制检查 `mail.read`/`notification` 等权限，从 `PluginState.granted_permissions` 读取
- **内部键过滤** — `is_internal_key()` 阻止插件读写 `__*__` 配置键
- **`api_plugin_call_action` 五层安全链** — ID 格式校验/启用状态/清单校验/JSON 大小限制/审计日志

### 其他
- 删除 `ai.rs` 未使用的 `is_private_ip` 函数
- FRB codegen 重新生成全部 Dart 绑定
- 测试数：180 → 214（+16 模板 +2 IDLE +4 插件仓库 +12 其他）

## [V3.5.2] "Pearl" 珍珠 - 2026-05-23

### Lua → Rust 薄封装迁移 (Phase 1-2)
- **XiYuanConfig** (511→116行) 委托给 `ext.config`（TOML 解析 + 全局单例）
- **XiYuanLog** (386→96行) 委托给 `ext.log`（tracing + 文件轮转）
- **XiYuanMboxParser** (605→153行) 委托给 `ext.mbox`
- **XiYuanMaildir** (875→199行) 委托给 `ext.maildir`
- **XiYuanSearchEngine** (610→109行) 委托给 `ext.db` (tantivy)
- **XiYuanSearchParser** (573→118行) 简化为查询转换器
- **XiYuanSearchIndex** (600→88行) 委托给 tantivy
- **XiYuanCryptoUtils** — SHA-256/PBKDF2/Base64 改用真实加密实现 (sha2/pbkdf2/base64 crates)
- **XiYuanGC** 删除 (Lua GC 调优在 Rust/Dart 环境下无意义)
- **protocol/index.lua** 删除 (纯占位 stub)
- 消除 ~7,000 行重复 Lua 代码

### Lua → Flutter 迁移 (Phase 3)
- **XiYuanI18n** (1,146→426行) → `AppLocalizations` + 11 ARB + `LocaleNotifier`
- **XiYuanLocale** (894→372行) → 格式化方法内置于 Flutter
- **XiYuanPluginStore** (670→347行) → `PluginStoreService` + `PluginManagerPage`
- **XiYuanTemplateEngine/Renderer** → `TemplateEngine` + `TemplateEditorWidget`

### 新建 Rust 模块
- `rust/src/config/` — TOML 配置管理 (toml crate)
- `rust/src/log/` — 日志系统 (tracing + 文件轮转 + ANSI 色彩)
- `rust/src/crypto/cryptoutils.rs` — 加密工具函数 (SHA-256/PBKDF2/HMAC/Base64/Hex)

### 设计系统 — 三层令牌架构
- Layer 1: `AppColors` (原始令牌, hex only)
- Layer 2: `SemanticTokens` (语义令牌, light/dark 双实例)
- Layer 3: `ComponentTokens` (组件令牌, 36 属性)
- `_buildTheme(brightness)` 统一浅/深主题工厂
- 新增 `docs/COMPONENT_SPECS.md` (15 组件 + 4 状态模式)

### 修复
- `XiYuanPaths.chdir` 优先使用 `ext.platform.fs.chdir`
- `XiYuanStrings.uuid` 优先使用 `ext.string.uuid` (加密安全)
- XiYuanConfig.save 恢复默认路径回退

## [V3.5.1] "Obsidian" 黑曜石 - 2026-05-20

### 架构重构
- 协议模块 (IMAP/SMTP/POP3) 完整迁移至 Rust `protocol/`
- 重写 POP3 流管理，提升稳定性
- Rust 宿主模块组织优化，代码格式化与 lint 清理

## [V3.5.0] "Pearl" 珍珠 - 2026-05-17

### MIME / 搜索引擎 / E2EE 迁移
- MIME 编解码迁移至 `rust/src/mime/`
- 搜索引擎迁移至 tantivy (`rust/src/storage/`)
- E2EE 协议迁移至 `rust/src/e2ee/`
- 规则引擎迁移至 `rust/src/rule/`
- 离线队列迁移至 `rust/src/offline/`
- 清理向导迁移至 `rust/src/cleanup/`

## [V3.4.0] "Coral" 珊瑚 - 2026-05-07

### 架构变革

#### Rust 宿主机替代 C/C++ 扩展
- **Rust 运行时** 取代 ext/ C 扩展层，成为项目唯一宿主机
  - 入口：`rust/src/main.rs`（二进制）+ `rust/src/lib.rs`（cdylib + lib）
  - Lua 5.5 由 `mlua 0.11.6` vendored 内嵌，零外部依赖
  - 异步运行时：`tokio`（full features）
  - 28 个 Rust 源模块：lua_host, database, tls, socket, event_bus, vault, bayes, watchdog 等

#### Flutter ↔ Rust 类型安全桥接
- **flutter_rust_bridge V2** 淘汰手写 C FFI
  - Dart ↔ Rust 复杂数据结构零拷贝传输
  - 双端 Future 异步对齐
  - `api.rs` 统一定义桥接接口：api_init, api_fetch_inbox, api_fetch_mail, api_send_mail 等
  - `flutter/lib/bridge/` 自动生成 Dart 类型绑定

#### 零拷贝像素渲染
- **PixelCanvas** 对接 Flutter TextureRegistry
  - 图表/像素数据通过共享内存传输，避免 FFI 巨型 Vec<u8>
  - `canvas_lua.rs` Lua 绑定注册已就绪
  - Rust 侧 `canvas.rs` 像素缓冲区管理

#### 事件总线 (EventBus)
- **Rust 侧 EventBus**：`event_bus.rs` + `event_lua.rs`
  - 支持 Lua → Rust 和 Rust → Lua 双向事件传递
  - Flutter 通过 frb Stream 订阅实时事件
  - 事件类型：NewMail, SyncComplete, ConnectionStatus, SecurityAlert 等

#### 插件安全沙箱管线
- **四级安全验证管道**：
  1. 静态语法扫描（临时 Lua VM，load() 不执行）
  2. 权限元数据解析（Manifest 提取 --@name, --@permission）
  3. UI 拦截用户授权（Rust 暂停 → Flutter 弹窗确认）
  4. 沙箱封存（受限 _ENV，剥夺 io/os 权限）
- **域名反转绑定**：插件 ID 强制反转域名格式
- **无状态 VM 设计**：Lua 业务模块必须无状态，持久化数据写回 Rust/SQLite

#### 跨架构编译
- **目标架构扩展**：从 4 → 7 架构
  - 新增：Linux ARM64、Windows ARM64、RISC-V Linux
  - `rust-toolchain.toml` 锁定 Rust 1.85
  - `.cargo/config.toml` 交叉编译链接器配置
  - 推荐 `cargo-zigbuild`（Zig 自带跨平台 C 编译器）

#### Android 移动端适配
- **Flutter 生命周期同步**：AppLifecycleState → EventBus 控制 Rust 休眠/唤醒
- **路径解耦**：path_provider 获取沙箱路径 → frb 注入 Rust
- **响应式 UI**：LayoutBuilder + 断点，PC 三栏 → 手机单栏+抽屉

#### 数据库写入 Actor
- **根除 WAL 写锁冲突**：单一"数据库写入 Actor（线程）"，所有 VM 修改请求通过消息队列排队

#### Watchdog 健康监控
- **Rust 侧看门狗**（`watchdog.rs`）：监控 Lua VM 心跳，检测死循环/阻塞
- **Tokio Timeout 超时控制**：所有跨 FFI 网络和数据库操作强制超时

### 新增模块

- `rust/src/event_bus.rs` — Rust 侧事件总线核心
- `rust/src/event_lua.rs` — EventBus Lua 绑定
- `rust/src/watchdog.rs` — 健康监控看门狗
- `rust/src/vault.rs` — 加密保险库
- `rust/src/bayes.rs` — 贝叶斯垃圾邮件过滤
- `rust/src/canvas.rs` — 像素缓冲区管理
- `rust/src/canvas_lua.rs` — Canvas Lua 绑定
- `rust/src/feed.rs` — Feed/RSS 支持
- `rust/src/manifest.rs` — 插件清单解析
- `rust/src/vm_pool.rs` — Lua VM 池
- `rust/src/plugin_loader.rs` — 插件加载器
- `theme/starry-purple-night/` — 星紫夜主题
- `theme/deep-ocean/` — 深海主题（含渐变+特效）

### 改进

- 入口从 Lua 改为 Rust main.rs（环境预检、崩溃恢复、Watchdog）
- Lua 逻辑层保持模块化架构，140 个文件无循环依赖
- 文档更新：README 技术栈修正、ARCHITECTURE 架构层更新
- CI: `lua -p` 在 5.5 中已移除，改用 `loadfile` 检查语法
- Theme 系统：create_theme 添加 meta 字段，validate_theme 要求 meta.name

### Removed

- ext/ C 扩展目录（被 Rust 宿主机完全替代）
- 手写 C FFI（被 flutter_rust_bridge 替代）
- C 扩展头文件 (ext/src/bindings/include/)

---

## [V3.3.0] "Tide" 潮汐 - 2026-05-04

### 架构优化 (2026-05-04)

#### 跨平台增强
- **Android 平台** 新增完整支持 (XiYuanPlatformAndroid 348行)
  - Termux 环境检测与适配
  - 通知系统 (termux-notification API)
  - 电池/网络/存储信息采集
  - 剪贴板/URL打开/文件分享
- **多架构支持** 从 4→6 架构
  - 新增 ARM32 (ARMv7/armhf) 和 RISC-V64/32
  - 15+ 架构字符串检测 (uname -m + 环境变量 + /proc/cpuinfo)
  - C扩展头文件 9 个 XIYUAN_ARCH_* 宏
  - Makefile 交叉编译支持 (ARCH + CROSS_COMPILE)
- **跨平台命令修复** 零裸Unix命令残留
  - XiYuanMaildir ls/find/mkdir/rm -rf 全部分支化
  - XiYuanTUI stty size → mode con (Windows) 回退
  - XiYuanTestRunner find → dir /s /b (Windows)

#### UI层实现
- **XiYuanGUIApp** 从 75行TODO → 225行完整实现
  - 自动后端检测: lgi(GTK) → lqt(Qt) → cocoa → TUI回退
  - GTK3 主窗口布局 (侧边栏+邮件列表)
- **XiYuanTUIApp** 从 68行TODO → 114行
  - 接入 XiYuanTUI 框架 (48方法完整终端UI)
  - 视图切换/终端检测/彩色渲染/键盘事件循环
- **XiYuanCLI** 修复版本号+重复方法+子模块循环依赖
- **ui/ 子目录化** 通知→ui/notify/ 主题→ui/theme/ (顶层文件 11→5)

#### 协议层网络接入
- **XiYuanProtocol** 基类接入 XiYuanNetClient (ext.socket TCP/SSL)
  - _do_connect/_send_command/_receive_response 从 error() → 真实实现
- **XiYuanIMAPCommand/ SMTP/ POP3** _create_socket() 假实现→真实TCP
  - 移除 3处 `{send=function() return true end}` 假socket

#### 模块拆分
- **XiYuanKeyManager** 1403行→1136行 + XiYuanKeyGenerator 279行
  - 密钥生成独立模块 (5生成API + 6辅助方法)

#### 代码质量
- **OAuth去重** crypto/XiYuanOAuth 616→140行 (委托 protocol/XiYuanOAuth2)
- **死代码清理** XiYuanMIME重复builder()、XiYuanBase64无用__index
- **性能优化** mkdir_p O(n²)→O(1)、11模块setmetatable局部化
- **空目录清理** ext/src/bindings/include + docs/api/guides/protocol + plugins/builtin
- **TODO清零** 14个TODO/FIXME+42个空函数体→全部实现
  - E2EE AES-GCM/ChaCha20 三级回退链
  - XiYuanConfig 完整TOML解析器
  - XiYuanTagManager 真实文件I/O
  - XiYuanGUI/Dialog 占位→合理实现

#### 文档
- **PLATFORM_MATRIX.md** 164→200行 (Android列+C扩展架构矩阵)
- **ARCHITECTURE.md** 行数从估算→精确值 (60+模块)
- **docs/README.md** 版本+死链接修复

### 新增功能

#### 代码注释规范
- **CODE_COMMENT_SPEC.md** - 双语注释规范
  - 所有函数添加 @en 英文翻译
  - 100% 注释覆盖率
  - LDoc 标签标准化

#### 邮件解析器
- **XiYuanMboxParser** - MBOX 邮箱格式解析器
  - 解析 Unix MBOX 格式邮箱文件
  - 提取邮件头信息 (From/To/Subject/Date)
  - 支持增量解析（生成器风格迭代器）
  - From 行时间戳解析
  - UUCP-style From 清理
- **XiYuanEMLParser** - EML 单邮件格式解析器
  - 解析 RFC 5322 EML 格式
  - MIME 多部分内容解析
  - Base64/Quoted-Printable 解码
  - 附件分离与信息提取

### 修复

- 修复 XiYuanMboxParser 缺失 parse_string 方法
- 修复 XiYuanEMLParser Base64 解码使用 bit32 库问题
- 修复测试运行器合并测试套件逻辑

#### 架构缺陷修复 (2026-05-03)

**P0 严重修复:**
- **XiYuanNetClient** 从假实现重写为真实 TCP/SSL 网络通信 (接入 ext.socket + TLS)
- **XiYuanProtocol** 错误系统统一为 XiYuanError (消除三套互不兼容的错误格式)
- **XiYuanProtocol.sleep/with_timeout** 替换 CPU 忙等待为 socket.select + 协程实现
- **XiYuanEventBus** pause/resume 现已生效 (emit() 添加 _paused 检查)
- **XiYuanEventBus** once 处理器清理改进 (pcall 外执行，防止异常泄漏)

**P1 修复:**
- **init.lua** 移除 _G_xiyuan 全局可变状态
- **XiYuanConfig** DEFAULTS 版本号从 3.1.0 更新为 3.3.0
- **bindings.lua** 修正 socket_connect 返回 socket 对象而非布尔值
- **ext/xiyuan_socket.c** 添加 fileno() 方法 (TLS 集成前提)

**新增能力:**
- ext 新增 tls_wrap_socket() 统一 TLS 包装函数
- ext 新增 socket_fileno() 获取原始 fd
- XiYuanNetClient 支持 TCP + SSL/TLS + STARTTLS 三种连接模式

### 文档

- 新增 XiYuanMboxParser 和 XiYuanEMLParser API 文档
- 更新 FIX_PLAN.md 执行记录

## [v3.2.0] "Stellar" 星辰 - 2026-05-01

### 新增功能

#### Phase 3: 批处理与调度系统
- **XiYuanBatchOp** - 批量操作引擎
  - 支持最大并发数控制
  - 自动重试机制
  - 操作合并优化
  - 进度回调支持
- **XiYuanScheduler** - 任务调度器
  - 定时任务支持 (cron 表达式)
  - 延迟执行
  - 周期性任务
  - 任务取消功能
- **XiYuanQueue** - 优先级队列
  - 多优先级支持
  - FIFO/LIFO/优先级三种模式
  - 队列监控
  - 持久化选项

#### Phase 4: 数据分析与清理
- **XiYuanAnalyzer** - 数据分析引擎
  - 邮件统计分析
  - 趋势分析
  - 异常检测
  - 自定义指标
- **XiYuanQuota** - 配额管理
  - 存储配额跟踪
  - 配额预警
  - 配额使用报表
  - 配额策略配置
- **XiYuanCleanupWizard** - 清理向导
  - 智能清理建议
  - 安全删除机制
  - 回收站管理
  - 批量清理

#### Phase 5: 离线缓存与数据同步
- **XiYuanCache** - 本地缓存管理
  - 多种淘汰策略 (LRU/LFU/FIFO/TTL)
  - 持久化存储
  - 标签管理
  - 大小限制
- **XiYuanSync** - 多端同步引擎
  - 增量同步
  - 冲突解决 (5 种策略)
  - 版本追踪
  - 设备管理
- **XiYuanOffline** - 离线队列管理
  - 网络状态监控
  - 自动重试
  - 操作队列
  - 离线优先

#### Phase 6: 插件系统
- **XiYuanPlugin** - 插件管理器
  - 插件注册与发现
  - 生命周期管理
  - 沙箱隔离
  - 依赖管理
- **XiYuanStore** - 插件市场
  - 插件搜索
  - 安装/卸载
  - 版本管理
  - 评分系统

#### Phase 7: 数据导入导出
- **XiYuanImporter** - 导入引擎
  - EML 格式支持
  - MBOX 格式支持
  - CSV/JSON 格式支持
  - VCF/ICS 格式支持
  - 格式自动检测
- **XiYuanExporter** - 导出引擎
  - 多格式导出
  - 单文件/多文件模式
  - 自定义模板
  - 批量导出

#### Phase 8: 通知系统
- **XiYuanNotify** - 通知系统主入口 (59行)
  - 整合子模块
  - 代理核心方法
  - 工厂模式创建实例
- **XiYuanNotifyCore** - 通知核心管理器 (1109行)
  - 通知发送 (notify, notify_new_mail, notify_error 等)
  - 过滤逻辑 (按类型、优先级、发件人)
  - 聚合逻辑 (按发件人、线程、时间窗口)
  - 渠道处理 (桌面、声音、徽章)
  - 免打扰模式 (5 种预设)
  - 联系人管理
  - 事件系统
  - 统计数据
- **XiYuanNotifyTypes** - 类型定义 (278行)
  - 12 种通知类型 (NEW_MAIL/REPLY/FORWARD 等)
  - 4 级优先级 (LOW/NORMAL/HIGH/URGENT)
  - 4 种渠道 (DESKTOP/SOUND/BADGE/EMAIL_NOTIFY)
  - 5 种免打扰预设 (OFF/SLEEP/MEETING/FOCUS/CUSTOM)
  - 4 种聚合策略 (NONE/SENDER/THREAD/TIME)
  - 7 种桌面后端 (libnotify/dunst/KDE/GNOME/macOS/Windows/Terminal)
  - 通知模板 (new_mail/reply/error/system/success)
  - 分类规则 (social/promo/newsletter/system)
- **XiYuanNotifyDesktop** - 桌面通知后端 (541行)
  - 自动后端检测
  - 多平台支持
  - 操作通知
  - 声音播放
  - 徽章更新

**模块拆分记录**: 原 1714 行统一模块拆分为 4 个职责分明的子模块，总计 1987 行

#### Phase 8: 性能优化
- **XiYuanCacheOptimizer** - 缓存优化器
  - 热点分析
  - RLE 压缩
  - 预热策略
  - 优化建议
- **XiYuanConnectionPool** - 连接池管理
  - 连接复用
  - 健康检查
  - 负载均衡
  - 预热清理
- **XiYuanBatchOptimizer** - 批处理优化器
  - 操作合并
  - 自适应调度
  - 效率评分
  - 优化建议

#### Phase 9: 测试框架与 CI/CD
- **XiYuanTestRunner** - 测试运行器
  - 测试发现
  - 并行执行
  - TAP/JUnit 输出
  - 覆盖率收集
- **XiYuanCoverage** - 覆盖率工具
  - 多级别覆盖率
  - 多格式报告
  - 阈值检查
- **GitHub Actions CI/CD**
  - 多 Lua 版本测试
  - 覆盖率检查
  - 安全扫描
  - 自动发布

### 改进

- 核心模块测试覆盖率提升
- Lua 5.5 兼容性优化
- 错误处理增强
- 性能改进
- 代码质量提升

### 修复

- Lua 5.5 兼容性修复
  - `os.hostname()` 移除问题
  - `loadstring()` 移除问题
  - 数字索引修复
- JSON 解析修复
- HTML 模板解析修复
- 批量操作边界条件修复

### 文档

- README.md 全面更新
- API 文档完善
- 开发者指南更新
- CI/CD 配置完善

---

## [v3.1.0] "Moonlight" 月光 - 2026-04-01

### 新增功能

#### Phase 1: 插件系统
- **XiYuanPlugin** - 插件基类
  - 生命周期管理 (init/enable/disable/destroy)
  - 插件元数据 (name, version, author, description)
  - 事件回调机制
- **XiYuanPluginSandbox** - 安全沙箱隔离
  - API 白名单控制
  - 资源限制 (CPU/内存/网络)
  - 权限管理
- **XiYuanPluginManager** - 插件管理器
  - 插件注册与发现
  - 依赖解析
  - 热插拔支持

**支持插件类型**: filter, auth, storage, ui, protocol

#### Phase 2: 主题编辑器
- **XiYuanTheme** - 主题数据模型
  - 颜色方案 (primary, secondary, accent, background, text)
  - 字体配置 (family, size, weight)
  - 边框样式 (style, radius, shadow)
  - 动画配置 (duration, easing)
- **XiYuanThemeEditor** - 可视化主题编辑器
  - 实时预览
  - 预设主题 (Ocean, Moonlight, Forest, Desert)
  - TOML 导入导出

#### Phase 3: 搜索增强
- **XiYuanSearchParser** - 高级搜索语法解析器
  - AND/OR/NOT 布尔运算
  - 分组查询 `()`
  - 字段限定 (from:, subject:, to:, date:)
  - 范围查询 (date:2024-01..2024-12)
- **XiYuanSearchIndex** - 全文搜索索引
  - FTS5 支持
  - 多字段索引
  - 增量索引
- **XiYuanSearchEngine** - 搜索引擎
  - 搜索建议
  - 高亮匹配
  - 搜索历史

#### Phase 4: 模板系统
- **XiYuanTemplate** - 模板数据模型
  - 变量支持
  - 助手函数
  - 条件渲染
  - 循环迭代
- **XiYuanTemplateEngine** - 模板渲染引擎
  - 自定义分隔符
  - 沙箱执行
  - 缓存机制

#### Phase 5: 拼写检查
- **XiYuanDictionary** - 多语言词典
  - en_US, zh_CN, ja_JP, ko_KR
  - 扩展词库支持
- **XiYuanSpellChecker** - 拼写检查器
  - NORMAL/STRICT/RELAXED 三种模式
  - 缩写词、数字词、连字符词支持
  - 建议纠错

#### Phase 6: 测试框架
- **XiYuanTest** - Lua 5.5 原生测试框架
  - 421+ 单元测试
  - 支持套件、测试用例
  - 丰富断言 (assert_eq, assert_nil, assert_type 等)
  - Mock 框架支持

#### Phase 7: 插件市场
- **XiYuanPluginMarket** - 插件市场核心
- **XiYuanPluginStore** - 商店 UI
- **XiYuanPluginRegistry** - 本地插件注册表

#### Phase 9: 跨平台支持
- **XiYuanPlatform** - 跨平台抽象层
- **XiYuanPlatformLinux** - Linux 平台实现
- **XiYuanPlatformWindows** - Windows 平台实现
- **XiYuanPlatformMacOS** - macOS 平台实现

#### Phase 10: API 接口与协议
- **XiYuanIMAP** - IMAP4rev1 协议客户端
- **XiYuanSMTP** - SMTP 协议客户端
- **XiYuanPOP3** - POP3 协议客户端
- **XiYuanOAuth** - OAuth 2.0 认证模块
- **XiYuanNetClient** - 通用网络客户端

#### Phase 11: 高级安全功能
- **XiYuanE2EE** - 端到端加密支持
- **XiYuanPGP** - PGP/GPG 集成
- **XiYuanKeyManager** - 密钥管理器

### 测试统计

| 模块 | 测试数 |
|------|--------|
| 核心模块 | 126 |
| 扩展模块 | 295 |
| UI 组件 | 127+ |
| 插件市场 | 33 |
| 跨平台 | 30+ |
| 协议 | 30+ |
| 安全 | 30+ |
| **总计** | **540+** |

---

## [v3.0.0] "Ocean" 海洋 - 2026-03-01

### 重大变更

- 全新模块化架构 (7 层设计)
- Lua 5.4+ 支持
- 异步 I/O 支持
- 性能大幅提升

### 初始功能

1. **协议层**
   - IMAP4rev1 完整实现 (IDLE, SEARCH, FETCH, LIST, CREATE, DELETE 等)
   - SMTP 发送支持 (PLAIN, LOGIN, CRAM-MD5, XOAUTH2)
   - POP3 协议支持
   - MIME 邮件解析与构建

2. **存储层**
   - SQLite 数据库抽象层
   - FTS5 全文搜索索引
   - LRU/LFU/FIFO/TTL 缓存系统
   - Maildir/Maildir++ 格式支持

3. **加密层**
   - OpenPGP 实现 (加密、解密、签名、验证)
   - 端到端加密会话管理
   - 密钥生成、导入、导出
   - Base64/32/16 编解码

4. **服务层**
   - 账户管理 (多账户支持)
   - 邮件同步 (增量/全量/Delta 同步)
   - 邮件搜索
   - 邮件过滤
   - 线程视图
   - 联系人管理 (vCard)

5. **界面层**
   - 原生桌面 GUI (GTK/Qt/Cocoa/Win32)
   - 终端 TUI
   - 主题系统
   - 邮件编辑器
   - 通知系统

6. **C 扩展**
   - xiyuan_json - JSON 解析
   - xiyuan_socket - Socket 封装
   - xiyuan_hash - 哈希算法
   - xiyuan_tls - TLS/SSL

### 修复问题

- 从 V1/V2 版本继承的问题已全部解决
- 新架构避免路径冗余和文件名冗余
- 目录嵌套限制在 3 层以内

---

## 版本说明

### 版本号格式

`主版本.次版本.修订版本`

- **主版本**: 不兼容的 API 变更
- **次版本**: 向后兼容的功能新增
- **修订版本**: 向后兼容的问题修复

### 版本代号

| 代号 | 含义 | 版本 |
|------|------|------|
| Ocean | 海洋 - 基础奠定 | v3.0 |
| Moonlight | 月光 - 功能完善 | v3.1 |
| Stellar | 星辰 - 全面优化 | v3.2 |
| Tide | 潮汐 - 架构优化 | v3.3 |
| Coral | 珊瑚 - Rust 宿主 | v3.4 |
| Pearl | 珍珠 - 归流 | v3.5 |

### 术语表

| 术语 | 说明 |
|------|------|
| XiYuan | 汐源，项目名称 |
| Pearl | 珍珠，当前版本代号 |
| Phase | 开发阶段 |
| BatchOp | 批量操作 |
| E2EE | 端到端加密 |
| PGP | 良好隐私加密 |
| TLS | 传输层安全 |
| IMAP | 互联网消息访问协议 |
| SMTP | 简单邮件传输协议 |
| POP3 | 邮局协议第3版 |

---

## 版本代号说明

XiYuan Mailbox 采用天象命名约定，每个版本代号代表不同的开发主题：

- **Ocean (v3.0)**: 海洋，基础奠定 - 构建核心邮件功能
- **Moonlight (v3.1)**: 月光，功能完善 - 丰富用户体验
- **Stellar (v3.2)**: 星辰，全面优化 - 性能与稳定性
- **Tide (v3.3)**: 潮汐，架构优化 - 跨平台增强与网络接入
- **Coral (v3.4)**: 珊瑚，Rust 宿主 - Rust 替代 C 扩展，Flutter 桥接
- **Pearl (v3.5)**: 珍珠，归流 - Lua 逻辑层完全移除，纯 Rust 双层架构

# MOC - 汐源邮箱 V3.5.3 "Pearl"

> 最后核对：2026-12-12（依据：`docs/DOC_INVENTORY.md` §3、`git ls-files`、仓库源码）
> 规模与版本正本：[README.md](../README.md)；架构正本：[docs/ARCHITECTURE.md](../docs/ARCHITECTURE.md)

> Map of Content — 全局导航索引

## 当前规模

| 项 | 值 |
|----|----|
| Rust 源文件 | 107（`rust/src/`，含 `frb_generated.rs`） |
| Rust 子模块目录 | 23（`rust/src/`） |
| Flutter 源文件 | 76（`flutter/lib/`） |
| Rust 测试 | 243（235 单元 + 8 集成） |
| Flutter 测试文件 | 8（`flutter/test/`） |
| 工具链 | Rust 1.100.1 |

## 双层数据流

```
Flutter UI (Dart)  ── flutter_rust_bridge ──►  Rust 宿主
     │                    │
     │ 直通轨             │
     ├─ apiStorage*       ├─ apiFetchInbox
     ├─ apiStorageSearch  ├─ apiSendMail (SMTP)
     ├─ apiToggleStar     ├─ apiPluginInspect
     └─ apiCanvas*        └─ apiEventStream
                               │
     ◄──── 推模式事件流 ──── Rust EventBus ◄──┘
```

- **直通轨**: Flutter → FRB → Rust redb/tantivy — 邮件 CRUD、搜索、星标
- **业务轨**: Flutter → FRB → Rust 协议层 — SMTP 发送、账户配置、插件
- **事件流**: Rust EventBus → apiEventStream() → Dart Stream — 零轮询推送

## Flutter 前端

- [[main]] — 应用入口、启动流程、生命周期管理
- [[app]] — MaterialApp 根组件、响应式导航壳 (NavigationRail / BottomNav)
- [[MailService]] — 邮件状态管理 (ChangeNotifier, 直通轨 + 业务轨)
- [[EventStream]] — Rust EventBus → Dart Stream 推模式适配器
- [[bridge-api]] — FRB 自动生成的 Dart ↔ Rust API（`bridge/api.dart` 69 个入口 + `bridge/api/` 19 个域文件 94 个，合计 163 个 `api_*` 绑定；对应 Rust 侧 170 个 `pub fn api_*` 减去 7 个 `frb(ignore)`）
- [[design-tokens]] — 三层令牌架构 (AppColors → Semantic → Component)
- [[AppLocalizations]] — 11 种语言国际化（Dart 硬编码 `AppLocalizations`，仓库内无 .arb 文件）
- [[PluginStoreService]] — 插件商店状态管理
- [[ThemeNotifier]] — 深色/浅色模式切换
- [[LocaleNotifier]] — 语言切换 + SharedPreferences 持久化
- [[NotificationService]] — 系统通知
- [[MailList]] — 邮件列表组件
- [[PixelCanvas]] — 像素画板 (双缓冲 + GPU 零拷贝)
- [[Breakpoints]] — 响应式断点 (mobile/tablet/desktop)

### 页面

- `flutter/lib/pages/` — 7 个顶层页面（inbox、compose、mail_detail、contacts、e2ee_keys、account_config、settings）
- `flutter/lib/pages/mail_detail/widgets/` — 邮件详情子组件（8 个）
- `flutter/lib/pages/plugins/` — 插件市场页面（12 个：发现 / 已安装 / 更新 / 详情 + 对话框 + 组件）
- `flutter/lib/pages/settings/` — 设置子页（3 个：AI 配置 / 语言选择 / 设置分组）

### 服务与工具

- `flutter/lib/services/` — 状态管理（9 个）
- `flutter/lib/services/sentinel_service.dart` — 安全哨兵状态管理
- `flutter/lib/services/account_service.dart` — 账户状态管理
- `flutter/lib/utils/formatters.dart` — 文本与日期格式化
- `flutter/lib/utils/html_sanitizer.dart` — HTML 净化（邮件正文渲染前）
- `flutter/lib/widgets/sentinel_banner.dart` — 安全哨兵提示条

## 架构

- [[三层架构]] — Flutter UI / FRB 桥接层 / Rust 宿主（Lua 已移除，参见 [[Lua stub 清理]]）
- [[依赖关系图]] — 模块间 crate:: 依赖
- [[I-O 隔离策略]] — spawn_blocking 阻塞线程池
- [[全局状态模式]] — OnceLock + RwLock 单例

## 协议层

- [[protocol]] — IMAP/SMTP/POP3 会话池
- [[IMAP]] — 邮件获取、搜索、标记
- [[ImapMail]] — IMAP 邮件数据结构 + AttachmentInfo
- [[SMTP]] — lettre 邮件发送
- [[POP3]] — 带缓冲的 TLS 行读取
- [[OAuth2]] — token 自动刷新
- [[AccountConfig]] — 账户配置结构
- [[SessionPool]] — extract→spawn_blocking→restore 模式

## 邮件处理

- [[mail]] — 邮件数据模型
- [[MailMessage]] — 核心邮件结构
- [[MailPart]] — 递归 MIME 部件树
- [[mail-parse]] — 纯 Rust MIME 解析器
- [[mail-helpers]] — 地址解析、正文提取、回复转发

## MIME 编解码

- [[mime]] — MIME 底层工具
- [[mime-parse]] — Content-Type 解码、header word 解码
- [[mime-build]] — MIME 消息构建
- [[mime-encode]] — Base64 / QP 编解码

## 安全

- [[crypto]] — 密钥管理 (KeyStore)
- [[e2ee]] — 端到端加密会话
- [[vault]] — AES-256-GCM 加密保险库
- `rust/src/pgp.rs` — OpenPGP 引擎
- `rust/src/sentinel.rs` — 安全哨兵（登录失败锁定 + 发送限流，见 [ADR-0014](../docs/adr/0014-sentinel-security.md)）

## 存储

- [[storage]] — redb + tantivy 搜索引擎
- [[Store]] — Write Actor 写串行化
- [[Searcher]] — tantivy 全文检索
- [[maildir]] — Maildir 格式读写
- [[mbox]] — MBOX 格式解析

## 功能模块

- [[spell]] — 拼写检查 (Levenshtein)
- [[rule]] — 规则引擎 (条件匹配 + 动作执行)
- [[offline]] — 离线操作队列
- [[cleanup]] — 存储清理向导
- [[import]] — CSV/VCF/ICS 导入
- [[export]] — EML/MBOX/JSON/CSV 导出
- [[webdav]] — WebDAV 云同步
- [[feed]] — 插件订阅源
- [[ai]] — Ollama/OpenAI 集成
- [[wasm]] — WebAssembly 插件运行时
- [[plugin_loader]] — WASM 插件加载器 + 安全沙箱
- [[manifest]] — 插件元数据解析 + 域名校验 + 风险评估
- [[canvas]] — 双缓冲像素画板 + 零拷贝 FFI
- [[rule-engine]] — 规则 CRUD + 执行引擎
- [[rule-matcher]] — 条件评估器（19 种操作符）
- `rust/src/plugin_registry.rs` — 插件仓库（GitHub Release 发现 / 安装 / 更新检测）
- `rust/src/template/` — Mustache-like 模板引擎
- `rust/src/bayes.rs` — 贝叶斯垃圾邮件过滤

## 基础设施

- [[platform]] — 跨平台抽象 (fs/path/dirs/system)
- [[config]] — TOML 配置管理
- [[log]] — 日志系统
- [[encoding]] — Base64/Hex 编码工具
- [[tls]] — RustCrypto TLS
- [[socket]] — TCP 套接字
- [[api]] — Flutter ↔ Rust API 层 (flutter_rust_bridge，按域拆分为 20 个文件)
- [[event_bus]] — tokio broadcast 多消费者事件广播
- [[buffer]] — 动态字符串/字节缓冲区
- [[lru_cache]] — 邮件解析结果 LRU 缓存
- `rust/src/net/` — 统一 HTTP 封装（reqwest blocking，60s 默认超时）
- `rust/src/paths.rs` — 数据目录 / 插件目录解析
- `rust/src/hash.rs` — 哈希工具
- `rust/src/string.rs` — 字符串工具
- `rust/src/watchdog.rs` — 健康监控看门狗

## 历史（已移除）

Lua 逻辑层在 v3.5.1–v3.5.2 迁移期间移除（见 [CHANGELOG.md](../CHANGELOG.md)）：

- [[lua_host]] — Lua VM 宿主
- [[event_lua]] — EventBus Lua 绑定
- [[vm_pool]] — Lua VM 池

仓库中已不存在对应源文件的旧笔记（保留为历史参考）：

- [[plugin_sandbox]] — 早期「插件沙箱模式（白名单 API）」；`rust/src/plugin_sandbox.rs` 不存在，现行沙箱在 `rust/src/wasm/`（见 [[wasm]]）
- [[Lua stub 清理]] — Lua → Rust / Flutter 迁移收尾记录
- [[Lua 绑定模型]] — Rust → Lua 绑定模型（已废弃，见该笔记横幅）

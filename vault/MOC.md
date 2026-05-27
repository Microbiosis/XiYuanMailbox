# MOC - 汐源邮箱 V3.5.2

> Map of Content — 全局导航索引

## 三层数据流

```
Flutter UI (Dart)  ── flutter_rust_bridge ──►  Rust 宿主  ── mlua ──►  Lua 垫片
     │                    │                        │
     │ 直通轨             │ Lua 轨                  │
     ├─ apiStorage*       ├─ apiFetchInbox          │
     ├─ apiStorageSearch  ├─ apiSendMail ──────────►│ ext.mail_send (SMTP)
     ├─ apiToggleStar     ├─ apiPluginInspect       │
     └─ apiCanvas*        └─ apiEventStream         │
                                                    │
     ◄──── 推模式事件流 ──── Rust EventBus ◄────────┘
```

- **直通轨** (免 Lua): Flutter → FRB → Rust redb/tantivy — 邮件 CRUD、搜索、星标
- **Lua 轨**: Flutter → FRB → VmPool → ext.mail — SMTP 发送、账户配置、插件
- **事件流**: Rust EventBus → apiEventStream() → Dart Stream — 零轮询推送

## Flutter 前端

- [[main]] — 应用入口、启动流程、生命周期管理
- [[app]] — MaterialApp 根组件、响应式导航壳 (NavigationRail / BottomNav)
- [[MailService]] — 邮件状态管理 (ChangeNotifier, 直通轨 + Lua 轨)
- [[EventStream]] — Rust EventBus → Dart Stream 推模式适配器
- [[bridge-api]] — FRB 自动生成的 Dart ↔ Rust API (30+ 函数)
- [[design-tokens]] — 三层令牌架构 (AppColors → Semantic → Component)
- [[AppLocalizations]] — 11 种语言国际化
- [[PluginStoreService]] — 插件商店状态管理
- [[ThemeNotifier]] — 深色/浅色模式切换
- [[LocaleNotifier]] — 语言切换 + SharedPreferences 持久化
- [[NotificationService]] — 系统通知
- [[MailList]] — 邮件列表组件
- [[PixelCanvas]] — 像素画板 (双缓冲 + GPU 零拷贝)
- [[Breakpoints]] — 响应式断点 (mobile/tablet/desktop)

## 架构

- [[三层架构]] — Rust 宿主 / Lua 逻辑 / Flutter UI
- [[依赖关系图]] — 模块间 crate:: 依赖
- [[Lua 绑定模型]] — ext.* / require("ext.*") 双入口
- [[I/O 隔离策略]] — spawn_blocking 阻塞线程池
- [[全局状态模式]] — OnceLock + RwLock 单例
- [[Lua stub 清理]] — 26 个已删除 Lua 桥接文件记录
- [[lua_host]] — Lua 宿主单例（纯配置，操作借 VmPool 瞬态 VM）
- [[vm_pool]] — Lua VM 预热池（crossbeam channel 多消费者）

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
- [[mail/parse]] — 纯 Rust MIME 解析器
- [[mail/helpers]] — 地址解析、正文提取、回复转发

## MIME 编解码

- [[mime]] — MIME 底层工具
- [[mime/parse]] — Content-Type 解码、header word 解码
- [[mime/build]] — MIME 消息构建
- [[mime/encode]] — Base64 / QP 编解码

## 安全

- [[crypto]] — 密钥管理 (KeyStore)
- [[e2ee]] — 端到端加密会话
- [[vault]] — AES-256-GCM 加密保险库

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
- [[plugin_loader]] — Lua 插件加载器 + 安全沙箱
- [[manifest]] — 插件元数据解析 + 域名校验 + 风险评估
- [[plugin_sandbox]] — _ENV 沙箱模式（白名单 API）
- [[canvas]] — 双缓冲像素画板 + 零拷贝 FFI
- [[rule/engine]] — 规则 CRUD + 执行引擎
- [[rule/matcher]] — 条件评估器（18 种操作符）

## 基础设施

- [[platform]] — 跨平台抽象 (fs/path/dirs/system)
- [[config]] — TOML 配置管理
- [[log]] — 日志系统
- [[encoding]] — Base64/Hex 编码工具
- [[tls]] — RustCrypto TLS
- [[socket]] — TCP 套接字
- [[api]] — Flutter ↔ Rust API 层 (flutter_rust_bridge)
- [[event_bus]] — tokio broadcast 多消费者事件广播
- [[event_lua]] — EventBus ↔ Lua 双向桥接
- [[watchdog]] — Lua VM 心跳监控
- [[buffer]] — 动态字符串/字节缓冲区
- [[lru_cache]] — 邮件解析结果 LRU 缓存

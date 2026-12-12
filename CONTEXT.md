# CONTEXT — XiYuan Mailbox 领域术语表

> 最后核对：2026-12-12（依据：仓库源码；文档状态见 [docs/DOC_INVENTORY.md](./docs/DOC_INVENTORY.md)）

## 核心实体

| 术语 | 英文 | 定义 |
|---|---|---|
| **邮件** | Mail | 一封电子邮件：发件人、收件人、抄送、主题、正文、附件、星标、已读状态、标签 |
| **收件箱** | Inbox | 收到的邮件列表，支持分页 |
| **发件箱** | Outbox / Sent | 已发送的邮件列表（后端已定义，前端待实现） |
| **邮件夹** | Folder | IMAP 服务器端的物理邮件分类容器：收件箱、发件箱、垃圾邮件、自定义文件夹 |
| **智能文件夹** | Smart Folder | 客户端通过搜索条件创建的虚拟分类：全部邮件、未读、已加星标、已标记、含附件、近7天等。不对应服务器端文件夹 |
| **邮件账户** | Mail Account | 用户配置的 IMAP/SMTP 邮件服务连接 |
| **同步账户** | Sync Account | WebDAV 服务器的登录凭据，用于多端配置同步 |
| **AI 后端** | AI Backend | AI 服务的连接配置：Ollama 本地地址或 OpenAI 兼容 API 端点 + API Key |

## 核心功能

| 术语 | 英文 | 定义 | 状态 |
|---|---|---|---|
| **收件** | Receive | 通过 IMAP 拉取邮件，支持 IDLE 推送（新邮件实时通知） | ✅ |
| **IDLE 推送** | IMAP IDLE | 后台独立 IMAP 长连接，RFC 2177 合规，服务器有新邮件时实时推送 `MailReceived` 事件 | ✅ |
| **发件** | Send | 通过 SMTP 发送邮件 | ✅ |
| **写邮件** | Compose | 撰写并发送新邮件 | ✅ |
| **联系人** | Contact | 发件人/收件人的地址簿，存储姓名和邮箱 | ⚠️ 基础实现 |
| **标签** | Tag | 用户自定义的邮件分类标记，可多个标签同时附加 | ⚠️ 基础实现 |
| **搜索** | Search | 全文搜索邮件正文 + 高级查询语法（`from:`、`subject:`、`has_attachment:`、`before:` 等），底层使用 tantivy 全文检索 | ✅ |
| **HTML 渲染** | HTML Rendering | 邮件详情页用 `HtmlWidget` 安全渲染 HTML 正文（`body_html`），纯文本正文（`body_text`）用于 AI/回复/转发 | ✅ |
| **模板引擎** | Template Engine | Mustache-like 模板系统：`{{var}}` 变量、`{{#if}}` 条件、`{{#each}}` 迭代、`{{{raw}}}` 原始 HTML、`{{>partial}}` 局部模板、`{{!-- --}}` 注释 | ✅ |
| **星标** | Star | 标记重要邮件 | ✅ |
| **已读** | Read | 标记邮件已读/未读 | ✅ |

## 扩展系统

| 术语 | 英文 | 定义 |
|---|---|---|
| **内置模块** | Built-in Module | 编译期嵌入二进制的核心 Rust 模块（`rust/src/`），提供邮件、AI、事件等基础能力，拥有完整权限 |
| **插件** | Plugin | 第三方 WASM 模块，从 `plugins/` 目录或 GitHub Release 订阅源动态加载，通过 manifest 声明权限，在 WASM 沙箱中运行 |
| **清单** | Manifest | 插件元数据：名称、ID（反转域名）、版本、权限列表、功能键声明 |
| **功能键** | Action | 插件在 UI 上注册的自定义按钮，通过 `[[actions]]` 在清单中声明 `id`/`label`/`icon`/`location`/`func`/`confirm`/`shortcut`，用户点击时调用 WASM 函数 |
| **订阅源** | Plugin Repo | 用户自行添加的 GitHub 仓库（owner/name），通过 GitHub Releases API 发现可用插件，下载 .wasm 资产安装 |
| **沙箱** | Sandbox | WASM 线性内存隔离 + 权限白名单 + Fuel 计量 + Epoch 中断 + 主机操作累计超时，仅供第三方插件使用 |
| **审查** | Inspect | 插件安装前的静态分析：语法扫描 + Manifest 权限解析，返回风险评级，不执行任何代码 |
| **安装** | Install | 用户授权后执行：将插件加载到 WASM 运行时，在沙箱中运行 |

## 基础设施

| 术语 | 英文 | 定义 |
|---|---|---|
| **密钥金库** | Vault | BYOK 加密存储：用户 API Key 经主密码派生密钥加密后持久化。加密方案见 [ADR-0002](./docs/adr/0002-hmac-stream-cipher-vault.md) |
| **多端同步** | WebDAV Sync | 通过用户自选的 WebDAV 服务器同步配置和插件 |
| **看门狗** | Watchdog | 插件执行超时监控，超时后强制终止 |
| **贝叶斯过滤** | Bayes | 基于朴素贝叶斯的垃圾邮件检测 |
| **事件总线** | EventBus | 跨模块发布/订阅事件系统 |
| **WASM 运行时** | Wasm Runtime | wasmtime 插件运行时，管理 WASM 模块加载、权限沙箱（`check_permission`）、燃料计量、Epoch 中断、宿主函数注入（5 组 10 个函数） |
| **事件** | Event | 系统状态变化的通知。支持以下类型： |

### 事件类型

| 事件 | 英文 | 触发条件 |
|---|---|---|
| **全量重同步** | FullResync | 事件队列溢出，要求客户端全量刷新 |
| **邮件已收** | MailReceived | 新邮件到达 |
| **邮件已删** | MailDeleted | 邮件被删除 |
| **邮件已更新** | MailUpdated | 邮件属性变更（已读/星标） |
| **邮件已发送** | MailSent | 邮件发送成功 |
| **文件夹同步中** | FolderSyncStarted | 开始同步某个文件夹 |
| **文件夹同步完成** | FolderSyncComplete | 文件夹同步完成 |
| **账户状态变更** | AccountStateChanged | 账户连接/断开 |
| **系统关闭** | SystemShutdown | 应用退出前的清理通知 |
| **心跳** | HealthPing | 看门狗健康检查 |
| **密钥已生成** | KeyGenerated | PGP 密钥对生成完成 |
| **密钥已导入** | KeyImported | PGP 公钥导入完成 |
| **邮件已加密** | MailEncrypted | 邮件加密完成 |
| **邮件已解密** | MailDecrypted | 邮件解密完成（含签名验证结果） |
| **离线操作已重放** | OfflineOpReplayed | 离线队列中的操作在网络恢复后重放 |
| **哨兵已锁定** | SentinelBlocked | 安全哨兵触发锁定（见 ADR-0014） |
| **哨兵活动已报告** | SentinelActivityReported | 安全哨兵记录了一次活动 |
| **写线程** | Write Actor | 单一 redb 写线程，消息通道排队写入 |
| **画布** | Canvas | 像素级渲染画布，通过 flutter_rust_bridge 暴露（`rust/src/api/canvas.rs`），Flutter 侧读取前端缓冲区 |
| **安全哨兵** | Sentinel | 失败尝试计数锁定 + 发送速率限制；Fail Open、目标 SHA-256 哈希落盘、动作池隔离、原子预留限流。设计见 [ADR-0014](./docs/adr/0014-sentinel-security.md) |
| **本地 AI** | Ollama | 接入本地 Ollama 服务，离线运行，数据不外传 |
| **云端 AI** | OpenAI / Cloud AI | 接入 OpenAI 兼容 API，需在 Vault 中存储 API Key |
| **端到端加密** | E2EE | 邮件端到端加密：支持 PGP、密码加密、密钥交换。模块已实现，待接入邮件收发流程 |
| **OpenPGP** | PGP | OpenPGP 标准实现：密钥生成、加密/解密、签名/验证、导入/导出。E2EE 的底层加密方案 |
| **离线支持** | Offline Support | 网络中断时将邮件操作（发送/移动/删除）暂存到本地队列，网络恢复后自动同步。Rust 实现：离线队列管理器 + LRU 内存缓存 |

## 架构分层

| 层级 | 英文 | 定义 |
|---|---|---|
| **前端** | Flutter App | Dart/Flutter 桌面 UI，通过 flutter_rust_bridge 调用核心 |
| **核心** | xiyuan-core | Rust 库 crate：redb + tantivy、WASM 插件引擎、网络、加密——所有业务逻辑 |
| **二进制** | xiyuan | 独立可执行文件：嵌入核心 + Flutter UI，单文件分发 |

## 设计系统

| 术语 | 英文 | 定义 |
|---|---|---|
| **主题** | Theme | 预定义的配色方案和排版设置。`themes/` 6 套（deep-ocean、moonlight、ocean、starry-purple-night、stellar、tide），`config/themes/` 另有 9 套 |
| **设计令牌** | Design Tokens | 三层令牌架构：原始值 → 语义映射 → 组件绑定 |
| **原始令牌** | Primitive / AppColors | 基础色板、间距、字体尺寸的纯值定义，无语义含义 |
| **语义令牌** | Semantic Tokens | 将原始令牌映射为功能含义：`primary`、`background`、`surface`、`text`、`error`、`success` |
| **组件令牌** | Component Tokens | 将语义令牌绑定到具体 UI 组件：按钮颜色、输入框边框、卡片阴影等 |
| **主题编辑器** | Theme Editor | 运行时调整主题色值并实时预览的工具，输出 TOML 主题文件 |

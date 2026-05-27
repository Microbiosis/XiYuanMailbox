# MOC - 汐源邮箱 V3.5.2

> Map of Content — 全局导航索引

## 架构

- [[三层架构]] — Rust 宿主 / Lua 逻辑 / Flutter UI
- [[依赖关系图]] — 模块间 crate:: 依赖
- [[Lua 绑定模型]] — ext.* / require("ext.bindings.*") 双入口
- [[I/O 隔离策略]] — spawn_blocking 阻塞线程池
- [[全局状态模式]] — OnceLock + RwLock 单例
- [[依赖暗坑与升级盲区]] — Layer 0 黄金特区 vs Layer 3→4 脆弱生命线

## 协议层

- [[protocol]] — IMAP/SMTP/POP3 会话池
- [[IMAP]] — 邮件获取、搜索、标记
- [[SMTP]] — lettre 邮件发送
- [[POP3]] — 带缓冲的 TLS 行读取
- [[OAuth2]] — token 自动刷新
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

## 基础设施

- [[platform]] — 跨平台抽象 (fs/path/dirs/system)
- [[config]] — TOML 配置管理
- [[log]] — 日志系统
- [[encoding]] — Base64/Hex 编码工具
- [[tls]] — RustCrypto TLS
- [[socket]] — TCP 套接字

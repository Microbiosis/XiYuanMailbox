# bridge-api

> flutter_rust_bridge 自动生成的 Dart ↔ Rust 类型安全 API

## 文件

`flutter/lib/bridge/api.dart` (FRB 自动生成)

## API 函数

### 初始化

| 函数 | 说明 |
|------|------|
| apiInit() | 初始化后端 |
| apiInitWithRoot(rootPath) | 初始化 + 设置数据根路径 |
| apiDataRoot() | 获取数据根路径 |
| apiSetActiveAccount(accountJson) | 设置活跃账户 |
| apiHealthCheck() | 健康检查 |

### 邮件 CRUD (Lua 轨)

| 函数 | 说明 |
|------|------|
| apiFetchInbox(folder, limit, offset) | 获取收件箱 |
| apiFetchMail(mailId) | 获取单封邮件 |
| apiSendMail(to, subject, body, cc?) | 发送邮件 (走 Lua 轨) |
| apiDeleteMail(mailId) | 删除邮件 |
| apiSearchMails(query) | 搜索邮件 |
| apiToggleStar(mailId) | 切换星标 |
| apiToggleRead(mailId) | 切换已读 |
| apiDownloadAttachment(mailId, filename) | 下载附件 |
| apiAccountInfo() | 获取账户信息 |

### 存储直通轨 (免 Lua 中转)

| 函数 | 说明 |
|------|------|
| apiStorageInit() | 初始化存储引擎 |
| apiStorageFetchInbox(folder, limit, offset) | 获取收件箱 |
| apiStorageFetchMail(mailId) | 获取单封邮件 |
| apiStorageSearch(text?, folder?, isRead?, ...) | 多条件搜索 |
| apiStorageSearchQuery(query) | IMAP 风格查询 |
| apiStorageToggleRead(mailId) | 切换已读 |
| apiStorageToggleStar(mailId) | 切换星标 |
| apiStorageDelete(mailId) | 删除邮件 |

### 联系人

| 函数 | 说明 |
|------|------|
| apiFetchContacts() | 获取联系人列表 |
| apiAddContact(name, email, phone?, groupName?) | 添加联系人 |
| apiUpdateContact(id, name?, email?, ...) | 更新联系人 |
| apiDeleteContact(id) | 删除联系人 |

### 事件

| 函数 | 说明 |
|------|------|
| apiEventStream() | 推模式事件流 (Stream<Uint8List>) |
| apiEventPoll() | 拉模式事件轮询 |
| apiEventPublish(eventType, payloadJson) | 发布事件 |

### 插件

| 函数 | 说明 |
|------|------|
| apiPluginInspect(sourceCode) | 审查插件源码 |
| apiPluginInstall(sourceCode) | 安装插件 |

### Canvas

| 函数 | 说明 |
|------|------|
| apiCanvasCreate(name, width, height) | 创建画板 |
| apiCanvasDestroy(name) | 销毁画板 |
| apiCanvasFlush(name) | 刷新画板 |

## 数据类型

| 类型 | 说明 |
|------|------|
| MailInfo | 邮件信息 (id, from, to, subject, body, date, isRead, isStarred, tags, attachments) |
| AttachmentInfo | 附件 (filename, mimeType, size, contentId, content) |
| AccountInfo | 账户 (name, email, provider, connected) |
| ContactInfo | 联系人 (id, name, email, phone, groupName) |
| SearchResult | 搜索结果 (mails, total) |
| SendResult | 发送结果 (success, message) |
| PluginInspectResult | 插件审查 (name, id, permissions, riskLevel, passed, error) |

## 关联

- [[MailService]] — 使用 apiStorage* 直通轨
- [[EventStream]] — 使用 apiEventStream()
- [[PluginStoreService]] — 使用 apiPlugin*

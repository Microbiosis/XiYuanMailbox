# 汐源邮箱 API 文档

> 版本：2.0.0 | 生成时间：2025-01-01

---

## 模块索引

### 核心引擎层 (src/xiyuan/)

| 模块 | 说明 |
|------|------|
| [`xiyuan`](./xiyuan.md) | 主入口模块 |
| [`xiyuan.utils`](./xiyuan_utils.md) | 工具集 |
| [`xiyuan.config`](./xiyuan_config.md) | 配置管理 |
| [`xiyuan.log`](./xiyuan_log.md) | 日志系统 |
| [`xiyuan.event`](./xiyuan_event.md) | 事件总线 |
| [`xiyuan.error`](./xiyuan_error.md) | 错误处理 |
| [`xiyuan.thread`](./xiyuan_thread.md) | 线程管理 |
| [`xiyuan.mime`](./xiyuan_mime.md) | MIME 处理 |
| [`xiyuan.crypto`](./xiyuan_crypto.md) | 加密模块 |
| [`xiyuan.net`](./xiyuan_net.md) | 网络工具 |

### 协议服务层 (src/protocol/)

| 模块 | 说明 |
|------|------|
| [`xiyuan.imap`](./xiyuan_imap.md) | IMAP 协议 |
| [`xiyuan.smtp`](./xiyuan_smtp.md) | SMTP 协议 |
| [`xiyuan.pop3`](./xiyuan_pop3.md) | POP3 协议 |
| [`xiyuan.oauth`](./xiyuan_oauth.md) | OAuth 认证 |

### 数据存储层 (src/storage/)

| 模块 | 说明 |
|------|------|
| [`xiyuan.maildir`](./xiyuan_maildir.md) | Maildir 存储 |
| [`xiyuan.cache`](./xiyuan_cache.md) | 缓存管理 |
| [`xiyuan.index`](./xiyuan_index.md) | 索引管理 |
| [`xiyuan.db`](./xiyuan_db.md) | 数据库 |

### 业务逻辑层 (src/service/)

| 模块 | 说明 |
|------|------|
| [`xiyuan.account`](./xiyuan_account.md) | 账户服务 |
| [`xiyuan.mailbox`](./xiyuan_mailbox.md) | 邮箱服务 |
| [`xiyuan.contact`](./xiyuan_contact.md) | 联系人服务 |
| [`xiyuan.sync`](./xiyuan_sync.md) | 同步服务 |
| [`xiyuan.search`](./xiyuan_search.md) | 搜索服务 |
| [`xiyuan.security`](./xiyuan_security.md) | 安全服务 |

### 界面层 (src/tui/ & src/desktop/)

| 模块 | 说明 |
|------|------|
| [`xiyuan.tui`](./xiyuan_tui.md) | 终端界面 |
| [`xiyuan.tui.component`](./xiyuan_tui_component.md) | TUI 组件 |
| [`xiyuan.tui.panel`](./xiyuan_tui_panel.md) | TUI 面板 |
| [`xiyuan.desktop`](./xiyuan_desktop.md) | 桌面界面 |
| [`xiyuan.desktop.layout`](./xiyuan_desktop_layout.md) | 布局组件 |
| [`xiyuan.desktop.widget`](./xiyuan_desktop_widget.md) | 桌面组件 |

### C/C++ 扩展层 (ext/)

| 模块 | 说明 |
|------|------|
| [`xiyuan_socket`](./xiyuan_socket.md) | 网络扩展 |
| [`xiyuan_json`](./xiyuan_json.md) | JSON 扩展 |
| [`xiyuan_regex`](./xiyuan_regex.md) | 正则扩展 |
| [`xiyuan_fs`](./xiyuan_fs.md) | 文件系统扩展 |
| [`xiyuan_tls`](./xiyuan_tls.md) | TLS 扩展 |

---

## 命名规范

所有汐源邮箱模块统一使用 `xiyuan_` 前缀：

| 类型 | 示例 |
|------|------|
| 模块名 | `xiyuan_event`, `xiyuan_config` |
| 类名 | `XiyuanEmitter`, `XiyuanWindow` |
| 函数名 | `xiyuan_event.emit()`, `xiyuan_config.load()` |
| 常量名 | `XIYUAN_ERR_OK`, `XIYUAN_LOG_INFO` |
| 配置项 | `app.name`, `ui.theme` |

## 错误码

| 分类 | 范围 | 说明 |
|------|------|------|
| SYS | 1000-1999 | 系统错误 |
| NET | 2000-2999 | 网络错误 |
| PROT | 3000-3999 | 协议错误 |
| STO | 4000-4999 | 存储错误 |
| AUTH | 5000-5999 | 认证错误 |
| CFG | 6000-6999 | 配置错误 |
| VAL | 7000-7999 | 验证错误 |
| USR | 8000-8999 | 用户错误 |
| INT | 9000-9999 | 内部错误 |

## 事件总线

详见 [事件参考](../event-reference.md)。

---

## 更新日志

| 版本 | 日期 | 说明 |
|------|------|------|
| 2.0.0 | 2025-01-01 | 初始版本 |

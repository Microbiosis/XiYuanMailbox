# xiyuan.imap IMAP 协议

**模块路径：** `xiyuan.xiyuan_imap`

**说明：** IMAP4rev1 协议实现，支持状态机、标签、响应解析。

## 类

### XiyuanIMAP

IMAP 客户端类。

#### `imap.new(config)`

创建 IMAP 客户端。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| config | `table` | 连接配置 |

**配置项：**

| 键 | 类型 | 说明 |
|----|------|------|
| host | `string` | 服务器主机 |
| port | `number` | 端口，默认 993 |
| ssl | `boolean` | 使用 SSL，默认 true |
| timeout | `number` | 超时秒数，默认 60 |

**返回值：**

- `XiyuanIMAP` IMAP 客户端实例

---

#### `imap:connect()`

连接到 IMAP 服务器。

**返回值：**

- `boolean` 是否连接成功
- `string?` 错误信息

---

#### `imap:disconnect()`

断开连接。

---

#### `imap:login(username, password)`

用户认证。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| username | `string` | 用户名 |
| password | `string` | 密码 |

**返回值：**

- `boolean` 是否认证成功
- `string?` 错误信息

---

#### `imap:authenticate(method, credentials)`

认证方式认证（OAuth 等）。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| method | `string` | 认证方式 "XOAUTH2" 等 |
| credentials | `table` | 认证凭据 |

**返回值：**

- `boolean` 是否认证成功
- `string?` 错误信息

---

#### `imap:capability()`

获取服务器能力。

**返回值：**

- `string[]` 能力列表

---

#### `imap:select(folder)`

选择文件夹。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| folder | `string` | 文件夹名称 |

**返回值：**

- `boolean` 是否成功
- `table?` 文件夹信息

---

#### `imap:examine(folder)`

以只读模式打开文件夹。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| folder | `string` | 文件夹名称 |

---

#### `imap:create(folder)`

创建文件夹。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| folder | `string` | 文件夹名称 |

---

#### `imap:delete(folder)`

删除文件夹。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| folder | `string` | 文件夹名称 |

---

#### `imap:rename(old_name, new_name)`

重命名文件夹。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| old_name | `string` | 原名称 |
| new_name | `string` | 新名称 |

---

#### `imap:list(parent, pattern)`

列出文件夹。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| parent | `string?` | 父文件夹 |
| pattern | `string?` | 通配符模式 |

**返回值：**

- `table[]` 文件夹列表

---

#### `imap:status(folder, items)`

获取文件夹状态。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| folder | `string` | 文件夹名称 |
| items | `string[]` | 要获取的状态项 |

**返回值：**

- `table` 状态信息

---

#### `imap:search(criteria, charset?)`

搜索邮件。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| criteria | `string` | 搜索条件 |
| charset | `string?` | 字符集，默认 UTF-8 |

**返回值：**

- `number[]` 匹配的邮件序号

**搜索条件示例：**

```lua
-- 所有未读邮件
imap:search("UNSEEN")

-- 来自某人的邮件
imap:search("FROM someone@example.com")

-- 主题包含关键字
imap:search("SUBJECT \"会议\"")

-- 组合条件
imap:search("FROM boss@example.com SUBJECT \"报告\" UNSEEN")

-- 日期范围
imap:search("SINCE 1-Jan-2025 BEFORE 31-Jan-2025")

-- 带标志
imap:search("FLAGGED ANSWERED")

-- 全文搜索
imap:search("TEXT \"重要\"")
```

---

#### `imap:fetch(items, sequence_set)`

获取邮件数据。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| items | `string[]` | 要获取的项目 |
| sequence_set | `string` | 邮件序列集 |

**返回值：**

- `table[]` 邮件数据列表

**项目类型：**

| 项目 | 说明 |
|------|------|
| "UID" | UID |
| "FLAGS" | 标志 |
| "ENVELOPE" | 信封 |
| "BODY" | 完整正文 |
| "BODY[TEXT]" | 正文文本 |
| "BODY[HEADER]" | 头信息 |
| "BODY[HEADER.FIELDS (Subject From)]" | 指定头字段 |
| "INTERNALDATE" | 内部日期 |
| "RFC822.SIZE" | 消息大小 |

---

#### `imap:store(flags, sequence_set)`

修改邮件标志。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| flags | `string` | 标志设置 |
| sequence_set | `string` | 邮件序列集 |

**标志操作：**

| 操作 | 说明 |
|------|------|
| "+FLAGS" | 添加标志 |
| "-FLAGS" | 移除标志 |
| "FLAGS" | 设置标志 |

**标志值：**

| 标志 | 说明 |
|------|------|
| \SEEN | 已读 |
| \Answered | 已回复 |
| \Flagged | 已标记 |
| \Deleted | 已删除 |
| \Draft | 草稿 |
| \Recent | 最近 |

---

#### `imap:copy(sequence_set, folder)`

复制邮件。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| sequence_set | `string` | 邮件序列集 |
| folder | `string` | 目标文件夹 |

---

#### `imap:move(sequence_set, folder)`

移动邮件（需服务器支持 MOVE 扩展）。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| sequence_set | `string` | 邮件序列集 |
| folder | `string` | 目标文件夹 |

---

#### `imap:expunge()`

永久删除标记为 \\Deleted 的邮件。

---

#### `imap:idle()`

进入 IDLE 模式。

**返回值：**

- `boolean` 是否有变化
- `string?` 错误信息

---

## IMAP 响应码

| 响应码 | 说明 |
|--------|------|
| "OK" | 操作成功 |
| "NO" | 操作失败 |
| "BAD" | 无效命令或参数 |
| "BYE" | 服务器关闭连接 |
| "PREAUTH" | 已预认证 |
| "READ-ONLY" | 文件夹只读 |
| "READ-WRITE" | 文件夹可写 |
| "TRYCREATE" | 需创建文件夹 |

## 连接状态

| 状态 | 说明 |
|------|------|
| disconnected | 未连接 |
| connected | 已连接（未认证） |
| authenticated | 已认证（未选择文件夹） |
| selected | 已选择文件夹 |
| idle | IDLE 模式 |

## 示例

```lua
local imap = require("xiyuan.xiyuan_imap")

-- 创建客户端
local client = imap.new({
    host = "imap.example.com",
    port = 993,
    ssl = true
})

-- 连接并登录
client:connect()
client:login("user@example.com", "password")

-- 获取能力
local caps = client:capability()
print("服务器支持:", table.concat(caps, ", "))

-- 选择文件夹
client:select("INBOX")

-- 搜索邮件
local results = client:search("UNSEEN")
print("未读邮件:", #results)

-- 获取邮件信息
if #results > 0 then
    local data = client:fetch({"UID", "ENVELOPE", "FLAGS"}, tostring(results[1]))
    print("主题:", data[1].envelope.subject)
end

-- 标记为已读
client:store("+FLAGS", "\\SEEN", tostring(results[1]))

-- IDLE 等待新邮件
client:idle()

-- 断开
client:disconnect()
```

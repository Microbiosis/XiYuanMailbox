# xiyuan.mailbox 邮箱服务

**模块路径：** `xiyuan.xiyuan_mailbox`

**说明：** 邮件箱管理、文件夹操作、邮件 CRUD。

## 类

### XiyuanMailbox

邮件箱类。

#### `mailbox.new(account)`

创建邮件箱实例。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| account | `XiyuanAccount` | 关联账户 |

**返回值：**

- `XiyuanMailbox` 邮件箱实例

---

#### `mailbox:get_folders()`

获取所有文件夹。

**返回值：**

- `table` 文件夹列表 `{ name, path, flags, count }`

---

#### `mailbox:get_folder(name)`

获取指定文件夹。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| name | `string` | 文件夹名称或路径 |

**返回值：**

- `table?` 文件夹信息

---

#### `mailbox:get_emails(folder, options?)`

获取邮件列表。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| folder | `string` | 文件夹名称，默认 "INBOX" |
| options | `table?` | 选项 |

**选项：**

| 键 | 类型 | 说明 |
|----|------|------|
| offset | `number` | 跳过数量 |
| limit | `number` | 返回数量 |
| flags | `string[]` | 筛选 flags |
| since | `string` | 自日期以来的邮件 |

**返回值：**

- `xiyuan_mail[]` 邮件列表

---

#### `mailbox:get_email(uid)`

获取指定邮件。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| uid | `string` | 邮件 UID |

**返回值：**

- `xiyuan_mail?` 邮件对象

---

#### `mailbox:get_email_by_id(id)`

通过序号获取邮件。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| id | `number` | 邮件序号 |

**返回值：**

- `xiyuan_mail?` 邮件对象

---

#### `mailbox:send(mail)`

发送邮件。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| mail | `xiyuan_mail` | 邮件对象 |

**返回值：**

- `boolean` 是否发送成功
- `string?` 错误信息

---

#### `mailbox:copy(email, to_folder)`

复制邮件到其他文件夹。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| email | `xiyuan_mail` | 邮件对象 |
| to_folder | `string` | 目标文件夹 |

**返回值：**

- `boolean` 是否复制成功

---

#### `mailbox:move(email, to_folder)`

移动邮件到其他文件夹。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| email | `xiyuan_mail` | 邮件对象 |
| to_folder | `string` | 目标文件夹 |

**返回值：**

- `boolean` 是否移动成功

---

#### `mailbox:delete(email)`

删除邮件。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| email | `xiyuan_mail` | 邮件对象 |

**返回值：**

- `boolean` 是否删除成功

---

#### `mailbox:set_flag(email, flag)`

设置邮件标记。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| email | `xiyuan_mail` | 邮件对象 |
| flag | `string` | 标记 \\SEEN \\FLAGGED \\ANSWERED \\DELETED 等 |

---

#### `mailbox:clear_flag(email, flag)`

清除邮件标记。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| email | `xiyuan_mail` | 邮件对象 |
| flag | `string` | 标记 |

---

#### `mailbox:sync(options?)`

同步邮件。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| options | `table?` | 选项 `{ folder?, force? }` |

**返回值：**

- `boolean` 是否同步成功
- `string?` 错误信息

---

#### `mailbox:idle(folder?, timeout?)`

进入 IDLE 模式等待新邮件。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| folder | `string?` | 文件夹，默认 "INBOX" |
| timeout | `number?` | 超时秒数 |

**返回值：**

- `boolean` 是否有新邮件
- `string?` 错误信息

---

## XiyuanMail

邮件类。

#### `mail.new(headers?)`

创建新邮件对象。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| headers | `table?` | 邮件头 |

**返回值：**

- `XiyuanMail` 邮件对象

---

#### `mail:get_headers()`

获取邮件头。

**返回值：**

- `table` 邮件头 `{ subject, from, to, date, ... }`

---

#### `mail:set_headers(headers)`

设置邮件头。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| headers | `table` | 邮件头 |

---

#### `mail:get_subject()`

获取主题。

**返回值：**

- `string` 主题

---

#### `mail:get_from()`

获取发件人。

**返回值：**

- `string` 发件人邮箱

---

#### `mail:get_to()`

获取收件人列表。

**返回值：**

- `string[]` 收件人邮箱列表

---

#### `mail:get_date()`

获取日期。

**返回值：**

- `string` RFC 2822 格式日期

---

#### `mail:get_body(format?)`

获取邮件正文。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| format | `string?` | "plain"\|"html"，默认自动选择 |

**返回值：**

- `string` 邮件正文

---

#### `mail:get_attachments()`

获取附件列表。

**返回值：**

- `table[]` 附件列表 `{ filename, content_type, data }`

---

#### `mail:add_attachment(file)`

添加附件。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| file | `string` | 文件路径 |

---

#### `mail:is_seen()` / `mail:is_flagged()` / `mail:is_answered()` / `mail:is_deleted()`

检查邮件标记状态。

**返回值：**

- `boolean` 是否标记

---

#### `mail:get_uid()`

获取邮件 UID。

**返回值：**

- `string` UID

---

#### `mail:get_id()`

获取邮件序号。

**返回值：**

- `number` 序号

---

## 标准文件夹

| 名称 | 说明 |
|------|------|
| INBOX | 收件箱 |
| INBOX.Drafts | 草稿箱 |
| INBOX.Sent | 已发送 |
| INBOX.Junk | 垃圾邮件 |
| INBOX.Trash | 垃圾箱 |
| INBOX.Archive | 归档 |

## 示例

```lua
local mailbox = require("xiyuan.xiyuan_mailbox")

-- 创建邮件箱
local box = mailbox.new(account)

-- 获取文件夹列表
local folders = box:get_folders()
for _, folder in ipairs(folders) do
    print(folder.name, folder.count)
end

-- 获取邮件列表
local emails = box:get_emails("INBOX", { limit = 20 })
for _, email in ipairs(emails) do
    print(email:get_subject(), email:get_from())
end

-- 读取邮件
local email = box:get_email("12345")
print(email:get_body())
print(email:get_attachments())

-- 发送邮件
local mail = xiyuan.mail.new({
    to = "recipient@example.com",
    subject = "测试邮件",
    body = "这是一封测试邮件"
})
mail:add_attachment("/path/to/file.pdf")
box:send(mail)

-- 移动到文件夹
box:move(email, "[Gmail]/Trash")

-- 标记为已读
box:set_flag(email, "\\SEEN")
```

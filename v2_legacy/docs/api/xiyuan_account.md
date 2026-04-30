# xiyuan.account 账户服务

**模块路径：** `xiyuan.xiyuan_account`

**说明：** 邮箱账户管理、OAuth 认证、登录登出。

## 类

### XiyuanAccount

邮箱账户类。

#### `account.new(config)`

创建新账户。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| config | `table` | 账户配置 |

**配置项：**

| 键 | 类型 | 必需 | 说明 |
|----|------|------|------|
| email | `string` | 是 | 邮箱地址 |
| display_name | `string` | 否 | 显示名称 |
| imap_host | `string` | 是 | IMAP 主机 |
| imap_port | `number` | 否 | IMAP 端口，默认 993 |
| imap_ssl | `boolean` | 否 | IMAP SSL，默认 true |
| smtp_host | `string` | 是 | SMTP 主机 |
| smtp_port | `number` | 否 | SMTP 端口，默认 465 |
| smtp_ssl | `boolean` | 否 | SMTP SSL，默认 true |
| username | `string` | 否 | 用户名，默认同 email |
| password | `string` | 否 | 密码（或应用专用密码） |
| oauth | `table` | 否 | OAuth 配置 |

**返回值：**

- `XiyuanAccount` 账户实例

---

#### `account:login(method?)`

登录账户。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| method | `string?` | 登录方式 "password"\|"oauth"，默认 password |

**返回值：**

- `boolean` 是否登录成功
- `string?` 错误信息

---

#### `account:logout()`

登出账户。

**返回值：**

- `boolean` 是否登出成功

---

#### `account:is_logged_in()`

检查是否已登录。

**返回值：**

- `boolean` 是否已登录

---

#### `account:get_email()`

获取邮箱地址。

**返回值：**

- `string` 邮箱地址

---

#### `account:get_display_name()`

获取显示名称。

**返回值：**

- `string` 显示名称

---

#### `account:set_password(password)`

设置密码。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| password | `string` | 密码 |

---

#### `account:get_imap()`

获取 IMAP 连接对象。

**返回值：**

- `xiyuan_imap` IMAP 对象

---

#### `account:get_smtp()`

获取 SMTP 连接对象。

**返回值：**

- `xiyuan_smtp` SMTP 对象

---

#### `account:save()`

保存账户配置到文件。

**返回值：**

- `boolean` 是否保存成功

---

#### `account:delete()`

删除账户。

**返回值：**

- `boolean` 是否删除成功

---

## OAuth 配置

```lua
local account = xiyuan.account.new({
    email = "user@gmail.com",
    oauth = {
        provider = "google",  -- "google" | "microsoft" | "apple"
        client_id = "xxx.apps.googleusercontent.com",
        client_secret = "xxx",
        refresh_token = "xxx"
    }
})

-- OAuth 登录
account:login("oauth")
```

## 事件

| 事件名 | 说明 | 参数 |
|--------|------|------|
| `account:login` | 登录成功 | `{ account, method }` |
| `account:logout` | 登出 | `{ account }` |
| `account:error` | 账户错误 | `{ account, error }` |
| `account:update` | 账户更新 | `{ account }` |

## 示例

```lua
local account = require("xiyuan.xiyuan_account")

-- 创建账户
local acc = account.new({
    email = "user@example.com",
    display_name = "用户名",
    imap_host = "imap.example.com",
    imap_port = 993,
    smtp_host = "smtp.example.com",
    smtp_port = 465,
    username = "user@example.com",
    password = "app-password"
})

-- 登录
local ok, err = acc:login()
if not ok then
    print("登录失败:", err)
    return
end

-- 获取 IMAP/SMTP
local imap = acc:get_imap()
local smtp = acc:get_smtp()

-- 登出
acc:logout()

-- 保存
acc:save()
```

# xiyuan 主模块

**模块路径：** `xiyuan`

**说明：** 汐源邮箱主入口模块，聚合所有子模块导出。

## 函数参考

### `xiyuan.new(opts?)`

创建新的汐源邮箱应用实例。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| opts | `table` | 可选配置项 |

**返回值：**

- `xiyuan` 新建的应用实例

**示例：**

```lua
local xiyuan = require("xiyuan")
local app = xiyuan.new({
    data_dir = "~/.local/share/xiyuan",
    config_dir = "~/.config/xiyuan"
})
```

---

### `xiyuan.version`

当前汐源邮箱版本号。

**类型：** `string`

**值：** `"2.0.0"`

---

### `xiyuan.app`

应用类，提供应用生命周期管理。

#### `app:start()`

启动应用。

**返回值：**

- `boolean` 是否启动成功
- `string?` 错误信息

---

#### `app:stop()`

停止应用。

**返回值：**

- `boolean` 是否停止成功
- `string?` 错误信息

---

#### `app:add_account(config)`

添加邮箱账户。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| config | `xiyuan_account` | 账户配置对象 |

**返回值：**

- `xiyuan_account` 添加的账户对象

---

#### `app:remove_account(email)`

移除邮箱账户。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| email | `string` | 账户邮箱地址 |

**返回值：**

- `boolean` 是否移除成功

---

#### `app:get_account(email?)`

获取账户对象。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| email | `string?` | 邮箱地址，不填则返回默认账户 |

**返回值：**

- `xiyuan_account` 账户对象

---

#### `app:get_mailbox(account?)`

获取邮箱对象。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| account | `string?` | 邮箱地址，不填则使用默认账户 |

**返回值：**

- `xiyuan_mailbox` 邮箱对象

---

#### `app:send(mail)`

发送邮件。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| mail | `xiyuan_mail` | 邮件对象 |

**返回值：**

- `boolean` 是否发送成功
- `string?` 错误信息

---

### `xiyuan.event`

事件总线，详见 [xiyuan.event](./xiyuan_event.md)。

---

### `xiyuan.config`

配置管理，详见 [xiyuan.config](./xiyuan_config.md)。

---

### `xiyuan.log`

日志系统，详见 [xiyuan.log](./xiyuan_log.md)。

---

## 常量

| 常量名 | 类型 | 说明 |
|--------|------|------|
| `xiyuan.VERSION` | `string` | 版本号 "2.0.0" |
| `xiyuan.NAME` | `string` | 应用名称 "xiyuan" |
| `xiyuan.AUTHOR` | `string` | 作者 "Xiyuan Team" |

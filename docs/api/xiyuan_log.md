# xiyuan.log 日志系统

**模块路径：** `xiyuan.xiyuan_log`

**说明：** 多级别日志记录，支持文件输出、轮转、格式化。

## 类

### XiyuanLogger

日志记录器类。

#### `logger.new(opts?)`

创建日志记录器。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| opts | `table?` | 选项 |

**选项：**

| 键 | 类型 | 默认值 | 说明 |
|----|------|--------|------|
| level | `string` | "INFO" | 日志级别 |
| file | `string?` | nil | 日志文件路径 |
| rotation | `string?` | "daily" | 轮转策略 |
| max_size | `string?` | "10MB" | 单文件最大大小 |
| max_age | `number?` | 7 | 保留天数 |
| format | `string?` | nil | 自定义格式化函数 |

**返回值：**

- `XiyuanLogger` 日志记录器实例

---

#### `logger:trace(msg, ...)` / `logger:debug(msg, ...)` / `logger:info(msg, ...)` / `logger:warn(msg, ...)` / `logger:error(msg, ...)` / `logger:fatal(msg, ...)`

记录对应级别的日志。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| msg | `string` | 日志消息，支持格式化 |
| ... | `any` | 格式化参数 |

**示例：**

```lua
logger:info("用户登录: %s", username)
logger:error("连接失败: %s", err)
logger:debug("数据: %s", vim.inspect(data))
```

---

#### `logger:set_level(level)`

设置日志级别。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| level | `string` | 级别 "TRACE"\|"DEBUG"\|"INFO"\|"WARN"\|"ERROR"\|"FATAL" |

---

#### `logger:get_level()`

获取当前日志级别。

**返回值：**

- `string` 日志级别

---

#### `logger:set_file(path)`

设置日志文件路径。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| path | `string` | 文件路径 |

---

#### `logger:close()`

关闭日志文件。

---

## 日志级别

| 级别 | 值 | 说明 |
|------|-----|------|
| TRACE | 0 | 跟踪信息 |
| DEBUG | 1 | 调试信息 |
| INFO | 2 | 一般信息 |
| WARN | 3 | 警告信息 |
| ERROR | 4 | 错误信息 |
| FATAL | 5 | 致命错误 |

## 日志格式

默认格式：`[2025-01-01 12:00:00] [INFO] [module] message`

```
[2025-01-01 12:00:00.000] [INFO] [app] 汐源邮箱启动
[2025-01-01 12:00:01.123] [DEBUG] [imap] 连接 imap.example.com:993
[2025-01-01 12:00:02.456] [INFO] [imap] 认证成功
[2025-01-01 12:00:05.789] [WARN] [sync] 同步超时
[2025-01-01 12:00:10.012] [ERROR] [smtp] 发送失败: 550 收件人不可达
```

## 全局日志器

```lua
local log = require("xiyuan.xiyuan_log")

-- 使用全局日志器
log.info("应用启动")
log.error("发生错误: %s", err)

-- 创建命名日志器
local imap_log = log.new({ name = "imap" })
local smtp_log = log.new({ name = "smtp" })

imap_log:debug("连接中...")
```

## 日志文件轮转

| 策略 | 说明 |
|------|------|
| daily | 每天一个新文件 |
| weekly | 每周一个新文件 |
| monthly | 每月一个新文件 |
| size | 按大小轮转 |

轮转后的文件名格式：
- `app.log.2025-01-01`
- `app.log.2025-01-01.1`

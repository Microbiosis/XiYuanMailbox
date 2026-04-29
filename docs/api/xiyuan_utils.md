# xiyuan.utils 工具集

**模块路径：** `xiyuan.xiyuan_utils`

**说明：** 通用工具函数集，包含时间、路径、表格、字符串处理。

## 子模块

### xiyuan.utils.time

时间处理工具。

#### `time.now()`

获取当前 Unix 时间戳。

**返回值：**

- `number` 时间戳（秒）

---

#### `time.now_ms()`

获取当前时间戳（毫秒）。

**返回值：**

- `number` 时间戳（毫秒）

---

#### `time.date(format?, timestamp?)`

格式化时间。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| format | `string?` | 格式字符串 |
| timestamp | `number?` | 时间戳，默认当前时间 |

**返回值：**

- `string` 格式化后的时间 |

**格式说明：**

| 占位符 | 说明 | 示例 |
|--------|------|------|
| %Y | 年份（4位） | 2025 |
| %m | 月份（2位） | 01 |
| %d | 日期（2位） | 25 |
| %H | 小时（24时） | 14 |
| %M | 分钟 | 30 |
| %S | 秒数 | 45 |

---

#### `time.parse(date_str, format?)`

解析时间字符串。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| date_str | `string` | 时间字符串 |
| format | `string?` | 格式字符串 |

**返回值：**

- `number?` 时间戳
- `string?` 错误信息

---

#### `time.rfc2822(date_str)`

解析 RFC 2822 格式日期。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| date_str | `string` | RFC 2822 日期 |

**返回值：**

- `number` 时间戳

---

#### `time.sleep(seconds)`

线程休眠。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| seconds | `number` | 休眠秒数 |

---

### xiyuan.utils.path

路径处理工具。

#### `path.join(...)`

拼接路径。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| ... | `string` | 路径片段 |

**返回值：**

- `string` 拼接后的路径

---

#### `path.dirname(p)`

获取目录名。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| p | `string` | 文件路径 |

**返回值：**

- `string` 目录路径

---

#### `path.basename(p, ext?)`

获取文件名。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| p | `string` | 文件路径 |
| ext | `string?` | 要去除的扩展名 |

**返回值：**

- `string` 文件名

---

#### `path.normalize(p)`

规范化路径。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| p | `string` | 路径 |

**返回值：**

- `string` 规范化后的路径

---

#### `path.expand(p)`

展开路径中的 `~` 和环境变量。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| p | `string` | 路径 |

**返回值：**

- `string` 展开后的路径

---

#### `path.is_absolute(p)`

判断是否为绝对路径。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| p | `string` | 路径 |

**返回值：**

- `boolean` 是否为绝对路径

---

#### `path.exists(p)`

判断路径是否存在。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| p | `string` | 路径 |

**返回值：**

- `boolean` 是否存在

---

#### `path.is_dir(p)` / `path.is_file(p)` / `path.is_link(p)`

判断路径类型。

**返回值：**

- `boolean` 是否为目录/文件/链接

---

### xiyuan.utils.table

表格处理工具。

#### `table.clone(t)`

浅拷贝表格。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| t | `table` | 源表格 |

**返回值：**

- `table` 拷贝后的表格

---

#### `table.deep_clone(t)`

深拷贝表格。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| t | `table` | 源表格 |

**返回值：**

- `table` 深拷贝后的表格

---

#### `table.merge(t1, t2)`

合并表格。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| t1 | `table` | 基础表格 |
| t2 | `table` | 合并表格 |

**返回值：**

- `table` 合并后的新表格

---

#### `table.keys(t)`

获取表格所有键。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| t | `table` | 源表格 |

**返回值：**

- `table` 键数组

---

#### `table.values(t)`

获取表格所有值。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| t | `table` | 源表格 |

**返回值：**

- `table` 值数组

---

#### `table.is_empty(t)`

判断表格是否为空。

**返回值：**

- `boolean` 是否为空

---

#### `table.size(t)`

获取表格大小。

**返回值：**

- `number` 元素数量

---

### xiyuan.utils.string

字符串处理工具。

#### `string.trim(s)`

去除首尾空白。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| s | `string` | 字符串 |

**返回值：**

- `string` 处理后的字符串

---

#### `string.split(s, sep)`

分割字符串。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| s | `string` | 字符串 |
| sep | `string` | 分隔符 |

**返回值：**

- `string[]` 分割后的数组

---

#### `string.join(t, sep)`

连接字符串数组。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| t | `string[]` | 字符串数组 |
| sep | `string` | 连接符 |

**返回值：**

- `string` 连接后的字符串

---

#### `string.starts_with(s, prefix)`

判断是否以指定字符串开头。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| s | `string` | 字符串 |
| prefix | `string` | 前缀 |

**返回值：**

- `boolean` 是否开头

---

#### `string.ends_with(s, suffix)`

判断是否以指定字符串结尾。

**返回值：**

- `boolean` 是否结尾

---

#### `string.escape_pattern(s)`

转义 Lua 模式特殊字符。

**返回值：**

- `string` 转义后的字符串

---

#### `string.format(s, ...)`

格式化字符串（支持命名占位符）。

**返回值：**

- `string` 格式化后的字符串

---

## 示例

```lua
local utils = require("xiyuan.xiyuan_utils")

-- 时间
local now = utils.time.now()
local formatted = utils.time.date("%Y-%m-%d %H:%M:%S")
local parsed = utils.time.parse("2025-01-01 12:00:00", "%Y-%m-%d %H:%M:%S")

-- 路径
local full_path = utils.path.join("~", ".config", "xiyuan")
local expanded = utils.path.expand(full_path)
local dir = utils.path.dirname("/home/user/file.txt")  -- "/home/user"
local base = utils.path.basename("/home/user/file.txt") -- "file.txt"

-- 表格
local copied = utils.table.deep_clone(original)
local merged = utils.table.merge({ a = 1 }, { b = 2 })
local keys = utils.table.keys({ a = 1, b = 2 })  -- { "a", "b" }

-- 字符串
local trimmed = utils.string.trim("  hello  ")
local parts = utils.string.split("a,b,c", ",")
local joined = utils.string.join(parts, "-")
```

# xiyuan.config 配置管理

**模块路径：** `xiyuan.xiyuan_config`

**说明：** 配置文件加载、验证、Schema 管理。

## 类

### XiyuanConfig

配置管理器类。

#### `config.new(schema?)`

创建配置管理器。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| schema | `table?` | 配置 Schema 定义 |

**返回值：**

- `XiyuanConfig` 配置管理器实例

---

#### `config:load(path, format?)`

加载配置文件。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| path | `string` | 配置文件路径 |
| format | `string?` | 格式，可选 "toml"（默认）、"json"、"yaml" |

**返回值：**

- `boolean` 是否加载成功
- `string?` 错误信息

---

#### `config:save(path?, format?)`

保存配置文件。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| path | `string?` | 保存路径，默认覆盖原文件 |
| format | `string?` | 格式，默认 TOML |

**返回值：**

- `boolean` 是否保存成功
- `string?` 错误信息

---

#### `config:get(key, default?)`

获取配置值。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| key | `string` | 配置键，支持点号分隔的路径 |
| default | `any?` | 默认值 |

**返回值：**

- `any` 配置值

**示例：**

```lua
local theme = config:get("ui.theme", "proton")
local host = config:get("account.imap.host")
```

---

#### `config:set(key, value)`

设置配置值。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| key | `string` | 配置键 |
| value | `any` | 配置值 |

**返回值：**

- `self` 配置管理器自身

---

#### `config:has(key)`

检查配置键是否存在。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| key | `string` | 配置键 |

**返回值：**

- `boolean` 是否存在

---

#### `config:delete(key)`

删除配置项。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| key | `string` | 配置键 |

**返回值：**

- `self` 配置管理器自身

---

#### `config:validate(data?)`

验证配置是否符合 Schema。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| data | `table?` | 要验证的数据，默认使用当前配置 |

**返回值：**

- `boolean` 是否验证通过
- `string?` 验证错误信息

---

## Schema 定义

```lua
local schema = {
    type = "object",
    properties = {
        name = { type = "string", default = "xiyuan" },
        version = { type = "string", default = "2.0.0" },
        debug = { type = "boolean", default = false },
        ui = {
            type = "object",
            properties = {
                type = { type = "string", enum = { "desktop", "tui" }, default = "desktop" },
                theme = { type = "string", enum = { "proton", "dark", "light" }, default = "proton" },
                font_size = { type = "number", minimum = 8, maximum = 72, default = 14 }
            }
        },
        accounts = {
            type = "array",
            items = {
                type = "object",
                required = { "email" },
                properties = {
                    email = { type = "string", format = "email" },
                    imap_host = { type = "string" },
                    imap_port = { type = "number", default = 993 }
                }
            }
        }
    }
}
```

## 配置文件格式

### TOML 格式（推荐）

```toml
[app]
name = "xiyuan"
version = "2.0.0"
debug = false

[ui]
type = "desktop"
theme = "proton"
font_size = 14

[[accounts]]
email = "user@example.com"

[[accounts]]
email = "work@example.com"
```

## 默认配置路径

| 平台 | 路径 |
|------|------|
| Linux | `~/.config/xiyuan/config.toml` |
| macOS | `~/Library/Application Support/xiyuan/config.toml` |
| Windows | `%APPDATA%\xiyuan\config.toml` |

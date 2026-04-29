# xiyuan.event 事件总线

**模块路径：** `xiyuan.xiyuan_event`

**说明：** 发布-订阅模式的事件系统，支持全局事件、事件传播、钩子机制。

## 类

### XiyuanEmitter

事件发射器类。

#### `emitter.new()`

创建新的事件发射器。

**返回值：**

- `XiyuanEmitter` 新的发射器实例

---

#### `emitter:on(event, callback, options?)`

绑定事件监听器。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| event | `string` | 事件名称，支持通配符 `*` |
| callback | `function` | 回调函数 |
| options | `table?` | 选项 `{ once?, priority?, phase? }` |

**返回值：**

- `function` 取消监听函数

**示例：**

```lua
local cancel = emitter:on("mail:receive", function(data)
    print("收到邮件:", data.mail:get_subject())
end)
```

---

#### `emitter:once(event, callback, options?)`

绑定一次性事件监听器，触发后自动移除。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| event | `string` | 事件名称 |
| callback | `function` | 回调函数 |
| options | `table?` | 选项 |

**返回值：**

- `function` 取消监听函数

---

#### `emitter:off(event?, callback?)`

解绑事件监听器。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| event | `string?` | 事件名称，不填则解绑所有 |
| callback | `function?` | 回调函数，不填则解绑该事件所有监听器 |

**返回值：**

- `self` 发射器自身（链式调用）

---

#### `emitter:emit(event, data?, options?)`

触发事件。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| event | `string` | 事件名称 |
| data | `table?` | 事件数据 |
| options | `table?` | 选项 `{ bubbles?, capture? }` |

**返回值：**

- `table[]` 所有监听器的返回值

---

#### `emitter:emit_async(event, data?, options?)`

异步触发事件，不阻塞。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| event | `string` | 事件名称 |
| data | `table?` | 事件数据 |
| options | `table?` | 选项 |

**返回值：**

- `self` 发射器自身

---

### XiyuanListener

事件监听器封装类。

#### `listener.new(emitter, event, callback, options?)`

创建事件监听器。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| emitter | `XiyuanEmitter` | 所属发射器 |
| event | `string` | 事件名称 |
| callback | `function` | 回调函数 |
| options | `table?` | 选项 |

**返回值：**

- `XiyuanListener` 监听器实例

---

#### `listener:enable()`

启用监听器。

**返回值：**

- `self` 监听器自身

---

#### `listener:disable()`

禁用监听器。

**返回值：**

- `self` 监听器自身

---

#### `listener:destroy()`

销毁监听器，自动解绑事件。

---

### XiyuanHook

钩子系统类。

#### `hook.new()`

创建新的钩子管理器。

---

#### `hook:on(action, callback, priority?)`

注册钩子。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| action | `string` | 动作名称 |
| callback | `function` | 回调函数 |
| priority | `number?` | 优先级，数值越大越先执行 |

**返回值：**

- `function` 取消钩子函数

---

#### `hook:execute(action, ...)`

执行钩子链。

**参数：**

| 参数名 | 类型 | 说明 |
|--------|------|------|
| action | `string` | 动作名称 |
| ... | `any` | 传递给钩子的参数 |

**返回值：**

- `boolean` 是否所有钩子都执行成功
- `any` 最后一个钩子的返回值

---

## 全局事件

| 事件名 | 说明 | 参数 |
|--------|------|------|
| `app:start` | 应用启动 | - |
| `app:ready` | 启动完成 | `{ version }` |
| `app:quit` | 应用退出 | `{ code }` |
| `account:login` | 账户登录 | `{ account, method }` |
| `account:logout` | 账户登出 | `{ account }` |
| `mail:receive` | 收到邮件 | `{ mail }` |
| `mail:send` | 发送邮件 | `{ mail, status }` |
| `sync:start` | 同步开始 | `{ account }` |
| `sync:complete` | 同步完成 | `{ account, result }` |
| `sync:error` | 同步错误 | `{ account, error }` |

## 示例

```lua
local event = require("xiyuan.xiyuan_event")

-- 基本用法
event.on("mail:receive", function(data)
    print("收到邮件:", data.mail:get_subject())
end)

-- 一次性监听
event.once("sync:complete", function()
    print("同步完成")
end)

-- 触发事件
event.emit("mail:send", { mail = mail })

-- 异步触发
event.emit_async("mail:receive", { mail = new_mail })

-- 链式调用
event.on_chain("error", handler)
    :on_chain("warning", handler)

-- 使用钩子
event.add_action("mail:send:before", function(mail)
    return mail:validate()
end)
```

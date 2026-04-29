# 汐源邮箱 XiYuan Mailbox v2.0 开发进度

> *「汐之渊深，源之流长」—— 记录汐源邮箱的每一步成长*

---

## 🌊 Phase 1：核心引擎层

**状态**：✅ **已完成**

**完成时间**：2024 年

**模块结构**：

```
src/xiyuan/
├── xiyuan_utils/           # 🛠️ 汐·工具集
│   ├── time.lua           # 时间工具（时间戳、格式化、解析）
│   ├── path.lua           # 路径工具（跨平台路径操作）
│   ├── table.lua          # 表工具（数组/字典操作）
│   ├── string.lua         # 字符串工具（编码、解码、格式化）
│   └── init.lua           # 工具模块入口
│
├── xiyuan_config/          # ⚙️ 汐·配置管理
│   ├── loader.lua         # 配置加载器（Lua/JSON/YAML/环境变量）
│   ├── validator.lua      # 配置验证器（Schema 验证）
│   ├── schema.lua         # 配置 Schema 定义
│   └── init.lua           # 配置模块入口
│
├── xiyuan_log/             # 📝 汐·日志系统
│   ├── logger.lua         # 日志主类（多级别、多输出、格式化）
│   ├── writer.lua         # 日志输出（文件、控制台）
│   ├── rotation.lua       # 日志轮转（按大小、时间）
│   ├── level.lua          # 日志级别（TRACE/DEBUG/INFO/WARN/ERROR/FATAL）
│   └── init.lua           # 日志模块入口
│
├── xiyuan_event/           # ⚡ 汐·事件总线
│   ├── emitter.lua        # 事件发射器（发布订阅、钩子、异步队列）
│   ├── listener.lua       # 事件监听
│   ├── hook.lua           # 钩子系统
│   └── init.lua           # 事件模块入口
│
├── xiyuan_error/           # ❌ 汐·错误处理
│   ├── error.lua          # 错误基类
│   ├── codes.lua          # 统一错误码（1000-9999）
│   ├── handler.lua        # 错误处理器
│   └── init.lua           # 错误模块入口
│
├── xiyuan_thread/          # 🧵 汐·线程管理
│   ├── pool.lua           # 线程池
│   ├── worker.lua         # 工作线程
│   ├── queue.lua          # 任务队列
│   └── init.lua           # 线程模块入口
│
├── xiyuan_mime/            # 📧 汐·邮件解析（预留）
│   └── init.lua
│
├── xiyuan_crypto/          # 🔐 汐·加密模块（预留）
│   └── init.lua
│
├── xiyuan_net/             # 🌐 汐·网络工具（预留）
│   └── init.lua
│
└── init.lua                # 🚀 核心引擎入口
```

---

## 📊 Phase 1 成果统计

| 指标 | 数值 |
|------|------|
| **创建文件数** | 17 个 Lua 文件 |
| **代码行数** | ~2,500+ 行 |
| **核心模块数** | 6 个主模块 |
| **子模块数** | 15 个子模块 |
| **状态** | ✅ 全部完成 |

---

## 📋 已创建文件详情

### 工具集 `xiyuan_utils/`

| 文件 | 说明 | 关键功能 |
|------|------|---------|
| `time.lua` | 时间工具 | 时间戳、格式化、解析、RFC5322、相对时间 |
| `path.lua` | 路径工具 | 跨平台路径、XDG 目录检测、路径规范化 |
| `table.lua` | 表工具 | 数组/字典操作、深拷贝、合并、分组 |
| `string.lua` | 字符串工具 | Base64、URL 编码、HTML 转义、Unicode |
| `init.lua` | 模块入口 | 统一导出接口 |

### 配置管理 `xiyuan_config/`

| 文件 | 说明 | 关键功能 |
|------|------|---------|
| `loader.lua` | 配置加载器 | Lua/JSON/YAML/环境变量加载 |
| `validator.lua` | 配置验证器 | JSON Schema 风格验证 |
| `schema.lua` | Schema 定义 | 预设配置 Schema |
| `init.lua` | 模块入口 | 配置管理统一接口 |

### 日志系统 `xiyuan_log/`

| 文件 | 说明 | 关键功能 |
|------|------|---------|
| `logger.lua` | 日志主类 | 多级别、多输出、格式化 |
| `writer.lua` | 日志输出 | 文件、控制台、syslog |
| `rotation.lua` | 日志轮转 | 按大小、时间轮转 |
| `level.lua` | 日志级别 | TRACE/DEBUG/INFO/WARN/ERROR/FATAL |
| `init.lua` | 模块入口 | 日志系统统一接口 |

### 事件总线 `xiyuan_event/`

| 文件 | 说明 | 关键功能 |
|------|------|---------|
| `emitter.lua` | 事件发射器 | 发布订阅、钩子、异步队列、命名空间 |
| `listener.lua` | 事件监听 | 监听器管理 |
| `hook.lua` | 钩子系统 | 生命周期钩子 |
| `init.lua` | 模块入口 | 事件总线统一接口 |

### 错误处理 `xiyuan_error/`

| 文件 | 说明 | 关键功能 |
|------|------|---------|
| `error.lua` | 错误基类 | 错误对象定义 |
| `codes.lua` | 错误码定义 | 统一错误码（1000-9999） |
| `handler.lua` | 错误处理器 | 错误处理策略 |
| `init.lua` | 模块入口 | 错误处理统一接口 |

### 线程管理 `xiyuan_thread/`

| 文件 | 说明 | 关键功能 |
|------|------|---------|
| `pool.lua` | 线程池 | 线程池管理 |
| `worker.lua` | 工作线程 | 工作线程实现 |
| `queue.lua` | 任务队列 | FIFO 队列 |
| `init.lua` | 模块入口 | 线程管理统一接口 |

---

## 🚀 Phase 1 核心特性

### 1.1 统一错误码体系

汐源邮箱采用统一的错误码体系，便于定位和排查问题：

| 分类 | 范围 | 说明 | 示例 |
|------|------|------|------|
| SYS | 1000-1999 | 系统错误 | 1001: 内存分配失败 |
| NET | 2000-2999 | 网络错误 | 2001: 连接超时 |
| PROT | 3000-3999 | 协议错误 | 3001: IMAP 响应格式错误 |
| STO | 4000-4999 | 存储错误 | 4001: 磁盘空间不足 |
| AUTH | 5000-5999 | 认证错误 | 5001: 用户名或密码错误 |
| CFG | 6000-6999 | 配置错误 | 6001: 配置文件缺失 |
| VAL | 7000-7999 | 验证错误 | 7001: 参数验证失败 |
| USR | 8000-8999 | 用户错误 | 8001: 操作被用户取消 |
| INT | 9000-9999 | 内部错误 | 9001: 未知错误 |

### 1.2 事件总线

汐源邮箱使用事件总线实现模块解耦：

```lua
-- 监听事件
xiyuan.event.on("mail:receive", function(data)
    print("收到新邮件:", data.subject)
end)

-- 发送事件
xiyuan.event.emit("mail:receive", {
    from = "sender@example.com",
    subject = "测试邮件",
    date = os.time()
})

-- 订阅命名空间
xiyuan.event.on("account:*", function(event, data)
    print("账户事件:", event, data.account)
end)
```

### 1.3 配置管理

支持多种配置格式：

```lua
-- Lua 配置
return {
    app = { name = "xiyuan" },
    log = { level = "INFO" }
}

-- JSON 配置
-- { "app": { "name": "xiyuan" } }

-- YAML 配置
-- app:
--   name: xiyuan

-- 环境变量
-- XIYUAN_LOG_LEVEL=INFO
```

---

## 🔜 Phase 2 预告：协议服务层

**状态**：🕐 **待开发**

**预计功能**：

| 模块 | 说明 |
|------|------|
| `xiyuan_imap/` | IMAP 协议客户端 |
| `xiyuan_smtp/` | SMTP 协议客户端 |
| `xiyuan_pop3/` | POP3 协议客户端 |
| `xiyuan_oauth/` | OAuth 认证 |

### IMAP 模块计划

```
xiyuan_imap/
├── client.lua      # IMAP 客户端主类
├── parser.lua      # 响应解析器
├── command.lua     # 命令封装
├── folder.lua      # 文件夹操作
├── message.lua     # 消息操作
├── search.lua      # 搜索命令
└── idle.lua        # IDLE 机制
```

### SMTP 模块计划

```
xiyuan_smtp/
├── client.lua      # SMTP 客户端主类
├── parser.lua      # 响应解析器
├── command.lua     # 命令封装
├── auth.lua        # 认证机制
└── mime.lua        # MIME 构建
```

---

## 📅 开发路线图

| 阶段 | 内容 | 状态 | 进度 |
|------|------|------|------|
| **Phase 1** | 核心引擎层 (xiyuan/) | ✅ 已完成 | 100% |
| **Phase 2** | 协议服务层 (protocol/) | 🕐 待开发 | 0% |
| **Phase 3** | 数据存储层 (storage/) | 📦 待开发 | 0% |
| **Phase 4** | 业务逻辑层 (service/) | 🛠️ 待开发 | 0% |
| **Phase 5** | 终端界面层 (tui/) | 🖥️ 待开发 | 0% |
| **Phase 6** | 桌面界面层 (desktop/) | 🖼️ 待开发 | 0% |
| **Phase 7** | C/C++ 扩展层 (ext/) | 🔧 待开发 | 0% |

---

## 📝 变更记录

### v2.0.0-alpha (当前)

**Phase 1 核心引擎层**

- ✅ 创建 `xiyuan_utils/` 工具集
- ✅ 创建 `xiyuan_config/` 配置管理
- ✅ 创建 `xiyuan_log/` 日志系统
- ✅ 创建 `xiyuan_event/` 事件总线
- ✅ 创建 `xiyuan_error/` 错误处理
- ✅ 创建 `xiyuan_thread/` 线程管理
- ✅ 统一命名规范为 `xiyuan_` 前缀
- ✅ 所有旧项目文件迁移至 `legacy/`

### v1.x.x (历史版本)

- 旧版汐源邮箱（架构混乱，已归档）

---

## 💡 技术笔记

### 命名规范

汐源邮箱所有核心模块统一使用 `xiyuan_` 前缀：

- 模块前缀：`xiyuan_xxx`
- 类名：`XiyuanXxx`
- 方法名：`method_name`
- 常量：`CONST_NAME`

### 延迟加载

核心模块采用延迟加载机制，启动时不加载未使用的模块：

```lua
-- xiyuan/init.lua
local xiyuan = {}
setmetatable(xiyuan, {
    __index = function(t, k)
        local ok, mod = pcall(require, "xiyuan.xiyuan_" .. k)
        if ok then
            rawset(t, k, mod)
            return mod
        end
        return nil
    end
})
```

### 错误处理

所有核心模块使用统一的错误码：

```lua
local function safe_call(func, ...)
    local ok, result = pcall(func, ...)
    if not ok then
        return false, xiyuan.error.new("INT", 9001, result)
    end
    return true, result
end
```

---

## 🙏 致谢

感谢汐源的坚持和热爱，让汐源邮箱 v2.0 从构想到实现。

---

> *「汐之渊深，源之流长」—— 汐源邮箱 v2.0，正在成长中...*

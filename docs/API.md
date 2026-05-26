# XiYuan Mailbox API 文档

**版本**: V3.5.0 "Pearl"
**最后更新**: 2026-05-22

---

## 目录

1. [核心模块](#1-核心模块)
2. [协议层](#2-协议层)
3. [存储层](#3-存储层)
4. [加密层](#4-加密层)
5. [批处理](#5-批处理)
6. [调度器](#6-调度器)
7. [队列](#7-队列)
8. [缓存与同步](#8-缓存与同步)
9. [数据导入导出](#9-数据导入导出)
10. [性能优化](#10-性能优化)
11. [测试框架](#11-测试框架)
12. [插件系统](#12-插件系统)
13. [通知系统](#13-通知系统)
14. [Rust 宿主 API](#14-rust-宿主-api)
15. [错误代码](#错误代码)

---

## 1. 核心模块

### XiYuanConfig

配置管理模块。

```lua
local XiYuanConfig = require("xiyan.core.XiYuanConfig")
```

#### 方法

##### `XiYuanConfig.new(config?)`
创建配置实例。

**参数**:
- `config` (table, 可选): 配置选项

**返回**: `XiYuanConfig` 实例

**示例**:
```lua
local config = XiYuanConfig.new({
    app_name = "XiYuan",
    data_dir = "~/.xiyan",
})
```

##### `config:load(path)`
加载配置文件。

##### `config:save(path?)`
保存配置到文件。

##### `config:get(key, default?)`
获取配置值。

##### `config:set(key, value)`
设置配置值。

##### `config:merge(override)`
合并配置。

##### `config:validate()`
验证配置有效性。

---

### XiYuanLog

日志系统模块。

```lua
local XiYuanLog = require("xiyan.core.XiYuanLog")
```

#### 常量

| 常量 | 说明 |
|------|------|
| `XiYuanLog.LEVEL.DEBUG` | 调试级别 |
| `XiYuanLog.LEVEL.INFO` | 信息级别 |
| `XiYuanLog.LEVEL.WARN` | 警告级别 |
| `XiYuanLog.LEVEL.ERROR` | 错误级别 |
| `XiYuanLog.LEVEL.FATAL` | 致命级别 |

#### 方法

##### `XiYuanLog.new(config?)`
创建日志实例。

**示例**:
```lua
local log = XiYuanLog.new({
    level = XiYuanLog.LEVEL.INFO,
    file = "xiyan.log",
})
```

##### `log:debug(msg, ...)`
记录调试日志。

##### `log:info(msg, ...)`
记录信息日志。

##### `log:warn(msg, ...)`
记录警告日志。

##### `log:error(msg, ...)`
记录错误日志。

##### `log:fatal(msg, ...)`
记录致命日志。

##### `log:log(level, msg, ...)`
记录指定级别日志。

---

### XiYuanEvent

事件系统模块。

```lua
local XiYuanEvent = require("xiyan.core.XiYuanEvent")
```

#### 方法

##### `XiYuanEvent.new()`
创建事件发射器。

##### `event:on(name, handler)`
注册事件处理器。

##### `event:off(name, handler?)`
注销事件处理器。

##### `event:emit(name, ...)`
触发事件。

##### `event:once(name, handler)`
注册一次性处理器。

##### `event:clear(name?)`
清除事件处理器。

---

## 2. 协议层

> 协议模块已迁移至 Rust (`rust/src/protocol/`)，Lua 侧通过 `ext.bindings.mail` 访问。

### ext.bindings.mail (Rust 协议引擎)

IMAP/SMTP/POP3 协议引擎，Lua 侧通过 `require("ext.bindings.mail")` 或 `require("xiyan.service.XiYuanAccount")` 访问。

#### 方法

##### `mail.connect(config)`
连接到邮件服务器。

##### `mail.disconnect(session_id)`
断开连接。

##### `mail.fetch(session_id, folder, opts?)`
获取邮件列表。

##### `mail.send(session_id, envelope)`
发送邮件。

##### `mail.search(session_id, query)`
搜索邮件。

##### `mail.set_flags(session_id, ids, flags)`
修改邮件标志。

##### `mail.sync(session_id, folder)`
同步文件夹。

---

### XiYuanMboxParser

MBOX 邮箱格式解析器。解析 Unix MBOX 格式邮箱文件。

```lua
local XiYuanMboxParser = require("xiyan.io.XiYuanMboxParser")
```

#### 常量

| 常量 | 说明 |
|------|------|
| `XiYuanMboxParser.STATE` | 解析状态枚举 |
| `XiYuanMboxParser.ERROR` | 错误类型枚举 |

#### 方法

##### `XiYuanMboxParser.new(options?)`
创建解析器实例。

**参数**:
- `options` (table, 可选): 配置选项
  - `chunk_size`: 读取块大小，默认 8192
  - `max_mail_size`: 最大邮件大小，默认 100MB
  - `skip_invalid`: 跳过无效邮件，默认 false

**示例**:
```lua
local parser = XiYuanMboxParser.new({
    chunk_size = 16384,
    skip_invalid = true,
})
```

##### `parser:open(filepath)`
打开 MBOX 文件。

##### `parser:parse_next()`
解析下一封邮件。

**返回**: `mail` (table) 或 `nil`

##### `parser:parse_all()`
解析所有邮件。

**返回**: `mails` (table[])

##### `parser:iter()`
增量解析迭代器。

**返回**: `iterator function`

##### `parser:close()`
关闭文件。

##### `parser:get_stats()`
获取解析统计。

**返回**: `stats` (table)

#### 静态方法

##### `XiYuanMboxParser.is_mbox(filepath)`
检测文件是否为 MBOX 格式。

##### `XiYuanMboxParser.extract_address(from_line)`
从 From 行提取邮件地址。

##### `XiYuanMboxParser.clean_body(body)`
清理 UUCP-style From。

---

### XiYuanEMLParser

EML 单邮件格式解析器。解析 RFC 5322 EML 格式单封邮件。

```lua
local XiYuanEMLParser = require("xiyan.io.XiYuanEMLParser")
```

#### 常量

| 常量 | 说明 |
|------|------|
| `XiYuanEMLParser.STATE` | 解析状态枚举 |
| `XiYuanEMLParser.ERROR` | 错误类型枚举 |
| `XiYuanEMLParser.MIME_TYPE` | MIME 类型常量 |
| `XiYuanEMLParser.CONTENT_TRANSFER_ENCODING` | 编码类型常量 |

#### 方法

##### `XiYuanEMLParser.new(options?)`
创建解析器实例。

**参数**:
- `options` (table, 可选): 配置选项
  - `max_body_size`: 最大正文大小，默认 50MB
  - `decode_content`: 自动解码内容，默认 true

**示例**:
```lua
local parser = XiYuanEMLParser.new({
    decode_content = true,
})
```

##### `parser:parse_string(content)`
从字符串解析 EML。

##### `parser:parse_file(filepath)`
从文件解析 EML。

##### `parser:get_result()`
获取解析结果。

**返回**: `result` (table)

##### `parser:get_header(key)`
获取指定头部。

##### `parser:get_subject()`
获取主题。

##### `parser:get_from()`
获取发件人。

**返回**: `from` (table[])

##### `parser:get_to()`
获取收件人。

**返回**: `to` (table[])

##### `parser:get_date()`
获取日期。

##### `parser:get_message_id()`
获取消息 ID。

##### `parser:get_error()`
获取最后错误。

#### 静态方法

##### `XiYuanEMLParser.is_eml(filepath)`
检测文件是否为 EML 格式。

##### `XiYuanEMLParser.summarize(result)`
生成邮件摘要。

---

## 3. 存储层

### XiYuanDB

数据库操作模块。

```lua
local XiYuanDB = require("xiyan.storage.XiYuanDB")
```

#### 方法

##### `XiYuanDB.new(db_path?)`
创建数据库实例。

##### `db:execute(sql, ...)`
执行 SQL 语句。

##### `db:query(sql, ...)`
执行查询。

##### `db:prepare(sql)`
预处理 SQL。

##### `db:transaction(fn)`
执行事务。

##### `db:close()`
关闭数据库。

---

## 4. 加密层

### XiYuanPGP

OpenPGP 加密模块。

```lua
local XiYuanPGP = require("xiyan.crypto.XiYuanPGP")
```

#### 方法

##### `XiYuanPGP.new(config?)`
创建 PGP 实例。

##### `pgp:generate_key(options)`
生成密钥对。

##### `pgp:encrypt(plaintext, recipients, options?)`
加密数据。

##### `pgp:decrypt(ciphertext, options?)`
解密数据。

##### `pgp:sign(plaintext, key_id, options?)`
签名数据。

##### `pgp:verify(signature, plaintext, options?)`
验证签名。

##### `pgp:import_key(key_data)`
导入密钥。

##### `pgp:export_key(key_id)`
导出密钥。

---

### XiYuanE2EE

端到端加密模块。

```lua
local XiYuanE2EE = require("xiyan.crypto.XiYuanE2EE")
```

#### 方法

##### `XiYuanE2EE.new()`
创建 E2EE 实例。

##### `e2ee:generate_keypair()`
生成密钥对。

##### `e2ee:encrypt(message, options)`
加密消息。

##### `e2ee:decrypt(message, options)`
解密消息。

##### `e2ee:sign(message, key_pair)`
签名消息。

##### `e2ee:verify(message, signature, public_key)`
验证签名。

---

## 5. 批处理

### XiYuanBatchOp

批量操作引擎。

```lua
local XiYuanBatchOp = require("xiyan.batch.XiYuanBatchOp")
```

#### 方法

##### `XiYuanBatchOp.new(config?)`
创建批处理实例。

**配置选项**:
- `max_concurrent` (number): 最大并发数
- `retry_count` (number): 重试次数
- `retry_delay` (number): 重试延迟

##### `batch:add_batch(operation, items, handler)`
添加批量操作。

##### `batch:add_operation(operation, item, handler)`
添加单个操作。

##### `batch:execute()`
执行所有操作。

##### `batch:cancel()`
取消执行。

##### `batch:get_progress()`
获取执行进度。

##### `batch:on_progress(callback)`
设置进度回调。

---

## 6. 调度器

### XiYuanScheduler

任务调度器。

```lua
local XiYuanScheduler = require("xiyan.schedule.XiYuanScheduler")
```

#### 方法

##### `XiYuanScheduler.new(config?)`
创建调度器实例。

##### `scheduler:add_task(task)`
添加任务。

##### `scheduler:add_periodic(task, interval)`
添加周期任务。

##### `scheduler:add_cron(task, cron_expr)`
添加 Cron 任务。

##### `scheduler:remove_task(task_id)`
移除任务。

##### `scheduler:start()`
启动调度器。

##### `scheduler:stop()`
停止调度器。

##### `scheduler:pause()`
暂停调度器。

##### `scheduler:resume()`
恢复调度器。

---

## 7. 队列

### XiYuanQueue

优先级队列。

```lua
local XiYuanQueue = require("xiyan.queue.XiYuanQueue")
```

#### 常量

| 常量 | 说明 |
|------|------|
| `XiYuanQueue.MODE.FIFO` | 先进先出 |
| `XiYuanQueue.MODE.LIFO` | 后进先出 |
| `XiYuanQueue.MODE.PRIORITY` | 优先级模式 |

#### 方法

##### `XiYuanQueue.new(config?)`
创建队列实例。

##### `queue:enqueue(item, priority?)`
入队。

##### `queue:dequeue()`
出队。

##### `queue:peek()`
查看队首元素。

##### `queue:size()`
获取队列大小。

##### `queue:is_empty()`
检查队列是否为空。

##### `queue:clear()`
清空队列。

##### `queue:get_stats()`
获取队列统计。

---

## 8. 缓存与同步

### XiYuanCache (ext.bindings.db)

> 缓存模块已迁移至 Rust，Lua 侧通过 `require("ext.bindings.db")` 访问。

#### 常量

| 常量 | 说明 |
|------|------|
| `XiYuanCache.EVICT.LRU` | 最近最少使用 |
| `XiYuanCache.EVICT.LFU` | 最不经常使用 |
| `XiYuanCache.EVICT.FIFO` | 先进先出 |
| `XiYuanCache.EVICT.TTL` | 基于 TTL |

#### 方法

##### `XiYuanCache.new(config?)`
创建缓存实例。

**配置选项**:
- `max_size` (number): 最大条目数
- `eviction` (string): 淘汰策略
- `ttl` (number): 默认 TTL (秒)
- `persistent` (boolean): 持久化

##### `cache:set(key, value, ttl?)`
设置缓存值。

##### `cache:get(key)`
获取缓存值。

##### `cache:has(key)`
检查键是否存在。

##### `cache:delete(key)`
删除缓存项。

##### `cache:clear()`
清空缓存。

##### `cache:get_stats()`
获取缓存统计。

##### `cache:tags(tag, keys?)`
标签管理。

##### `cache:invalidate_tag(tag)`
使标签失效。

---

### XiYuanSync

多端同步引擎。

```lua
local XiYuanSync = require("xiyan.sync.XiYuanSync")
```

#### 常量

| 常量 | 说明 |
|------|------|
| `XiYuanSync.CONFLICT.LOCAL_WINS` | 本地优先 |
| `XiYuanSync.CONFLICT.REMOTE_WINS` | 远程优先 |
| `XiYuanSync.CONFLICT.MANUAL` | 手动解决 |
| `XiYuanSync.CONFLICT.MERGE` | 合并 |
| `XiYuanSync.CONFLICT.TIMESTAMP` | 时间戳优先 |

#### 方法

##### `XiYuanSync.new(config?)`
创建同步引擎实例。

##### `sync:add_device(device_info)`
添加设备。

##### `sync:remove_device(device_id)`
移除设备。

##### `sync:sync()`
执行同步。

##### `sync:sync_folder(folder_id)`
同步文件夹。

##### `sync:set_conflict_strategy(strategy)`
设置冲突解决策略。

##### `sync:get_status()`
获取同步状态。

##### `sync:get_conflicts()`
获取冲突列表。

##### `sync:resolve_conflict(conflict_id, resolution)`
解决冲突。

---

### XiYuanOffline

离线队列管理。

```lua
local XiYuanOffline = require("xiyan.offline.XiYuanOffline")
```

#### 方法

##### `XiYuanOffline.new(config?)`
创建离线队列实例。

##### `offline:is_online()`
检查网络状态。

##### `offline:add_operation(operation)`
添加离线操作。

##### `offline:sync()`
同步离线操作。

##### `offline:get_pending()`
获取待处理操作。

##### `offline:clear()`
清空队列。

##### `offline:get_stats()`
获取队列统计。

---

## 9. 数据导入导出

### XiYuanImporter

数据导入引擎。

```lua
local XiYuanImporter = require("xiyan.io.XiYuanImporter")
```

#### 常量

| 常量 | 说明 |
|------|------|
| `XiYuanImporter.FORMAT.AUTO` | 自动检测 |
| `XiYuanImporter.FORMAT.EML` | EML 格式 |
| `XiYuanImporter.FORMAT.MBOX` | MBOX 格式 |
| `XiYuanImporter.FORMAT.CSV` | CSV 格式 |
| `XiYuanImporter.FORMAT.JSON` | JSON 格式 |
| `XiYuanImporter.FORMAT.VCF` | VCF 格式 |
| `XiYuanImporter.FORMAT.ICS` | ICS 格式 |

| 常量 | 说明 |
|------|------|
| `XiYuanImporter.MODE.MERGE` | 合并（跳过重复） |
| `XiYuanImporter.MODE.REPLACE` | 替换 |
| `XiYuanImporter.MODE.UPDATE` | 更新 |

#### 方法

##### `XiYuanImporter.new(config?)`
创建导入器实例。

##### `importer:detect_format(source)`
检测格式。

##### `importer:import(source, format?, mode?)`
导入数据。

##### `importer:import_batch(sources, format?, mode?)`
批量导入。

##### `importer:validate(source, format)`
验证数据。

##### `importer:on_progress(callback)`
设置进度回调。

---

### XiYuanExporter

数据导出引擎。

```lua
local XiYuanExporter = require("xiyan.io.XiYuanExporter")
```

#### 常量

| 常量 | 说明 |
|------|------|
| `XiYuanExporter.FORMAT.JSON` | JSON 格式 |
| `XiYuanExporter.FORMAT.CSV` | CSV 格式 |
| `XiYuanExporter.FORMAT.MBOX` | MBOX 格式 |
| `XiYuanExporter.FORMAT.EML` | EML 格式 |
| `XiYuanExporter.FORMAT.HTML` | HTML 格式 |
| `XiYuanExporter.FORMAT.VCF` | VCF 格式 |
| `XiYuanExporter.FORMAT.ICS` | ICS 格式 |

| 常量 | 说明 |
|------|------|
| `XiYuanExporter.MODE.SINGLE` | 单文件 |
| `XiYuanExporter.MODE.MULTIPLE` | 多文件 |
| `XiYuanExporter.MODE.ZIP` | ZIP 压缩 |

#### 方法

##### `XiYuanExporter.new(config?)`
创建导出器实例。

##### `exporter:export(mails, format, mode?)`
导出数据。

##### `exporter:export_to_file(mails, format, path)`
导出到文件。

##### `exporter:export_batch(mails_list, format, output_dir)`
批量导出。

##### `exporter:on_progress(callback)`
设置进度回调。

---

## 10. 性能优化

### XiYuanCacheOptimizer

缓存优化器。

```lua
local XiYuanCacheOptimizer = require("xiyan.optimize.XiYuanCacheOptimizer")
```

#### 方法

##### `XiYuanCacheOptimizer.new(config?)`
创建优化器实例。

##### `optimizer:record_hit(key)`
记录缓存命中。

##### `optimizer:record_miss()`
记录缓存未命中。

##### `optimizer:get_hit_rate()`
获取命中率。

##### `optimizer:get_hotspots(limit?)`
获取热点键。

##### `optimizer:get_stats()`
获取统计数据。

##### `optimizer:compress(data)`
压缩数据。

##### `optimizer:warmup(cache, count?)`
预热缓存。

##### `optimizer:get_recommendations()`
获取优化建议。

---

### XiYuanConnectionPool

连接池管理。

```lua
local XiYuanConnectionPool = require("xiyan.optimize.XiYuanConnectionPool")
```

#### 方法

##### `XiYuanConnectionPool.new(config)`
创建连接池实例。

##### `pool:acquire(timeout?)`
获取连接。

##### `pool:release(connection)`
释放连接。

##### `pool:prewarm(count?)`
预热连接池。

##### `pool:cleanup_idle()`
清理空闲连接。

##### `pool:health_check()`
执行健康检查。

##### `pool:close()`
关闭连接池。

##### `pool:get_stats()`
获取统计信息。

---

### XiYuanBatchOptimizer

批处理优化器。

```lua
local XiYuanBatchOptimizer = require("xiyan.optimize.XiYuanBatchOptimizer")
```

#### 方法

##### `XiYuanBatchOptimizer.new(config?)`
创建优化器实例。

##### `optimizer:add_read(key, callback?)`
添加读取操作。

##### `optimizer:add_write(key, value, callback?)`
添加写入操作。

##### `optimizer:add_delete(key, callback?)`
添加删除操作。

##### `optimizer:add_update(key, updater, callback?)`
添加更新操作。

##### `optimizer:flush()`
执行所有待处理操作。

##### `optimizer:get_efficiency_score()`
获取效率评分。

##### `optimizer:get_recommendations()`
获取优化建议。

---

## 11. 测试框架

### XiYuanTestRunner

测试运行器。

```lua
local XiYuanTestRunner = require("xiyan.qa.XiYuanTestRunner")
```

#### 方法

##### `XiYuanTestRunner.new(config?)`
创建测试运行器实例。

##### `runner:run(paths)`
运行测试。

##### `runner:discover(paths)`
发现测试文件。

##### `runner:get_failures()`
获取失败测试列表。

##### `runner:get_pass_rate()`
获取通过率。

##### `runner:is_success()`
检查是否全部通过。

##### `runner:to_tap()`
生成 TAP 格式输出。

##### `runner:to_junit()`
生成 JUnit XML 输出。

---

### XiYuanCoverage

代码覆盖率工具。

```lua
local XiYuanCoverage = require("xiyan.qa.XiYuanCoverage")
```

#### 方法

##### `XiYuanCoverage.new(config?)`
创建覆盖率工具实例。

##### `coverage:start()`
开始跟踪。

##### `coverage:stop()`
停止跟踪。

##### `coverage:analyze_file(file)`
分析文件。

##### `coverage:calculate()`
计算覆盖率。

##### `coverage:check_threshold()`
检查覆盖率阈值。

##### `coverage:report(format?)`
生成报告。

##### `coverage:save(file, format?)`
保存报告。

---

## 12. 插件系统

### XiYuanPlugin (ext.bindings.plugin)

> 插件模块已迁移，Lua 侧通过 `require("ext.bindings.plugin")` 访问（尚未注册，pcall 降级）。

#### 方法

##### `XiYuanPlugin.new(config?)`
创建插件管理器实例。

##### `plugin:load(plugin_path)`
加载插件。

##### `plugin:unload(plugin_id)`
卸载插件。

##### `plugin:enable(plugin_id)`
启用插件。

##### `plugin:disable(plugin_id)`
禁用插件。

##### `plugin:list()`
列出所有插件。

##### `plugin:search(query)`
搜索插件。

##### `plugin:install(plugin_id)`
安装插件。

##### `plugin:uninstall(plugin_id)`
卸载插件。

---

## 错误代码

| 代码 | 说明 |
|------|------|
| `E_CONFIG_INVALID` | 无效配置 |
| `E_CONNECT_FAILED` | 连接失败 |
| `E_AUTH_FAILED` | 认证失败 |
| `E_NOT_FOUND` | 资源未找到 |
| `E_PERMISSION_DENIED` | 权限拒绝 |
| `E_TIMEOUT` | 操作超时 |
| `E_VALIDATION_FAILED` | 验证失败 |

---

## 类型定义

### Mail

邮件对象结构。

```lua
---@class Mail
---@field id string 邮件 ID
---@field message_id string 消息 ID
---@field subject string 主题
---@field from string 发件人
---@field to string[] 收件人
---@field cc string[] 抄送
---@field bcc string[] 密送
---@field date number 时间戳
---@field body string 正文
---@field html string HTML 正文
---@field attachments Attachment[] 附件
---@field flags string[] 标志
---@field labels string[] 标签
```

### Account

账户配置。

```lua
---@class Account
---@field id string 账户 ID
---@field email string 邮箱地址
---@field imap_host string IMAP 主机
---@field imap_port number IMAP 端口
---@field smtp_host string SMTP 主机
---@field smtp_port number SMTP 端口
---@field username string 用户名
---@field password string 密码
---@field encrypted boolean 是否加密存储
```

---

## 13. 通知系统

### XiYuanNotify

统一通知系统模块，整合了通知定义、管理器、桌面通知功能。

**路径**: `src/xiyan/ui/XiYuanNotify.lua`

**常量**:

```lua
-- 通知类型
XiYuanNotify.TYPE = {
    -- 通用类型
    INFO = "info",
    SUCCESS = "success",
    WARNING = "warning",
    ERROR = "error",
    SYSTEM = "system",

    -- 邮件相关类型
    NEW_MAIL = "new_mail",
    REPLY = "reply",
    FORWARD = "forward",
    MENTION = "mention",
    IMPORTANT = "important",
    SCHEDULED = "scheduled",
    SYNC_COMPLETE = "sync_complete",
    SYNC_ERROR = "sync_error",
    SEND_COMPLETE = "send_complete",
    SEND_FAILED = "send_failed",
    QUOTA_WARNING = "quota_warning",
    SECURITY_ALERT = "security_alert",
}

-- 通知优先级
XiYuanNotify.PRIORITY = {
    LOW = 0,
    NORMAL = 1,
    HIGH = 2,
    URGENT = 3
}

-- 通知渠道
XiYuanNotify.CHANNEL = {
    TOAST = "toast",
    BANNER = "banner",
    BADGE = "badge",
    DOCK = "dock",
    SOUND = "sound",
    EMAIL = "email",
    DESKTOP = "desktop",
}

-- 免打扰预设
XiYuanNotify.DND_PRESET = {
    OFF = "off",
    SLEEP = "sleep",      -- 22:00 - 8:00
    MEETING = "meeting",
    FOCUS = "focus",
    CUSTOM = "custom",
}

-- 聚合策略
XiYuanNotify.AGGREGATION = {
    NONE = "none",
    SENDER = "sender",
    THREAD = "thread",
    TIME = "time",
}

-- 桌面后端
XiYuanNotify.BACKEND = {
    LIBNOTIFY = "libnotify",    -- Linux
    DUNST = "dunst",            -- Linux
    KDE_NOTIFY = "kde_notify",  -- KDE
    GNOME_NOTIFY = "gnome_notify", -- GNOME
    MACOS = "macos",
    WINDOWS = "windows",
    TERMINAL = "terminal",
}
```

**创建实例**:

```lua
local M = require("XiYuanNotify")
local notify = M.new({
    enabled = true,
    sound_enabled = true,
    quiet_hours_enabled = false,
    quiet_hours_start = 22,
    quiet_hours_end = 8,
    aggregation = {
        enabled = true,
        strategy = M.AGGREGATION.SENDER,
        time_window = 300,
    },
})
```

**常用方法**:

| 方法 | 说明 |
|------|------|
| `notify:notify(data)` | 发送通知 |
| `notify:notify_new_mail(mail)` | 发送新邮件通知 |
| `notify:notify_success(title, body)` | 发送成功通知 |
| `notify:notify_error(title, body)` | 发送错误通知 |
| `notify:notify_sync_complete(count)` | 发送同步完成通知 |
| `notify:notify_quota_warning(percent)` | 发送配额警告 |
| `notify:get(id)` | 获取通知 |
| `notify:list(options)` | 列出通知 |
| `notify:mark_read(id)` | 标记已读 |
| `notify:mark_all_read()` | 标记全部已读 |
| `notify:dismiss(id)` | 忽略通知 |
| `notify:clear()` | 清空通知 |
| `notify:get_unread_count()` | 获取未读数 |
| `notify:set_dnd(preset, start, end)` | 设置免打扰 |
| `notify:set_contacts(contacts)` | 设置联系人 |
| `notify:enable_channel(channel)` | 启用渠道 |
| `notify:disable_channel(channel)` | 禁用渠道 |
| `notify:get_stats()` | 获取统计 |
| `notify:on(event, callback)` | 注册事件回调 |
| `notify:start()` | 启动 |
| `notify:stop()` | 停止 |

**邮件通知快捷方法**:

```lua
-- 新邮件通知
notify:notify_new_mail({
    from = "sender@example.com",
    from_name = "发件人",
    subject = "邮件主题",
    uid = "123",
    thread_id = "456",
    flags = {urgent = true},  -- 可选，标记紧急
})

-- 从模板创建
local data = M.from_template(M.TYPE.NEW_MAIL, {
    sender = "test@example.com",
    subject = "测试主题",
})
notify:notify(data)
```

**免打扰设置**:

```lua
-- 睡眠模式 (22:00 - 8:00)
notify:set_dnd(M.DND_PRESET.SLEEP)

-- 自定义时段
notify:set_dnd(M.DND_PRESET.CUSTOM, 14, 18)

-- 关闭免打扰
notify:set_dnd(M.DND_PRESET.OFF)
```

**聚合配置**:

```lua
notify:update_config({
    aggregation = {
        enabled = true,
        strategy = M.AGGREGATION.SENDER,  -- 按发件人聚合
        time_window = 300,  -- 5分钟内聚合
    }
})
```

**完整示例**:

```lua
local M = require("XiYuanNotify")
local notify = M.new()

-- 启用桌面通知
notify:enable_channel(M.CHANNEL.DESKTOP)
notify:enable_channel(M.CHANNEL.SOUND)

-- 设置联系人
notify:set_contacts({
    {email = "friend@example.com", name = "好友"},
})

-- 注册事件
notify:on("notification", function(n)
    print("收到通知:", n.title, n.body)
end)

-- 发送新邮件通知
notify:notify_new_mail({
    from = "test@example.com",
    from_name = "测试用户",
    subject = "这是一封测试邮件",
    uid = "123",
})

-- 发送错误通知
notify:notify_error("同步失败", "连接超时")

-- 获取未读数
print("未读:", notify:get_unread_count())

-- 标记全部已读
notify:mark_all_read()
```

**桌面后端**:
- Linux: libnotify (notify-send), dunstify, KDE kdialog, GNOME notify-send
- macOS: osascript
- Windows: PowerShell ToastNotification
- 终端: 回退为打印输出

---

## 14. Rust 宿主 API

Rust 宿主通过 `flutter_rust_bridge` 和 `mlua` 暴露两组 API：面向 Flutter 前端的 Dart FFI 接口，以及面向 Lua 逻辑层的 `ext.*` 全局函数。

### 14.1 Flutter Bridge API (api/)

**路径**: `rust/src/api/`

```rust
// 存储 API — 邮件 CRUD
pub fn api_fetch_inbox(account_id: String) -> Vec<MailMetadata>
pub fn api_fetch_mail(mail_id: String) -> Option<MailEnvelope>
pub fn api_send_mail(account_id: String, mail: MailInput) -> Result<String>
pub fn api_search_mails(account_id: String, query: String) -> Vec<MailMetadata>
pub fn api_account_info(account_id: String) -> Option<AccountInfo>

// 事件 API — Flutter ↔ Rust 双向通信
pub fn api_event_poll(since: u64) -> Vec<Event>
pub fn api_event_publish(event_type: String, payload: Vec<u8>)

// Canvas API — Pixel Canvas 渲染
pub fn api_canvas_create(width: u32, height: u32) -> CanvasHandle
pub fn api_canvas_draw_pixel(handle: CanvasHandle, x: u32, y: u32, color: u32)
pub fn api_canvas_render(handle: CanvasHandle) -> Vec<u8>
```

### 14.2 Lua 扩展 API (ext.*)

Rust 宿主向 Lua 沙箱注册的全局函数，Lua 逻辑层通过 `ext.*` 调用。

#### ext.mime

```lua
-- MIME 编解码 (由 rust/src/mime/ 实现)
ext.mime.base64_encode(data) -> string
ext.mime.base64_decode(encoded) -> string
ext.mime.qp_encode(data) -> string
ext.mime.qp_decode(encoded) -> string
ext.mime.parse_mime(raw) -> table
ext.mime.build_mime(parts) -> string
ext.mime.format_date(ts) -> string
ext.mime.parse_content_type(header) -> table
```

#### ext.spell

```lua
-- 拼写检查 (由 rust/src/spell/ 实现)
ext.spell.init(lang) -> boolean
ext.spell.check(word) -> boolean
ext.spell.suggest(word, max) -> table
ext.spell.add_word(word)
ext.spell.remove_word(word)
```

#### ext.crypto

```lua
-- E2EE 密钥管理 (由 rust/src/crypto/ 实现)
ext.crypto.generate_keypair() -> table
ext.crypto.store_key(id, key_data)
ext.crypto.get_key(id) -> table
ext.crypto.delete_key(id)
ext.crypto.list_keys() -> table
ext.crypto.lock(password)
ext.crypto.unlock(password) -> boolean
ext.crypto.derive_key(password, salt) -> string
ext.crypto.gen_symmetric() -> string
```

#### ext.e2ee

```lua
-- E2EE 协议 (由 rust/src/e2ee/ 实现)
ext.e2ee.create_session() -> table
ext.e2ee.close_session(session_id)
ext.e2ee.encrypt(session_id, plaintext) -> string
ext.e2ee.decrypt(session_id, ciphertext) -> string
```

#### ext.rule

```lua
-- 规则引擎 (由 rust/src/rule/ 实现)
ext.rule.add_rule(rule) -> string
ext.rule.remove_rule(id)
ext.rule.get_rules() -> table
ext.rule.set_enabled(id, enabled)
ext.rule.evaluate(rule, context) -> boolean
ext.rule.execute(rule, context) -> table
```

#### ext.offline

```lua
-- 离线队列 (由 rust/src/offline/ 实现)
ext.offline.enqueue(op) -> string
ext.offline.dequeue() -> table
ext.offline.peek() -> table
ext.offline.size() -> number
ext.offline.clear()
```

#### ext.cleanup

```lua
-- 清理向导 (由 rust/src/cleanup/ 实现)
ext.cleanup.analyze() -> table
ext.cleanup.wizard_steps() -> table
ext.cleanup.execute(step)
```

#### ext.webdav

```lua
-- WebDAV 同步 (由 rust/src/webdav/ 实现)
ext.webdav.client_new(config) -> table
ext.webdav.propfind(client, path, depth) -> table
ext.webdav.get(client, path) -> string
ext.webdav.put(client, path, data)
ext.webdav.delete(client, path)
```

#### ext.platform

```lua
-- 跨平台抽象 (由 rust/src/platform/ 实现)
ext.platform.temp_dir() -> string
ext.platform.config_dir() -> string
ext.platform.data_dir() -> string
ext.platform.cache_dir() -> string
ext.platform.home_dir() -> string
ext.platform.os_name() -> string
ext.platform.os_version() -> string
ext.platform.arch() -> string
```

#### ext.bayes

```lua
-- 贝叶斯垃圾过滤 (由 rust/src/bayes.rs 实现)
ext.bayes.train(text, is_spam)
ext.bayes.classify(text) -> number  -- 0.0 ~ 1.0
ext.bayes.save(path)
ext.bayes.load(path) -> boolean
```

#### ext.vault

```lua
-- 加密保险库 (由 rust/src/vault.rs 实现)
ext.vault.init(password) -> boolean
ext.vault.store(key, value)
ext.vault.get(key) -> string
ext.vault.delete(key)
ext.vault.export(password) -> string
ext.vault.import(data, password) -> boolean
```

#### ext.watchdog

```lua
-- 健康监控 (由 rust/src/watchdog.rs 实现)
ext.watchdog.heartbeat()
ext.watchdog.status() -> table
ext.watchdog.trigger(component)
```

---

## 许可

本 API 文档采用 AGPLv3 许可证。

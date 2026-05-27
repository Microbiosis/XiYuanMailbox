# XiYuan Mailbox API 文档

**版本**: V3.5.2 "Pearl"
**最后更新**: 2026-05-26

---

## 目录

1. [Rust 宿主 API (ext.*)](#1-rust-宿主-api-ext)
2. [Flutter Bridge API](#2-flutter-bridge-api)
3. [Lua 垫片层](#3-lua-垫片层)
4. [错误代码](#错误代码)

---

## 1. Rust 宿主 API (ext.*)

Rust 宿主通过 `mlua` 向 Lua 沙箱注册全局函数，Lua 逻辑层通过 `ext.*` 或 `require("ext.bindings.*")` 调用。

### ext.bindings.mail — 邮件协议引擎

IMAP/SMTP/POP3 协议引擎，由 `rust/src/protocol/` 实现。

```lua
local mail = require("ext.bindings.mail")

mail.connect(config)          → session_id    -- 连接邮件服务器
mail.disconnect(session_id)   → void          -- 断开连接
mail.fetch(session_id, folder, opts?)  → list -- 获取邮件列表
mail.send(session_id, envelope)  → void       -- 发送邮件
mail.search(session_id, query)   → list       -- 搜索邮件
mail.set_flags(session_id, ids, flags) → void -- 修改邮件标志
mail.sync(session_id, folder)  → void         -- 同步文件夹
```

### ext.bindings.mime — MIME 编解码

由 `rust/src/mime/` 实现。

```lua
local mime = require("ext.bindings.mime")

mime.base64_encode(data)        → string
mime.base64_decode(encoded)     → string
mime.qp_encode(data)            → string
mime.qp_decode(encoded)         → string
mime.parse_mime(raw)            → table
mime.build_mime(parts)          → string
mime.format_date(ts)            → string
mime.parse_content_type(header) → table
mime.hex_encode(data)           → string
mime.hex_decode(encoded)        → string
mime.base32_encode(data)        → string
mime.base32_decode(encoded)     → string
```

### ext.bindings.spell — 拼写检查

由 `rust/src/spell/` 实现。

```lua
local spell = require("ext.bindings.spell")

spell.init(lang)            → boolean
spell.check(word)           → boolean
spell.suggest(word, max?)   → table
spell.add_word(word)        → void
spell.remove_word(word)     → void
spell.check_text(text)      → table    -- 返回 [{word, suggestions}]
spell.add_words(list)       → void
spell.remove_words(list)    → void
spell.list_languages()      → table
spell.get_dict_info(lang)   → table
```

### ext.bindings.crypto — E2EE 密钥管理

由 `rust/src/crypto/` 实现。

```lua
local crypto = require("ext.bindings.crypto")

crypto.generate_keypair()          → table
crypto.store_key(id, key_data)     → void
crypto.get_key(id)                 → table
crypto.delete_key(id)              → void
crypto.list_keys()                 → table
crypto.lock(password)              → void
crypto.unlock(password)            → boolean
crypto.derive_key(password, salt)  → string
crypto.gen_symmetric()             → string
crypto.export_key(id, format?)     → string
crypto.import_key(data, format?)   → table
crypto.sign(data, key_id)          → string
crypto.verify(data, sig, key_id)   → boolean
```

### ext.bindings.e2ee — E2EE 协议

由 `rust/src/e2ee/` 实现。

```lua
local e2ee = require("ext.bindings.e2ee")

e2ee.create_session(recipient_pubkey?)  → table
e2ee.close_session(session_id)          → void
e2ee.encrypt(session_id, plaintext)     → string
e2ee.decrypt(session_id, ciphertext)    → string
e2ee.get_session_info(session_id)       → table
```

### ext.bindings.rule — 规则引擎

由 `rust/src/rule/` 实现。

```lua
local rule = require("ext.bindings.rule")

rule.add_rule(rule_table)       → string (id)
rule.remove_rule(id)            → void
rule.get_rules()                → table
rule.set_enabled(id, enabled)   → void
rule.evaluate(rule, context)    → boolean
rule.execute(rule, context)     → table
rule.update_rule(id, rule)      → void
rule.get_rule(id)               → table
rule.import_rules(rules)        → void
rule.export_rules()             → table
rule.test_rule(rule, context)   → table
rule.get_stats()                → table
rule.reset_stats()              → void
rule.clear_rules()              → void
```

### ext.bindings.offline — 离线队列

由 `rust/src/offline/` 实现。

```lua
local offline = require("ext.bindings.offline")

offline.enqueue(op)     → string (id)
offline.dequeue()       → table
offline.peek()          → table
offline.size()          → number
offline.clear()         → void
offline.sync()          → table    -- 同步所有待处理操作
offline.get_stats()     → table
```

### ext.bindings.cleanup — 清理向导

由 `rust/src/cleanup/` 实现。

```lua
local cleanup = require("ext.bindings.cleanup")

cleanup.analyze(options?)       → table
cleanup.wizard_steps()          → table
cleanup.execute(step)           → table
cleanup.get_suggestions()       → table
```

### ext.bindings.webdav — WebDAV 同步

由 `rust/src/webdav/` 实现。

```lua
local webdav = require("ext.bindings.webdav")

webdav.client_new(config)               → table
webdav.propfind(client, path, depth?)    → table
webdav.get(client, path)                → string
webdav.put(client, path, data)          → void
webdav.sync_push(src, dst)              → void
webdav.sync_pull(src, dst)              → void
```

### ext.bindings.platform — 跨平台抽象

由 `rust/src/platform/` 实现，6 个子模块。

```lua
local platform = require("ext.bindings.platform")

-- fs: 文件系统操作
platform.fs.exists(path)            → boolean
platform.fs.mkdir(path)             → void
platform.fs.remove(path)            → void
platform.fs.list_dir(path)          → table
platform.fs.file_size(path)         → number
platform.fs.file_mtime(path)        → number
platform.fs.cwd()                   → string

-- path: 路径工具
platform.path.normalize(path)       → string
platform.path.join(...)             → string
platform.path.dirname(path)         → string
platform.path.basename(path)        → string
platform.path.extension(path)       → string
platform.path.sep()                 → string
platform.path.eol()                 → string

-- dirs: 系统目录
platform.dirs.home()                → string
platform.dirs.data()                → string
platform.dirs.config()              → string
platform.dirs.cache()               → string
platform.dirs.temp()                → string
platform.dirs.log()                 → string

-- system: 系统信息
platform.system.os_name()           → string
platform.system.arch()              → string
platform.system.cpu_count()         → number
platform.system.hostname()          → string
platform.system.username()          → string
platform.system.pid()               → number

-- desktop: 桌面交互
platform.desktop.open_url(url)      → void
platform.desktop.open_file_manager(path) → void
platform.desktop.open_terminal(path) → void

-- env: 环境变量
platform.env.get(key)               → string
platform.env.set(key, value)        → void
```

### ext.bindings.db — 数据库 (KV + 全文搜索)

由 `rust/src/storage/` 实现 (redb + tantivy)。

```lua
local db = require("ext.bindings.db")

db.open(path)                       → handle
db.close(handle)                    → void
db.get(handle, key)                 → string
db.set(handle, key, value)          → void
db.delete(handle, key)              → void
db.list(handle, prefix?)            → table
db.search(handle, query)            → table    -- tantivy 全文搜索
```

### ext.bindings.config — 配置管理

由 `rust/src/config/` 实现。

```lua
local config = require("ext.bindings.config")

config.load(path?)                  → table
config.save(cfg, path?)             → void
config.get(key)                     → value
config.set(key, value)              → void
config.merge(override)              → table
config.validate(cfg)                → boolean, errors
```

### ext.bindings.log — 日志系统

由 `rust/src/log/` 实现。

```lua
local log = require("ext.bindings.log")

log.init(config_table)              → void
log.debug(msg)                      → void
log.info(msg)                       → void
log.warn(msg)                       → void
log.error(msg)                      → void
log.fatal(msg)                      → void
log.set_level(level)                → void
```

### ext.bindings.encoding — 编码工具

由 `rust/src/mime/` 实现。

```lua
local encoding = require("ext.bindings.encoding")

encoding.base64_encode(data)        → string
encoding.base64_decode(encoded)     → string
encoding.base32_encode(data)        → string
encoding.base32_decode(encoded)     → string
encoding.base16_encode(data)        → string
encoding.base16_decode(encoded)     → string
encoding.url_encode(str)            → string
encoding.url_decode(str)            → string
encoding.html_encode(str)           → string
encoding.html_decode(str)           → string
encoding.punycode_encode(str)       → string
encoding.punycode_decode(str)       → string
```

### ext.bindings.maildir — Maildir 存储

由 `rust/src/maildir/` 实现。

```lua
local maildir = require("ext.bindings.maildir")

maildir.create(root, folder)        → void
maildir.delete(root, folder)        → void
maildir.list(root, folder)          → table
maildir.read(root, folder, id)      → string
maildir.write(root, folder, msg)    → string (id)
maildir.remove(root, folder, id)    → void
maildir.move(root, from, to, id)    → void
```

### ext.bindings.mbox — MBOX 解析

由 `rust/src/mbox/` 实现。

```lua
local mbox = require("ext.bindings.mbox")

mbox.parse(content)                 → table
mbox.parse_file(path)               → table
mbox.is_mbox(content)               → boolean
mbox.extract_address(line)          → string
mbox.clean_body(body)               → string
mbox.count_mails(content)           → number
```

### ext.bindings.feed — 插件订阅源

由 `rust/src/feed.rs` 实现。

```lua
local feed = require("ext.bindings.feed")

feed.fetch(url)                     → table
feed.parse(xml)                     → table
```

### ext.bindings.ai — AI/LLM 客户端

由 `rust/src/ai.rs` 实现。

```lua
local ai = require("ext.bindings.ai")

ai.chat(prompt, config?)            → string
ai.summarize(text)                  → string
ai.classify(text, categories)       → string
```

### ext.bindings.event — 事件系统

由 `rust/src/event_lua.rs` 实现。

```lua
local event = require("ext.bindings.event")

event.on(event_type, callback)      → void
event.off(event_type, callback)     → void
event.emit(event_type, payload)     → void
```

---

## 2. Flutter Bridge API

Rust 宿主通过 `flutter_rust_bridge` 向 Flutter 暴露类型安全的 FFI 接口。

**路径**: `rust/src/api.rs`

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

---

## 3. Lua 垫片层

Lua 层已收缩为 6 个薄垫片文件 (238 行)，通过 `require("ext.bindings.*")` 转发到 Rust。

```lua
-- 垫片层入口
require("xiyan.core")      -- 聚合 config, log, event, platform 等
require("xiyan.crypto")    -- 聚合 crypto, e2ee, pgp 等
require("xiyan.service")   -- 聚合 mail, rule, offline 等
require("xiyan.storage")   -- 聚合 db, maildir 等
```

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

## 许可

本 API 文档采用 AGPLv3 许可证。

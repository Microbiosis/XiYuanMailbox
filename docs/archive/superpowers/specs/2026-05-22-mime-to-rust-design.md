# MIME 编解码/解析模块迁移至 Rust 设计规范

> **已归档**（2026-12-12）：「2026-05 的 MIME 编解码/解析模块迁移至 Rust 设计」已完成，结论已被当前实现取代。文中数字与结构为当时状态，不代表现状。
> **现状入口**：[架构与模块](../../../ARCHITECTURE.md) ｜ [文档状态](../../../DOC_INVENTORY.md)

**版本**: V1.0  
**日期**: 2026-05-22  
**关联**: 平台层迁移规范 (2026-05-22), ARCHITECTURE.md V3.5.0  
**优先级**: 高（后续模块迁移清单 #1）

---

## 1. 问题陈述

### 1.1 现状

`src/xiyan/protocol/` 下的 MIME 处理由两个 Lua 文件实现：

| 文件 | 行数 | 职责 |
|------|------|------|
| `XiYuanMIME.lua` | 908 | 解析 (parse)、编码 (base64/QP)、Multipart 拆分、Content-Type 解析 |
| `XiYuanMIMEBuilder.lua` | 245 | 消息组装 (build)、附件添加、boundary 生成 |

2 个业务调用方：
- `src/xiyan/service/XiYuanMail.lua` — `parse()` / `build()` / `qp_decode()`
- `src/xiyan/service/XiYuanAccount.lua` — `parse()` / `get_content_by_type()` / `build()`

### 1.2 核心问题

**所有编解码和二进制解析在纯 Lua 中逐字节处理**：

- **Base64**: 逐字节查表 + `table.insert` + `table.concat`，O(n²) 字符串拼接
- **Quoted-Printable**: 逐字符 `string.format("=%02X", byte)` 开销大
- **Multipart 边界搜索**: `string.find` 在线性文本中搜索二进制边界，大附件时耗时可观
- **代码重复**: `XiYuanMIMEBuilder` 内部重复实现了 `_base64_encode` / `_quoted_printable_encode`

### 1.3 Rust 侧现有能力

`rust/src/base64.rs` 仅有 `encode(&[u8]) -> String`，无线段换行、无 decode。Qutoted-Printable 和 MIME 解析能力为零。

---

## 2. 设计目标

1. **全部迁移**：XiYuanMIME.lua + XiYuanMIMEBuilder.lua 整体移入 Rust `mime/` 模块组
2. **统一 API**：暴露 `ext.mime.*` 扁平接口，调用方直接改用无需薄封装
3. **零新增依赖**：纯 Rust stdlib 实现 Base64/QP/Header 解析/Multipart 拆分
4. **与 Lua 版输出一致**：`parse()` 返回 table 结构与原版完全兼容

---

## 3. Rust 侧设计

### 3.1 模块结构

```
rust/src/mime/
├── mod.rs     — 注册 ext.mime.* 统一入口
├── encode.rs  — Base64 / Quoted-Printable 编解码
├── parse.rs   — Header 解析 / Multipart 边界拆分 / Content-Type 解析
└── build.rs   — MIME 消息组装
```

### 3.2 API 设计

所有函数通过 `ext.mime.*` 子表暴露给 Lua（与现有 ext.socket / ext.hash / ext.platform 等模块模式一致）：

#### encode.rs

| Lua 原方法 | Rust 函数 | 实现 |
|-----------|----------|------|
| `base64_encode(str, line_length)` | `mime_base64_encode` | 字节编码 + 76 字符换行 |
| `base64_decode(str)` | `mime_base64_decode` | 忽略空白 + 查表解码 |
| `quoted_printable_encode(str, line_length)` | `mime_qp_encode` | 非 ASCII/控制字符 → `=XX` |
| `quoted_printable_decode(str)` | `mime_qp_decode` | `=XX` → 原始字节，忽略软换行 |
| `encode_filename(name, charset)` | `mime_encode_filename` | RFC 2231 文件名编码 |
| `decode_filename(name)` | `mime_decode_filename` | RFC 2231 文件名解码 |

#### parse.rs

| Lua 原方法 | Rust 函数 | 实现 |
|-----------|----------|------|
| `parse(raw, opts)` | `mime_parse` | 主入口：拆分 headers/body → 递归解析 parts → 返回 Lua table |
| `parse_content_type(ct)` | `mime_parse_content_type` | 解析 `"text/plain; charset=utf-8"` → `{type, subtype, params}` |
| `decode_header_word(value)` | `mime_decode_header_word` | RFC 2047 `=?charset?B?xxx?=` 解码 |

#### build.rs

| Lua 原方法 | Rust 函数 | 实现 |
|-----------|----------|------|
| `build(message, opts)` | `mime_build` | 主入口：组装 headers + body + attachments → MIME 文本 |
| `format_content_type(ct)` | `mime_format_content_type` | `{type, subtype, params}` → `"text/plain; charset=utf-8"` |
| `format_date(ts)` | `mime_format_date` | Unix 时间戳 → RFC 2822 日期字符串 |

### 3.3 `parse()` 返回值结构

与当前 Lua 版完全一致：

```lua
-- 简单邮件
{ headers = {...}, body = "...", content_type = {...} }

-- Multipart 邮件
{
    headers = {...},
    content_type = { type = "multipart/mixed", params = {boundary = "..."} },
    parts = {
        { headers = {...}, body = "...", content_type = {...} },
        { headers = {...}, body = "...", content_type = {...},
          disposition = "attachment", filename = "..." },
    }
}
```

### 3.4 模块注册

```rust
// mod.rs
pub fn register(lua: &Lua) -> LuaResult<()> {
    let mime = lua.create_table()?;
    mime.set("base64_encode",      lua.create_function(encode::base64_encode)?)?;
    mime.set("base64_decode",      lua.create_function(encode::base64_decode)?)?;
    mime.set("qp_encode",          lua.create_function(encode::qp_encode)?)?;
    mime.set("qp_decode",          lua.create_function(encode::qp_decode)?)?;
    mime.set("encode_filename",    lua.create_function(encode::encode_filename)?)?;
    mime.set("decode_filename",    lua.create_function(encode::decode_filename)?)?;
    mime.set("parse",              lua.create_function(parse::parse)?)?;
    mime.set("parse_content_type", lua.create_function(parse::parse_content_type)?)?;
    mime.set("decode_header_word", lua.create_function(parse::decode_header_word)?)?;
    mime.set("build",              lua.create_function(build::build)?)?;
    mime.set("format_content_type",lua.create_function(build::format_content_type)?)?;
    mime.set("format_date",        lua.create_function(build::format_date)?)?;

    let ext: Table = lua.globals().get("ext")?;
    ext.set("mime", mime)?;
    lua.globals().set("ext", ext)?;
    Ok(())
}
```

注册为 `ext.mime.*` 子表，与现有 ext.socket / ext.hash / ext.platform 等模块模式一致。

### 3.5 废弃 base64.rs

- 删除 `rust/src/base64.rs`
- 更新 `vault.rs`、`webdav` 等模块中 `crate::base64::encode()` → `crate::mime::encode::base64_encode_bytes()`
- 新增 `pub(crate) base64_encode_bytes(data: &[u8]) -> String` 保持内部调用简洁

---

## 4. Lua 侧改动

### 4.1 删除

| 文件 | 原因 |
|------|------|
| `src/xiyan/protocol/XiYuanMIME.lua` (908行) | 全部迁移至 Rust |
| `src/xiyan/protocol/XiYuanMIMEBuilder.lua` (245行) | 全部迁移至 Rust |

### 4.2 调用方适配

#### `XiYuanMail.lua` (4处)

```lua
-- 改前                                  改后
MIME.parse(raw, options)          →  ext.mime.parse(raw, options)
MIME.build(message, options)      →  ext.mime.build(message, options)
MIME.quoted_printable_decode(c)   →  ext.mime.qp_decode(c)
MIME.build(message)               →  ext.mime.build(message)
```

#### `XiYuanAccount.lua` (3处)

```lua
MIME.parse(data.raw)              →  ext.mime.parse(data.raw)
MIME.build(message)               →  ext.mime.build(message)
MIME.get_content_by_type(p, t)    →  [提取为本地工具函数]
```

`get_content_by_type` 是纯 table 遍历（遍历 parts 树查找匹配的 content-type），从删除的 XiYuanMIME.lua 中提取为 XiYuanAccount.lua 内的本地函数。

---

## 5. 迁移步骤

### Step 1: Rust `mime/` 模块组（纯增量）

- [ ] 新建 `rust/src/mime/mod.rs` + 3 子模块
- [ ] 实现所有函数
- [ ] `lib.rs` 中添加 `pub mod mime`，在 `register_modules()` 中调用 `mime::register(lua)?;`
- [ ] `cargo test --lib`

### Step 2: 适配 Rust 侧 base64 引用

- [ ] 更新 `vault.rs`、`webdav` 中的 base64 调用
- [ ] 删除 `rust/src/base64.rs`
- [ ] 从 `lib.rs` 移除 `pub mod base64`
- [ ] `cargo test --lib`

### Step 3: Lua 侧切换

- [ ] 修改 `XiYuanMail.lua` (4处) + `XiYuanAccount.lua` (2处 + 添加本地函数)
- [ ] 删除 `XiYuanMIME.lua` + `XiYuanMIMEBuilder.lua`
- [ ] `cargo build`（include_dir! 重新嵌入）

### Step 4: 验证 + 文档

- [ ] 编写 Rust 侧 MIME 单元测试（覆盖 encode/decode roundtrip、parse multipart、build）
- [ ] 全量 `cargo test`
- [ ] 更新 `ARCHITECTURE.md`（模块表 28→28，base64→mime 替换）

---

## 6. 风险与缓解

| 风险 | 概率 | 缓解 |
|------|------|------|
| `parse()` 返回 table 结构与 Lua 版不一致 | 中 | 严格逐字段对比，单元测试覆盖 simple + multipart + nested |
| `build()` 空 body、多附件等边界条件行为不一致 | 中 | 回归测试覆盖两处调用方路径 |
| Base64/QP 编码与 Lua 版输出逐字节不对齐 | 低 | 使用 RFC 2045/2047 标准测试向量 |
| vault.rs/webdav 的 base64 调用路径遗漏 | 低 | Step 2 `cargo test` 全量通过 |

---

## 7. 代码量预估

| 操作 | 行数 |
|------|------|
| 新增 `mime/encode.rs` | ~200 |
| 新增 `mime/parse.rs` | ~400 |
| 新增 `mime/build.rs` | ~250 |
| 新增 `mime/mod.rs` | ~30 |
| 删除 `base64.rs` | -25 |
| 删除 `XiYuanMIME.lua` | -908 |
| 删除 `XiYuanMIMEBuilder.lua` | -245 |
| **净变化** | **~-300 行** |

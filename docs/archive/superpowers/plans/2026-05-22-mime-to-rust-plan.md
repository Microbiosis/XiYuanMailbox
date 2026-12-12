# MIME 编解码/解析模块迁移至 Rust 实现计划

> **已归档**（2026-12-12）：「2026-05 的 MIME 编解码/解析模块迁移至 Rust」已完成，结论已被当前实现取代。文中数字与结构为当时状态，不代表现状。
> **现状入口**：[架构与模块](../../../ARCHITECTURE.md) ｜ [文档状态](../../../DOC_INVENTORY.md)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 将 XiYuanMIME.lua (908行) + XiYuanMIMEBuilder.lua (245行) 整体迁移至 Rust `mime/` 模块组，暴露 `ext.mime.*` 子表 API。

**Architecture:** 新建 `rust/src/mime/` 目录，包含 4 个文件 (mod.rs/encode.rs/parse.rs/build.rs)。所有函数注册为 `ext.mime.*` 子表模式（与 ext.platform / ext.socket 一致）。同时替换 `crate::base64` 内部调用，删除旧 `base64.rs`。

**Tech Stack:** Rust stdlib（零新增依赖）、mlua Lua 绑定、RFC 2045/2047/2822

---

## 文件结构

```
新增:
  rust/src/mime/mod.rs       — 入口：pub fn register(lua) → ext.mime 子表
  rust/src/mime/encode.rs    — Base64/QP 编解码 + 文件名编解码 + pub(crate) base64_encode_bytes
  rust/src/mime/parse.rs     — Header 解析 / Multipart 边界拆分 / Content-Type 解析
  rust/src/mime/build.rs     — MIME 消息组装 (build) + format_content_type + format_date

修改:
  rust/src/lib.rs            — 添加 pub mod mime, 注册 ext.mime 表, 更新 is_available, 移除 base64
  rust/src/vault.rs          — crate::base64::encode → crate::mime::encode::base64_encode_bytes
  rust/src/webdav/client.rs  — use crate::base64 → use crate::mime::encode, base64::encode → ...
  src/xiyan/service/XiYuanMail.lua    — 4 处 MIME.* → ext.mime.*
  src/xiyan/service/XiYuanAccount.lua — 2 处 MIME.* → ext.mime.* + 添加本地 get_content_by_type

删除:
  rust/src/base64.rs
  src/xiyan/protocol/XiYuanMIME.lua
  src/xiyan/protocol/XiYuanMIMEBuilder.lua
```

---

### Task 1: 创建 `mime/encode.rs` — Base64 编解码

**Files:**
- Create: `rust/src/mime/encode.rs`

- [ ] **Step 1: 编写 base64_encode 和 base64_decode**

```rust
// mime/encode.rs — Base64 / Quoted-Printable 编解码
// 暴露为 ext.mime.*

use mlua::{Lua, Result as LuaResult, Value};

const BASE64_CHARS: &[u8] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";

/// pub(crate): 供 vault/webdav 等模块内部调用（无线段换行）
pub(crate) fn base64_encode_bytes(data: &[u8]) -> String {
    let mut out = String::with_capacity(data.len() * 4 / 3 + 4);
    for chunk in data.chunks(3) {
        let b0 = chunk[0] as u32;
        let b1 = *chunk.get(1).unwrap_or(&0) as u32;
        let b2 = *chunk.get(2).unwrap_or(&0) as u32;
        let n = (b0 << 16) | (b1 << 8) | b2;
        out.push(BASE64_CHARS[((n >> 18) & 0x3F) as usize] as char);
        out.push(BASE64_CHARS[((n >> 12) & 0x3F) as usize] as char);
        out.push(if chunk.len() > 1 {
            BASE64_CHARS[((n >> 6) & 0x3F) as usize] as char
        } else {
            '='
        });
        out.push(if chunk.len() > 2 {
            BASE64_CHARS[(n & 0x3F) as usize] as char
        } else {
            '='
        });
    }
    out
}

/// ext.mime.base64_encode(str, line_length) → 带换行的 Base64
fn base64_encode(_lua: &Lua, (str, line_length): (String, Option<usize>) ) -> LuaResult<Value> {
    let line_len = line_length.unwrap_or(76);
    let encoded = base64_encode_bytes(str.as_bytes());
    if line_len == 0 || encoded.len() <= line_len {
        return Ok(Value::String(_lua.create_string(&encoded)?));
    }
    let mut wrapped = String::with_capacity(encoded.len() + encoded.len() / line_len * 2);
    for (i, ch) in encoded.char_indices() {
        if i > 0 && i % line_len == 0 {
            wrapped.push_str("\r\n");
        }
        wrapped.push(ch);
    }
    Ok(Value::String(_lua.create_string(&wrapped)?))
}

/// ext.mime.base64_decode(str) → 原始字节
fn base64_decode(lua: &Lua, str: String) -> LuaResult<Value> {
    let mut decode_table = [0u8; 128];
    for (i, &c) in BASE64_CHARS.iter().enumerate() {
        decode_table[c as usize] = i as u8;
    }
    let cleaned: String = str.chars().filter(|c| {
        c.is_ascii_alphanumeric() || *c == '+' || *c == '/' || *c == '='
    }).collect();
    let bytes: Vec<u8> = cleaned.as_bytes()
        .chunks(4)
        .flat_map(|chunk| {
            let c0 = decode_table.get(chunk[0] as usize).copied().unwrap_or(0);
            let c1 = decode_table.get(chunk.get(1).map(|b| *b as usize).unwrap_or(0)).unwrap_or(0);
            let c2 = decode_table.get(chunk.get(2).map(|b| *b as usize).unwrap_or(0)).unwrap_or(0);
            let c3 = decode_table.get(chunk.get(3).map(|b| *b as usize).unwrap_or(0)).unwrap_or(0);
            let mut out = vec![ (c0 << 2) | (c1 >> 4) ];
            if chunk.get(2).map_or(false, |&b| b != b'=') {
                out.push((c1 << 4) | (c2 >> 2));
            }
            if chunk.get(3).map_or(false, |&b| b != b'=') {
                out.push((c2 << 6) | c3);
            }
            out
        })
        .collect();
    Ok(Value::String(lua.create_string(&bytes)?))
}
```

- [ ] **Step 2: 运行 cargo build 验证编译**

```powershell
cargo build 2>&1
```
Expected: 编译通过（函数暂未注册，仅检查语法）

- [ ] **Step 3: 提交**

```powershell
git add rust/src/mime/encode.rs
git commit -m "feat(mime): add encode.rs — Base64 encode/decode"
```

---

### Task 2: `mime/encode.rs` — Quoted-Printable 编解码

**Files:**
- Modify: `rust/src/mime/encode.rs`

- [ ] **Step 1: 追加 QP encode/decode 函数**

```rust
/// ext.mime.qp_encode(str, line_length)
fn qp_encode(_lua: &Lua, (str, line_length): (String, Option<usize>) ) -> LuaResult<Value> {
    let line_len = line_length.unwrap_or(76);
    if str.is_empty() {
        return Ok(Value::String(_lua.create_string("")?));
    }
    let bytes = str.as_bytes();
    let mut out = String::with_capacity(bytes.len() * 2);
    let mut line_pos = 0usize;
    for (i, &byte) in bytes.iter().enumerate() {
        let needs_encode = byte < 33 || byte > 126 || byte == b'=' || (byte == b' ' && i + 1 < bytes.len() && bytes[i + 1] < 33);
        if needs_encode {
            use std::fmt::Write;
            write!(&mut out, "={:02X}", byte).unwrap();
            line_pos += 3;
        } else if byte == b' ' && i + 1 < bytes.len() && (bytes[i + 1] == b'\r' || bytes[i + 1] == b'\n') {
            out.push(' ');
            line_pos += 1;
        } else {
            out.push(byte as char);
            line_pos += 1;
        }
        if line_pos >= line_len - 3 && i + 1 < bytes.len() {
            out.push_str("=\r\n");
            line_pos = 0;
        }
    }
    if out.ends_with("=\r\n") {
        out.truncate(out.len() - 3);
    }
    Ok(Value::String(_lua.create_string(&out)?))
}

/// ext.mime.qp_decode(str)
fn qp_decode(lua: &Lua, str: String) -> LuaResult<Value> {
    // 移除软换行
    let s = str.replace("=\r\n", "").replace("=\n", "");
    let bytes = s.as_bytes();
    let mut out = Vec::with_capacity(bytes.len());
    let mut i = 0;
    while i < bytes.len() {
        if bytes[i] == b'=' && i + 2 < bytes.len() {
            if let Ok(hex) = u8::from_str_radix(&s[i + 1..i + 3], 16) {
                out.push(hex);
                i += 3;
                continue;
            }
        }
        out.push(bytes[i]);
        i += 1;
    }
    Ok(Value::String(lua.create_string(&out)?))
}
```

- [ ] **Step 2: cargo build 验证**

```powershell
cargo build 2>&1
```
Expected: 编译通过

- [ ] **Step 3: 提交**

```powershell
git add rust/src/mime/encode.rs
git commit -m "feat(mime): add QP encode/decode to encode.rs"
```

---

### Task 3: `mime/encode.rs` — 文件名编解码

**Files:**
- Modify: `rust/src/mime/encode.rs`

- [ ] **Step 1: 追加 encode_filename / decode_filename**

```rust
/// ext.mime.encode_filename(filename, charset) → RFC 2231 编码
fn encode_filename(lua: &Lua, (filename, charset): (String, Option<String>) ) -> LuaResult<Value> {
    let cs = charset.unwrap_or_else(|| "UTF-8".to_string());
    // 纯 ASCII 文件名无需编码
    if filename.chars().all(|c| c.is_ascii_alphanumeric() || c == '-' || c == '_' || c == '.') {
        return Ok(Value::String(lua.create_string(&filename)?));
    }
    let enc = base64_encode_bytes(filename.as_bytes());
    Ok(Value::String(lua.create_string(&format!("{}''{}", cs, enc))?))
}

/// ext.mime.decode_filename(filename) → RFC 2231/RFC 2047 解码
fn decode_filename(lua: &Lua, filename: String) -> LuaResult<Value> {
    // RFC 2231: charset'lang'encoded
    if let Some((_, encoded)) = filename.split_once('\'') {
        if let Some((_, enc)) = encoded.split_once('\'') {
            if !enc.is_empty() {
                let mut decode_table = [0u8; 128];
                for (i, &c) in BASE64_CHARS.iter().enumerate() {
                    decode_table[c as usize] = i as u8;
                }
                let cleaned: String = enc.chars().filter(|c| {
                    c.is_ascii_alphanumeric() || *c == '+' || *c == '/' || *c == '='
                }).collect();
                let bytes: Vec<u8> = cleaned.as_bytes()
                    .chunks(4)
                    .flat_map(|chunk| {
                        let c0 = decode_table.get(chunk.get(0).copied().unwrap_or(0) as usize).copied().unwrap_or(0);
                        let c1 = decode_table.get(chunk.get(1).copied().unwrap_or(0) as usize).copied().unwrap_or(0);
                        let c2 = decode_table.get(chunk.get(2).copied().unwrap_or(0) as usize).copied().unwrap_or(0);
                        let c3 = decode_table.get(chunk.get(3).copied().unwrap_or(0) as usize).copied().unwrap_or(0);
                        let mut v = vec![(c0 << 2) | (c1 >> 4)];
                        if chunk.get(2).map_or(false, |&b| b != b'=') {
                            v.push((c1 << 4) | (c2 >> 2));
                        }
                        if chunk.get(3).map_or(false, |&b| b != b'=') {
                            v.push((c2 << 6) | c3);
                        }
                        v
                    })
                    .collect();
                return Ok(Value::String(lua.create_string(&bytes)?));
            }
        }
    }
    // RFC 2047: =?charset?B?xxx?= → 参见 decode_header_word（parse.rs 中实现，此处保持简单）
    Ok(Value::String(lua.create_string(&filename)?))
}
```

- [ ] **Step 2: 添加 create_module 函数**

```rust
use mlua::Table;

pub fn create_module(lua: &Lua) -> LuaResult<Table> {
    let m = lua.create_table()?;
    m.set("base64_encode", lua.create_function(base64_encode)?)?;
    m.set("base64_decode", lua.create_function(base64_decode)?)?;
    m.set("qp_encode", lua.create_function(qp_encode)?)?;
    m.set("qp_decode", lua.create_function(qp_decode)?)?;
    m.set("encode_filename", lua.create_function(encode_filename)?)?;
    m.set("decode_filename", lua.create_function(decode_filename)?)?;
    Ok(m)
}
```

- [ ] **Step 3: cargo build 验证**

```powershell
cargo build 2>&1
```
Expected: 编译通过（警告 OK，只要不是 error）

- [ ] **Step 4: 提交**

```powershell
git add rust/src/mime/encode.rs
git commit -m "feat(mime): add filename encode/decode + create_module to encode.rs"
```

---

### Task 4: 创建 `mime/parse.rs` — Content-Type 解析与 Header 解码

**Files:**
- Create: `rust/src/mime/parse.rs`

- [ ] **Step 1: 编写 parse_content_type / decode_header_word**

```rust
// mime/parse.rs — MIME 解析
// 暴露为 ext.mime.*

use mlua::{Lua, Result as LuaResult, Table, Value};

/// ext.mime.parse_content_type(ct_string) → {type, subtype, params}
fn parse_content_type(lua: &Lua, ct: Option<String>) -> LuaResult<Value> {
    let tbl = lua.create_table()?;
    let ct = match ct {
        Some(ref s) if !s.is_empty() => s.as_str(),
        _ => {
            tbl.set("type", "text")?;
            tbl.set("subtype", "plain")?;
            tbl.set("raw", "")?;
            tbl.set("params", lua.create_table()?)?;
            return Ok(Value::Table(tbl));
        }
    };
    tbl.set("raw", ct)?;
    let (type_subtype, rest) = ct.split_once(';').unwrap_or((ct, ""));
    if let Some((mime_type, mime_subtype)) = type_subtype.trim().split_once('/') {
        tbl.set("type", mime_type.trim().to_lowercase())?;
        tbl.set("subtype", mime_subtype.trim().to_lowercase())?;
    } else {
        tbl.set("type", type_subtype.trim().to_lowercase())?;
        tbl.set("subtype", "plain")?;
    }
    let params = lua.create_table()?;
    let mut remaining = rest.trim();
    while !remaining.is_empty() {
        if let Some(semi) = remaining.find(';') {
            let part = &remaining[..semi];
            if let Some((k, v)) = parse_param(part) {
                params.set(k, v)?;
            }
            remaining = remaining[semi + 1..].trim();
        } else {
            if let Some((k, v)) = parse_param(remaining) {
                params.set(k, v)?;
            }
            break;
        }
    }
    tbl.set("params", params)?;
    Ok(Value::Table(tbl))
}

fn parse_param(s: &str) -> Option<(String, String)> {
    let s = s.trim();
    let (k, v) = s.split_once('=')?;
    let v = v.trim();
    let v = if v.starts_with('"') && v.ends_with('"') && v.len() >= 2 {
        v[1..v.len()-1].replace("\\\"", "\"").replace("\\\\", "\\")
    } else {
        v.to_string()
    };
    Some((k.trim().to_lowercase(), v))
}

/// ext.mime.decode_header_word(value) → RFC 2047 解码（手动解析，零依赖）
fn decode_header_word(lua: &Lua, value: String) -> LuaResult<Value> {
    let mut result = value.clone();
    let mut start = 0usize;
    while let Some(pos) = result[start..].find("=?") {
        let abs_start = start + pos;
        if let Some(end) = result[abs_start..].find("?=") {
            let block_end = abs_start + end + 2;
            let encoded_block = &result[abs_start..block_end];
            if let Some(inner) = encoded_block.strip_prefix("=?")
                .and_then(|s| s.strip_suffix("?="))
            {
                let parts: Vec<&str> = inner.splitn(3, '?').collect();
                if parts.len() == 3 {
                    let decoded = if parts[1].eq_ignore_ascii_case("B") {
                        decode_b64_to_string(parts[2])
                    } else {
                        decode_q_to_string(parts[2])
                    };
                    result.replace_range(abs_start..block_end, &decoded);
                    start = abs_start + decoded.len();
                    continue;
                }
            }
            start = abs_start + 1;
        } else {
            break;
        }
    }
    Ok(Value::String(lua.create_string(&result)?))
}

fn decode_b64_to_string(s: &str) -> String {
    let mut decode_table = [0u8; 128];
    const CHARS: &[u8] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    for (i, &c) in CHARS.iter().enumerate() { decode_table[c as usize] = i as u8; }
    let cleaned: String = s.chars().filter(|c| c.is_ascii_alphanumeric() || *c == '+' || *c == '/' || *c == '=').collect();
    let bytes: Vec<u8> = cleaned.as_bytes().chunks(4).flat_map(|chunk| {
        let c0 = decode_table.get(chunk.get(0).copied().unwrap_or(0) as usize).copied().unwrap_or(0);
        let c1 = decode_table.get(chunk.get(1).copied().unwrap_or(0) as usize).copied().unwrap_or(0);
        let c2 = decode_table.get(chunk.get(2).copied().unwrap_or(0) as usize).copied().unwrap_or(0);
        let c3 = decode_table.get(chunk.get(3).copied().unwrap_or(0) as usize).copied().unwrap_or(0);
        let mut v = vec![(c0 << 2) | (c1 >> 4)];
        if chunk.get(2).map_or(false, |&b| b != b'=') { v.push((c1 << 4) | (c2 >> 2)); }
        if chunk.get(3).map_or(false, |&b| b != b'=') { v.push((c2 << 6) | c3); }
        v
    }).collect();
    String::from_utf8_lossy(&bytes).to_string()
}

fn decode_q_to_string(s: &str) -> String {
    let s = s.replace('_', " ");
    let mut bytes = Vec::new();
    let mut i = 0;
    let sb = s.as_bytes();
    while i < sb.len() {
        if sb[i] == b'=' && i + 2 < sb.len() {
            if let Ok(hex) = u8::from_str_radix(&s[i+1..i+3], 16) {
                bytes.push(hex);
                i += 3;
                continue;
            }
        }
        bytes.push(sb[i]);
        i += 1;
    }
    String::from_utf8_lossy(&bytes).to_string()
}
```

- [ ] **Step 2: cargo build 验证**

```powershell
cargo build 2>&1
```
Expected: 编译通过

- [ ] **Step 3: 提交**

```powershell
git add rust/src/mime/parse.rs
git commit -m "feat(mime): add parse.rs — content-type parsing + header word decoding"
```

---

### Task 5: `mime/parse.rs` — Header 解析与 Multipart 拆分

**Files:**
- Modify: `rust/src/mime/parse.rs`

- [ ] **Step 1: 添加 header 解析和 multipart 拆分函数**

```rust

/// 解析原始 MIME headers → Lua table {key = {key, value, params, decoded}}
fn parse_headers(lua: &Lua, headers_raw: &str) -> LuaResult<Table> {
    let headers = lua.create_table()?;
    let normalized = headers_raw.replace("\r\n", "\n").replace('\r', "\n");
    let mut current_key: Option<String> = None;
    let mut current_value = String::new();

    for line in normalized.lines() {
        if line.starts_with(' ') || line.starts_with('\t') {
            // 折叠行
            if let Some(ref key) = current_key {
                current_value.push(' ');
                current_value.push_str(line.trim());
            }
        } else {
            // 保存上一个 header
            if let Some(key) = current_key.take() {
                let hv = parse_header_value(lua, &key, &current_value)?;
                headers.set(key.to_lowercase(), hv)?;
            }
            // 新 header
            if let Some((k, v)) = line.split_once(':') {
                current_key = Some(k.trim().to_string());
                current_value = v.trim().to_string();
            }
        }
    }
    // 最后一个
    if let Some(key) = current_key {
        let hv = parse_header_value(lua, &key, &current_value)?;
        headers.set(key.to_lowercase(), hv)?;
    }
    Ok(headers)
}

fn parse_header_value(lua: &Lua, key: &str, value: &str) -> LuaResult<Table> {
    let tbl = lua.create_table()?;
    tbl.set("key", key)?;
    tbl.set("value", value)?;

    // 解析参数 (分号分隔)
    let parts = split_header_params(value);
    let params = lua.create_table()?;
    if parts.len() > 1 {
        for part in &parts[1..] {
            if let Some((pk, pv)) = part.trim().split_once('=') {
                let pk = pk.trim().to_lowercase();
                let pv = pv.trim();
                let pv = if pv.starts_with('"') && pv.ends_with('"') && pv.len() >= 2 {
                    pv[1..pv.len()-1].replace("\\\"", "\"").replace("\\\\", "\\")
                } else {
                    pv.to_string()
                };
                params.set(pk, pv)?;
            }
        }
    }
    tbl.set("params", params)?;
    tbl.set("decoded", Value::Nil)?;
    Ok(tbl)
}

fn split_header_params(value: &str) -> Vec<String> {
    let mut parts = Vec::new();
    let mut current = String::new();
    let mut in_quote = false;
    for ch in value.chars() {
        match ch {
            '"' => {
                in_quote = !in_quote;
                current.push(ch);
            }
            ';' if !in_quote => {
                parts.push(current.trim().to_string());
                current.clear();
            }
            _ => current.push(ch),
        }
    }
    if !current.is_empty() {
        parts.push(current.trim().to_string());
    }
    parts
}

/// 拆分 headers / body
fn split_headers_body(raw: &str) -> (String, String) {
    if let Some(pos) = raw.find("\r\n\r\n") {
        (raw[..pos].to_string(), raw[pos + 4..].to_string())
    } else if let Some(pos) = raw.find("\n\n") {
        (raw[..pos].to_string(), raw[pos + 2..].to_string())
    } else {
        (raw.to_string(), String::new())
    }
}

/// 检查是否为 multipart
fn is_multipart(ct_table: &Table) -> LuaResult<bool> {
    let mime_type: Option<String> = ct_table.get("type")?;
    Ok(mime_type.map_or(false, |t| t == "multipart"))
}

/// 解析 multipart body → Lua parts 数组
fn parse_multipart(lua: &Lua, body: &str, boundary: &str) -> LuaResult<Vec<Table>> {
    let delimiter = format!("--{}", boundary);
    let end_marker = format!("--{}--", boundary);
    let normalized = body.replace("\r\n", "\n").replace('\r', "\n");
    let mut parts = Vec::new();
    let mut current = String::new();
    let mut in_part = false;

    for line in normalized.lines() {
        if line == delimiter {
            if in_part && !current.is_empty() {
                if let Ok(part) = parse_part(lua, &current) {
                    parts.push(part);
                }
                current.clear();
            }
            in_part = true;
        } else if line == end_marker {
            if in_part && !current.is_empty() {
                if let Ok(part) = parse_part(lua, &current) {
                    parts.push(part);
                }
                current.clear();
            }
            in_part = false;
        } else if in_part {
            if !current.is_empty() {
                current.push('\n');
            }
            current.push_str(line);
        }
    }
    // 最后一段（未以 end_marker 结尾的容错）
    if in_part && !current.is_empty() {
        if let Ok(part) = parse_part(lua, &current) {
            parts.push(part);
        }
    }
    Ok(parts)
}

fn parse_part(lua: &Lua, part_raw: &str) -> LuaResult<Table> {
    let (headers_raw, body) = split_headers_body(part_raw);
    let headers = parse_headers(lua, &headers_raw)?;

    let content_type_hdr: Option<Table> = headers.get("content-type")?;
    let ct_raw = content_type_hdr.as_ref()
        .and_then(|h| h.get::<String>("value").ok());

    let ct_value = parse_content_type(lua, ct_raw)?;
    let ct_table = match ct_value {
        Value::Table(t) => t,
        _ => lua.create_table()?,
    };

    let encoding_hdr: Option<Table> = headers.get("content-transfer-encoding")?;
    let encoding = encoding_hdr.as_ref()
        .and_then(|h| h.get::<String>("value").ok())
        .unwrap_or_else(|| "7bit".to_string());

    let disposition_hdr: Option<Table> = headers.get("content-disposition")?;
    let disposition = disposition_hdr.as_ref()
        .and_then(|h| h.get::<String>("value").ok());

    let disp_params: Table = disposition_hdr.as_ref()
        .and_then(|h| h.get::<Table>("params").ok())
        .unwrap_or_else(|| lua.create_table().unwrap());

    let filename: Option<String> = disp_params.get("filename").ok()
        .or_else(|| {
            let ct_params: Option<Table> = ct_table.get("params").ok();
            ct_params.and_then(|p| p.get("name").ok())
        });

    let part = lua.create_table()?;
    part.set("headers", headers)?;
    part.set("content_type", ct_table)?;
    part.set("encoding", encoding)?;
    part.set("disposition", disposition)?;
    part.set("disposition_params", disp_params)?;
    part.set("raw_content", body.as_str())?;
    part.set("content", body.as_str())?;
    if let Some(fn_) = filename {
        part.set("filename", fn_)?;
    }
    Ok(part)
}
```

- [ ] **Step 2: cargo build 验证**

```powershell
cargo build 2>&1
```
Expected: 编译通过

- [ ] **Step 3: 提交**

```powershell
git add rust/src/mime/parse.rs
git commit -m "feat(mime): add header/multipart parsing to parse.rs"
```

---

### Task 6: `mime/parse.rs` — 主 `parse()` 入口 + create_module

**Files:**
- Modify: `rust/src/mime/parse.rs`

- [ ] **Step 1: 添加主 parse() 函数**

```rust

/// ext.mime.parse(raw) → Lua table
fn parse(lua: &Lua, raw: Option<String>) -> LuaResult<Value> {
    let raw = match raw {
        Some(ref s) if !s.is_empty() => s.as_str(),
        _ => {
            let msg = lua.create_table()?;
            msg.set("headers", lua.create_table()?)?;
            msg.set("raw", "")?;
            msg.set("parts", lua.create_table()?)?;
            msg.set("attachments", lua.create_table()?)?;
            msg.set("body", "")?;
            msg.set("text", Value::Nil)?;
            msg.set("html", Value::Nil)?;
            return Ok(Value::Table(msg));
        }
    };

    let (headers_raw, body) = split_headers_body(raw);
    let headers = parse_headers(lua, &headers_raw)?;

    let msg = lua.create_table()?;
    msg.set("headers", headers.clone())?;
    msg.set("raw", raw)?;
    msg.set("parts", lua.create_table()?)?;
    msg.set("attachments", lua.create_table()?)?;
    msg.set("body", Value::Nil)?;
    msg.set("text", Value::Nil)?;
    msg.set("html", Value::Nil)?;

    let content_type_hdr: Option<Table> = headers.get("content-type")?;
    let ct_raw = content_type_hdr.as_ref()
        .and_then(|h| h.get::<String>("value").ok());
    let ct_value = parse_content_type(lua, ct_raw)?;
    let ct_table = match ct_value {
        Value::Table(t) => t,
        _ => lua.create_table()?,
    };
    msg.set("content_type", ct_table.clone())?;

    let encoding_hdr: Option<Table> = headers.get("content-transfer-encoding")?;
    let encoding = encoding_hdr.as_ref()
        .and_then(|h| h.get::<String>("value").ok())
        .unwrap_or_else(|| "7bit".to_string());
    msg.set("encoding", encoding)?;

    if is_multipart(&ct_table).unwrap_or(false) {
        let boundary: Option<String> = {
            let params: Option<Table> = ct_table.get("params")?;
            params.and_then(|p| p.get("boundary").ok())
        };
        if let Some(boundary) = boundary {
            let parts = parse_multipart(lua, &body, &boundary)?;
            let parts_table = lua.create_table()?;
            let attachments = lua.create_table()?;
            let mut att_idx = 1i64;
            for (i, part) in parts.iter().enumerate() {
                parts_table.set(i + 1, part.clone())?;

                let pct: Option<Table> = part.get("content_type")?;
                if let Some(ref pct) = pct {
                    let mime_type: Option<String> = pct.get("type")?;
                    match mime_type.as_deref() {
                        Some("text") => {
                            let subtype: Option<String> = pct.get("subtype")?;
                            let decoded = decode_part_content(lua, part)?;
                            match subtype.as_deref() {
                                Some("plain") => { msg.set("text", decoded)?; }
                                Some("html") => { msg.set("html", decoded)?; }
                                _ => {}
                            }
                        }
                        Some("multipart") => {
                            // 递归提取嵌套 multipart 中的 text/html
                            extract_text_from_nested(lua, part, &msg)?;
                        }
                        _ => {
                            attachments.set(att_idx, part.clone())?;
                            att_idx += 1;
                        }
                    }
                }
                msg.set("body", Value::Nil)?;
            }
            msg.set("parts", parts_table)?;
            msg.set("attachments", attachments)?;
        }
    } else {
        let body_decoded = decode_part_content(lua, &{
            let p = lua.create_table()?;
            p.set("content", &body)?;
            p.set("encoding", encoding)?;
            p.set("content_type", ct_table.clone())?;
            p
        })?;
        msg.set("body", body_decoded.clone())?;

        let mime_type: Option<String> = ct_table.get("type")?;
        if let Some(ref t) = mime_type {
            if t == "text" {
                let subtype: Option<String> = ct_table.get("subtype")?;
                match subtype.as_deref() {
                    Some("plain") => { msg.set("text", body_decoded)?; }
                    Some("html") => { msg.set("html", body_decoded)?; }
                    _ => {}
                }
            }
        }
        msg.set("html", Value::Nil)?; 
    }

    Ok(Value::Table(msg))
}

fn decode_part_content(lua: &Lua, part: &Table) -> LuaResult<String> {
    let content: String = part.get("content").unwrap_or_default();
    let encoding: String = part.get("encoding").unwrap_or_else(|_| "7bit".to_string());
    match encoding.to_lowercase().as_str() {
        "base64" => {
            // inline base64 decode
            let mut decode_table = [0u8; 128];
            const CHARS: &[u8] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
            for (i, &c) in CHARS.iter().enumerate() { decode_table[c as usize] = i as u8; }
            let cleaned: String = content.chars().filter(|c| c.is_ascii_alphanumeric() || *c == '+' || *c == '/' || *c == '=').collect();
            let bytes: Vec<u8> = cleaned.as_bytes().chunks(4).flat_map(|chunk| {
                let c0 = decode_table.get(chunk.get(0).copied().unwrap_or(0) as usize).copied().unwrap_or(0);
                let c1 = decode_table.get(chunk.get(1).copied().unwrap_or(0) as usize).copied().unwrap_or(0);
                let c2 = decode_table.get(chunk.get(2).copied().unwrap_or(0) as usize).copied().unwrap_or(0);
                let c3 = decode_table.get(chunk.get(3).copied().unwrap_or(0) as usize).copied().unwrap_or(0);
                let mut v = vec![(c0 << 2) | (c1 >> 4)];
                if chunk.get(2).map_or(false, |&b| b != b'=') { v.push((c1 << 4) | (c2 >> 2)); }
                if chunk.get(3).map_or(false, |&b| b != b'=') { v.push((c2 << 6) | c3); }
                v
            }).collect();
            Ok(String::from_utf8_lossy(&bytes).to_string())
        }
        "quoted-printable" => {
            let s = content.replace("=\r\n", "").replace("=\n", "");
            let sb = s.as_bytes();
            let mut out = Vec::new();
            let mut i = 0;
            while i < sb.len() {
                if sb[i] == b'=' && i + 2 < sb.len() {
                    if let Ok(hex) = u8::from_str_radix(&s[i+1..i+3], 16) { out.push(hex); i += 3; continue; }
                }
                out.push(sb[i]); i += 1;
            }
            Ok(String::from_utf8_lossy(&out).to_string())
        }
        _ => Ok(content),
    }
}

fn extract_text_from_nested(lua: &Lua, part: &Table, msg: &Table) -> LuaResult<()> {
    let sub_parts: Option<Table> = part.get("parts")?;
    if let Some(parts) = sub_parts {
        for i in 1i64.. {
            let sub: Option<Table> = parts.get(i)?;
            if let Some(sub) = sub {
                let ct: Option<Table> = sub.get("content_type")?;
                if let Some(ref ct) = ct {
                    let mime_type: Option<String> = ct.get("type")?;
                    match mime_type.as_deref() {
                        Some("text") => {
                            let decoded = decode_part_content(lua, &sub)?;
                            let subtype: Option<String> = ct.get("subtype")?;
                            match subtype.as_deref() {
                                Some("plain") => { msg.set("text", decoded)?; }
                                Some("html") => { msg.set("html", decoded)?; }
                                _ => {}
                            }
                        }
                        Some("multipart") => { extract_text_from_nested(lua, &sub, msg)?; }
                        _ => {}
                    }
                }
            } else {
                break;
            }
        }
    }
    Ok(())
}

pub fn create_module(lua: &Lua) -> LuaResult<Table> {
    let m = lua.create_table()?;
    m.set("parse", lua.create_function(parse)?)?;
    m.set("parse_content_type", lua.create_function(parse_content_type)?)?;
    m.set("decode_header_word", lua.create_function(decode_header_word)?)?;
    Ok(m)
}
```

- [ ] **Step 2: cargo build 验证**

```powershell
cargo build 2>&1
```
Expected: 编译通过

- [ ] **Step 3: 提交**

```powershell
git add rust/src/mime/parse.rs
git commit -m "feat(mime): add main parse() entry + create_module to parse.rs"
```

---

### Task 7: 创建 `mime/build.rs` — MIME 消息组装

**Files:**
- Create: `rust/src/mime/build.rs`

- [ ] **Step 1: 编写 build.rs 完整内容**

```rust
// mime/build.rs — MIME 消息组装
// 暴露为 ext.mime.*

use mlua::{Lua, Result as LuaResult, Table, Value};
use std::time::{SystemTime, UNIX_EPOCH};

use super::encode;

/// ext.mime.build(message) → MIME 字符串
fn build(lua: &Lua, message: Table) -> LuaResult<Value> {
    let mut lines: Vec<String> = Vec::new();

    // 构建 headers
    let headers: Option<Table> = message.get("headers")?;
    if let Some(h) = headers {
        for pair in h.pairs::<String, String>() {
            let (k, v) = pair?;
            lines.push(format!("{}: {}", k, v));
        }
    }

    // 添加基本 header（如果 message 是扁平的）
    for key in &["from", "to", "cc", "subject", "date", "message-id"] {
        let val: Option<String> = message.get(key)?;
        if let Some(v) = val {
            let header_key = match *key {
                "cc" => "Cc",
                "message-id" => "Message-ID",
                _ => {
                    let mut c = key.chars();
                    match c.next() {
                        None => String::new(),
                        Some(f) => f.to_uppercase().collect::<String>() + c.as_str(),
                    }
                }
            };
            if headers.as_ref().map_or(true, |h| {
                !h.contains_key(&header_key.to_lowercase()).unwrap_or(false)
            }) {
                lines.push(format!("{}: {}", header_key, v));
            }
        }
    }

    let parts: Option<Table> = message.get("parts")?;
    let has_parts = parts.as_ref().map_or(false, |p| p.len().unwrap_or(0) > 0);
    let attachments: Option<Table> = message.get("attachments")?;
    let has_attachments = attachments.as_ref().map_or(false, |a| a.len().unwrap_or(0) > 0);
    let is_multipart = has_parts || has_attachments;

    if is_multipart {
        let boundary = format!("----=_Part_{:08x}{:08x}",
            (std::time::SystemTime::now().duration_since(UNIX_EPOCH).unwrap_or_default().subsec_nanos() as u64 >> 16) as u32,
            std::time::SystemTime::now().duration_since(UNIX_EPOCH).unwrap_or_default().subsec_nanos() as u32);
        lines.push(format!("Content-Type: multipart/mixed; boundary=\"{}\"", boundary));
        lines.push(String::new());

        // 正文部分
        let text: Option<String> = message.get("text")?;
        let html: Option<String> = message.get("html")?;
        let charset: Option<String> = message.get("charset")?;
        let cs = charset.unwrap_or_else(|| "UTF-8".to_string());

        if let Some(ref html) = html {
            write_part(&mut lines, &boundary, "text/html", &cs, html, None, None)?;
        } else if let Some(ref text) = text {
            write_part(&mut lines, &boundary, "text/plain", &cs, text, None, None)?;
        }

        // 内嵌 parts
        if let Some(parts) = parts {
            for i in 1i64.. {
                let part: Option<Table> = parts.get(i)?;
                if let Some(p) = part {
                    let ct: Option<String> = p.get("content_type")?;
                    let content: Option<String> = p.get("content")?;
                    let filename: Option<String> = p.get("filename")?;
                    if let Some(content) = content {
                        write_part(&mut lines, &boundary,
                            ct.as_deref().unwrap_or("application/octet-stream"),
                            &cs, &content, filename.as_deref(), None)?;
                    }
                } else {
                    break;
                }
            }
        }

        // 附件
        if let Some(atts) = attachments {
            for i in 1i64.. {
                let att: Option<Table> = atts.get(i)?;
                if let Some(a) = att {
                    let content: Option<String> = a.get("content")?;
                    let filename: Option<String> = a.get("filename")?;
                    let content_type: Option<String> = a.get("content_type")?;
                    if let Some(content) = content {
                        write_part(&mut lines, &boundary,
                            content_type.as_deref().unwrap_or("application/octet-stream"),
                            &cs, &content, filename.as_deref(), None)?;
                    }
                } else {
                    break;
                }
            }
        }

        lines.push(format!("--{}--", boundary));
    } else {
        // 简单邮件
        let text: Option<String> = message.get("text")?;
        let html: Option<String> = message.get("html")?;
        let charset: Option<String> = message.get("charset")?;
        let cs = charset.unwrap_or_else(|| "UTF-8".to_string());
        let content = html.as_ref().or(text.as_ref()).map(|s| s.as_str()).unwrap_or("");
        let ct = if html.is_some() { "text/html" } else { "text/plain" };
        let encoding = if content.as_bytes().iter().any(|&b| b > 127 || b < 32) { "base64" } else { "7bit" };
        lines.push(format!("Content-Type: {}; charset={}", ct, cs));
        lines.push(format!("Content-Transfer-Encoding: {}", encoding));
        lines.push(String::new());
        if encoding == "base64" {
            lines.push(encode::base64_encode_bytes(content.as_bytes()));
        } else {
            lines.push(content.to_string());
        }
    }

    Ok(Value::String(lua.create_string(&lines.join("\r\n"))?))
}

fn write_part(
    lines: &mut Vec<String>, boundary: &str, content_type: &str,
    charset: &str, content: &str, filename: Option<&str>, _content_id: Option<&str>,
) -> LuaResult<()> {
    lines.push(format!("--{}", boundary));
    lines.push(format!("Content-Type: {}; charset={}", content_type, charset));
    if let Some(fn_) = filename {
        lines.push(format!("Content-Disposition: attachment; filename=\"{}\"", fn_));
    }
    let encoding = if content.as_bytes().iter().any(|&b| b > 127 || b < 32) { "base64" } else { "7bit" };
    lines.push(format!("Content-Transfer-Encoding: {}", encoding));
    lines.push(String::new());
    if encoding == "base64" {
        lines.push(encode::base64_encode_bytes(content.as_bytes()));
    } else {
        lines.push(content.to_string());
    }
    lines.push(String::new());
    Ok(())
}

/// ext.mime.format_content_type(ct) → "type/subtype; param=value"
fn format_content_type(_lua: &Lua, ct: Table) -> LuaResult<Value> {
    let mime_type: String = ct.get("type").unwrap_or_else(|_| "text".to_string());
    let subtype: String = ct.get("subtype").unwrap_or_else(|_| "plain".to_string());
    let mut result = format!("{}/{}", mime_type, subtype);
    let params: Option<Table> = ct.get("params")?;
    if let Some(p) = params {
        for pair in p.pairs::<String, String>() {
            let (k, v) = pair?;
            if v.contains(|c: char| !c.is_ascii_alphanumeric() && c != '-' && c != '_' && c != '.') {
                result.push_str(&format!("; {}=\"{}\"", k, v.replace('"', "\\\"")));
            } else {
                result.push_str(&format!("; {}={}", k, v));
            }
        }
    }
    Ok(Value::String(_lua.create_string(&result)?))
}

/// ext.mime.format_date(timestamp) → RFC 2822 日期
fn format_date(_lua: &Lua, timestamp: Option<i64>) -> LuaResult<Value> {
    let ts = timestamp.unwrap_or_else(|| {
        SystemTime::now().duration_since(UNIX_EPOCH).unwrap_or_default().as_secs() as i64
    });
    // 简化的 RFC 2822 格式
    let days = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];
    let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
    // 使用 UTC
    let secs_day = ts % 86400;
    let days_since_epoch = ts / 86400;
    // 简化的日期计算（自 epoch 起的天数）
    let day_of_week = ((days_since_epoch + 4) % 7) as usize; // 1970-01-01 was Thursday
    let hour = (secs_day / 3600) as u32;
    let min = ((secs_day % 3600) / 60) as u32;
    let sec = (secs_day % 60) as u32;

    // 使用 chrono crate 的时间计算（如果没有，用简化版）
    // 简化版：直接计算日期
    let mut y = 1970i64;
    let mut remaining = days_since_epoch;
    loop {
        let days_in_year = if is_leap(y) { 366 } else { 365 };
        if remaining < days_in_year { break; }
        remaining -= days_in_year;
        y += 1;
    }
    let month_lengths = if is_leap(y) {
        [31,29,31,30,31,30,31,31,30,31,30,31]
    } else {
        [31,28,31,30,31,30,31,31,30,31,30,31]
    };
    let mut m = 0usize;
    while m < 12 && remaining >= month_lengths[m] as i64 {
        remaining -= month_lengths[m] as i64;
        m += 1;
    }
    let d = remaining + 1;

    let result = format!("{}, {} {} {} {:02}:{:02}:{:02} +0000",
        days[day_of_week], d, months[m], y, hour, min, sec);
    Ok(Value::String(_lua.create_string(&result)?))
}

fn is_leap(y: i64) -> bool {
    (y % 4 == 0 && y % 100 != 0) || (y % 400 == 0)
}

pub fn create_module(lua: &Lua) -> LuaResult<Table> {
    let m = lua.create_table()?;
    m.set("build", lua.create_function(build)?)?;
    m.set("format_content_type", lua.create_function(format_content_type)?)?;
    m.set("format_date", lua.create_function(format_date)?)?;
    Ok(m)
}
```

- [ ] **Step 2: cargo build 验证**

```powershell
cargo build 2>&1
```
Expected: 编译通过

- [ ] **Step 3: 提交**

```powershell
git add rust/src/mime/build.rs
git commit -m "feat(mime): add build.rs — MIME message assembly"
```

---

### Task 8: 创建 `mime/mod.rs` — 模块入口与注册

**Files:**
- Create: `rust/src/mime/mod.rs`

- [ ] **Step 1: 编写 mod.rs**

```rust
// mime/mod.rs — MIME 模块组入口
// 将所有子模块注册到 ext.mime.{encode的6个函数, parse的3个, build的3个}

pub mod build;
pub mod encode;
pub mod parse;

use mlua::{Lua, Result as LuaResult, Table};

/// 注册 ext.mime 子表（与 ext.platform / ext.socket 模式一致）
pub fn register(lua: &Lua) -> LuaResult<()> {
    let mime = lua.create_table()?;
    // 合并各子模块的函数到同一个 mime 表
    merge_table(lua, &mime, &encode::create_module(lua)?)?;
    merge_table(lua, &mime, &parse::create_module(lua)?)?;
    merge_table(lua, &mime, &build::create_module(lua)?)?;

    let ext: Table = lua.globals().get("ext")?;
    ext.set("mime", mime)?;
    lua.globals().set("ext", ext)?;

    Ok(())
}

fn merge_table(lua: &Lua, target: &Table, source: &Table) -> LuaResult<()> {
    for pair in source.pairs::<String, mlua::Value>() {
        let (key, value) = pair?;
        target.set(key, value)?;
    }
    Ok(())
}
```

- [ ] **Step 2: cargo build 验证**

```powershell
cargo build 2>&1
```
Expected: 编译通过

- [ ] **Step 3: 提交**

```powershell
git add rust/src/mime/mod.rs
git commit -m "feat(mime): add mod.rs — module entry and registration"
```

---

### Task 9: 更新 `lib.rs` — 注册 mime 模块

**Files:**
- Modify: `rust/src/lib.rs:13` (移除 `pub mod base64`)
- Modify: `rust/src/lib.rs:33` 之后 (添加 `pub mod mime`)
- Modify: `rust/src/lib.rs:56-71` (is_available 列表添加 "mime")
- Modify: `rust/src/lib.rs:98-99` (注册 platform 之后添加 mime 注册)
- Modify: `rust/src/lib.rs:113-123` (reg 调用添加 mime)

- [ ] **Step 1: 修改 lib.rs**

```diff
- pub mod base64;
  pub mod bayes;
  ...
+ pub mod mime;
  pub mod platform;
```

```diff
  ext.set(
      "is_available",
      lua.create_function(|_, name: String| {
          Ok(matches!(
              name.as_str(),
              "socket"
                  | "hash"
                  ...
                  | "platform"
+                 | "mime"
          ))
      })?,
  )?;
```

```diff
  // 注册 platform 子模块 (需要 ext 已在全局表中)
  platform::register(lua)?;

+ // 注册 mime 子模块
+ mime::register(lua)?;
```

```diff
  reg("platform", ext.platform)
+ reg("mime",     ext.mime)
```

- [ ] **Step 2: cargo build 验证**

```powershell
cargo build 2>&1
```
Expected: 编译通过。如果 base64 有引用报错，这是预期的——在下一步修复。

- [ ] **Step 3: 提交**

```powershell
git add rust/src/lib.rs
git commit -m "feat(mime): register mime module in lib.rs"
```

---

### Task 10: 更新 `vault.rs` + `webdav/client.rs` — 迁移 base64 引用

**Files:**
- Modify: `rust/src/vault.rs:273` — `crate::base64::encode(...)` → `crate::mime::encode::base64_encode_bytes(...)`
- Modify: `rust/src/vault.rs:278` — `base64_decode(...)` → `crate::mime::encode::base64_decode_bytes(...)` (需新增函数)
- Modify: `rust/src/webdav/client.rs:12` — `use crate::base64;` → `use crate::mime::encode;`
- Modify: `rust/src/webdav/client.rs:55` — `base64::encode(...)` → `encode::base64_encode_bytes(...)`

- [ ] **Step 1: 在 encode.rs 中补充 pub(crate) base64_decode_bytes 函数**

在 `rust/src/mime/encode.rs` 核对了 `base64_encode_bytes` 与旧 `base64::encode` 行为等价后，需要添加 `base64_decode_bytes` 供 vault 使用：

```rust
/// pub(crate): 供 vault 等模块内部调用（返回 Vec<u8>）
pub(crate) fn base64_decode_bytes(s: &str) -> Result<Vec<u8>, String> {
    let mut decode_table = [0u8; 128];
    for (i, &c) in BASE64_CHARS.iter().enumerate() { decode_table[c as usize] = i as u8; }
    let s = s.trim_end_matches('=');
    let mut out = Vec::with_capacity(s.len() * 3 / 4);
    for chunk in s.as_bytes().chunks(4) {
        let c0 = decode_table.get(chunk.get(0).copied().unwrap_or(0) as usize).copied().unwrap_or(0);
        let c1 = decode_table.get(chunk.get(1).copied().unwrap_or(0) as usize).copied().unwrap_or(0);
        let c2 = decode_table.get(chunk.get(2).copied().unwrap_or(0) as usize).copied().unwrap_or(0);
        let c3 = decode_table.get(chunk.get(3).copied().unwrap_or(0) as usize).copied().unwrap_or(0);
        out.push((c0 << 2) | (c1 >> 4));
        if chunk.len() > 2 { out.push((c1 << 4) | (c2 >> 2)); }
        if chunk.len() > 3 { out.push((c2 << 6) | c3); }
    }
    Ok(out)
}
```

- [ ] **Step 2: 修改 vault.rs**

```diff
-       crate::base64::encode(&serde_json::to_vec(&map).unwrap_or_default())
+       crate::mime::encode::base64_encode_bytes(&serde_json::to_vec(&map).unwrap_or_default())
```

```diff
-       let bytes = base64_decode(data)?;
+       let bytes = crate::mime::encode::base64_decode_bytes(data)
+           .map_err(|e| format!("base64 decode: {e}"))?;
```

- [ ] **Step 3: 修改 webdav/client.rs**

```diff
- use crate::base64;
+ use crate::mime::encode;
```

```diff
- let auth = base64::encode(format!("{username}:{password}").as_bytes());
+ let auth = encode::base64_encode_bytes(format!("{username}:{password}").as_bytes());
```

- [ ] **Step 4: cargo build 验证**

```powershell
cargo build 2>&1
```
Expected: 编译通过

- [ ] **Step 5: 提交**

```powershell
git add rust/src/mime/encode.rs rust/src/vault.rs rust/src/webdav/client.rs
git commit -m "refactor(mime): migrate vault/webdav to use mime::encode for base64"
```

---

### Task 11: 删除 `base64.rs`

**Files:**
- Remove from git tracking: `rust/src/base64.rs`

- [ ] **Step 1: 确保已从 lib.rs 移除 pub mod base64**

已完成（Task 9 中已移除 `pub mod base64;`）。

- [ ] **Step 2: 删除文件并验证**

```powershell
git rm rust/src/base64.rs
cargo build 2>&1
```
Expected: 编译通过，无 base64 引用报错

- [ ] **Step 3: 提交**

```powershell
git commit -m "refactor(mime): remove base64.rs — replaced by mime::encode"
```

---

### Task 12: 更新 `XiYuanMail.lua` — 4 处调用适配

**Files:**
- Modify: `src/xiyan/service/XiYuanMail.lua:16-17` (移除 local MIME require)
- Modify: `src/xiyan/service/XiYuanMail.lua:100` (MIME.parse → ext.mime.parse)
- Modify: `src/xiyan/service/XiYuanMail.lua:233` (MIME.build → ext.mime.build)
- Modify: `src/xiyan/service/XiYuanMail.lua:569` (MIME.quoted_printable_decode → ext.mime.qp_decode)
- Modify: `src/xiyan/service/XiYuanMail.lua:792` (MIME.build → ext.mime.build)

- [ ] **Step 1: 逐步修改**

```diff
- local MIME = require("xiyan.protocol.XiYuanMIME")
```

```diff
-     return MIME.parse(raw, options)
+     return ext.mime.parse(raw)
```
（注：Lua 侧 parse 第二个参数 options 实际未被 XiYuanMIME:parse 使用，因为函数签名只有 raw）

```diff
-     return MIME.build(message, options)
+     return ext.mime.build(message)
```

```diff
-         content = MIME.quoted_printable_decode(content)
+         content = ext.mime.qp_decode(content)
```

```diff
-     local raw = MIME.build(message)
+     local raw = ext.mime.build(message)
```

- [ ] **Step 2: 提交**

```powershell
git add src/xiyan/service/XiYuanMail.lua
git commit -m "refactor(mime): adapt XiYuanMail.lua to use ext.mime"
```

---

### Task 13: 更新 `XiYuanAccount.lua` — 2 处调用适配 + 本地 get_content_by_type

**Files:**
- Modify: `src/xiyan/service/XiYuanAccount.lua:714-718`

- [ ] **Step 1: 修改调用并添加本地辅助函数**

```diff
-     local MIME = require("xiyan.protocol.XiYuanMIME")
-     local parsed = MIME.parse(data.raw)
+     local parsed = ext.mime.parse(data.raw)
```

```diff
-     local content = MIME.get_content_by_type(parsed, subtype)
+     local content = get_content_by_type(parsed, subtype)
```

在 XiYuanAccount.lua 文件顶部（local 定义区域）添加：

```lua
-- 从 XiYuanMIME.lua 中提取的本地工具函数：遍历 parts 树查找匹配的 content-type
local function get_content_by_type(parsed, subtype)
    if not parsed then return nil end
    subtype = subtype or "plain"
    -- 检查直接 parts
    if parsed.parts then
        for _, part in ipairs(parsed.parts) do
            if part.content_type and part.content_type.subtype == subtype then
                return part.content
            end
            -- 递归嵌套 multipart
            if part.parts then
                local content = get_content_by_type(part, subtype)
                if content then return content end
            end
        end
    end
    -- 如果单一部分本身就是目标
    if parsed.content_type and parsed.content_type.subtype == subtype then
        return parsed.body or parsed.text
    end
    return nil
end
```

同时搜索 XiYuanAccount.lua 中另外两处 MIME.build 和 MIME.parse 的调用（line 891, 953）：

```diff
-     local MIME = require("xiyan.protocol.XiYuanMIME")
-     local raw = MIME.build(message)
+     local raw = ext.mime.build(message)
```

（两处同样修改）

- [ ] **Step 2: 提交**

```powershell
git add src/xiyan/service/XiYuanAccount.lua
git commit -m "refactor(mime): adapt XiYuanAccount.lua to use ext.mime"
```

---

### Task 14: 删除旧的 Lua MIME 文件

**Files:**
- Delete: `src/xiyan/protocol/XiYuanMIME.lua`
- Delete: `src/xiyan/protocol/XiYuanMIMEBuilder.lua`

- [ ] **Step 1: 删除并验证 Rust 编译（include_dir! 重新嵌入）**

```powershell
git rm src/xiyan/protocol/XiYuanMIME.lua
git rm src/xiyan/protocol/XiYuanMIMEBuilder.lua
cargo build 2>&1
```
Expected: 
- 编译通过（include_dir! 会重新嵌入 Lua 源码，XiYuanMIME.lua 的 require 已移除）
- 无编译错误

- [ ] **Step 2: 提交**

```powershell
git commit -m "refactor(mime): remove Lua MIME files — fully migrated to Rust"
```

---

### Task 15: 添加集成测试到 `lib.rs`

**Files:**
- Modify: `rust/src/lib.rs:342-396` (tests 模块)

- [ ] **Step 1: 在 tests 模块中添加 MIME 相关测试**

```rust
    #[test]
    fn mime_module_registered() {
        let lua = new_vm().unwrap();
        lua.load("assert(ext.mime ~= nil)").exec().unwrap();
        lua.load("assert(ext.mime.parse ~= nil)").exec().unwrap();
        lua.load("assert(ext.mime.build ~= nil)").exec().unwrap();
        lua.load("assert(ext.mime.base64_encode ~= nil)").exec().unwrap();
        lua.load("assert(ext.mime.qp_decode ~= nil)").exec().unwrap();
    }

    #[test]
    fn mime_is_available() {
        let lua = new_vm().unwrap();
        let r: bool = lua.load("return ext.is_available('mime')").eval().unwrap();
        assert!(r);
    }

    #[test]
    fn mime_base64_roundtrip() {
        let lua = new_vm().unwrap();
        lua.load(r#"
            local original = "Hello, World! 你好世界"
            local encoded = ext.mime.base64_encode(original, 0)
            local decoded = ext.mime.base64_decode(encoded)
            assert(decoded == original, "base64 roundtrip failed")
        "#).exec().unwrap();
    }

    #[test]
    fn mime_qp_roundtrip() {
        let lua = new_vm().unwrap();
        lua.load(r#"
            local original = "Hello World! 你好世界 = test"
            local encoded = ext.mime.qp_encode(original, 76)
            local decoded = ext.mime.qp_decode(encoded)
            assert(decoded == original, "QP roundtrip failed: " .. decoded .. " != " .. original)
        "#).exec().unwrap();
    }

    #[test]
    fn mime_parse_simple() {
        let lua = new_vm().unwrap();
        lua.load(r#"
            local raw = "From: sender@test.com\r\nTo: rcpt@test.com\r\nSubject: Test\r\nContent-Type: text/plain; charset=utf-8\r\n\r\nHello World"
            local msg = ext.mime.parse(raw)
            assert(msg.headers ~= nil)
            assert(msg.headers["from"] ~= nil)
            assert(msg.content_type ~= nil)
            assert(msg.content_type.type == "text")
            assert(msg.content_type.subtype == "plain")
        "#).exec().unwrap();
    }

    #[test]
    fn mime_parse_content_type() {
        let lua = new_vm().unwrap();
        lua.load(r#"
            local ct = ext.mime.parse_content_type('text/plain; charset="utf-8"; boundary=abc')
            assert(ct.type == "text")
            assert(ct.subtype == "plain")
            assert(ct.params.charset == "utf-8")
            assert(ct.params.boundary == "abc")
        "#).exec().unwrap();
    }

    #[test]
    fn mime_format_date() {
        let lua = new_vm().unwrap();
        lua.load(r#"
            local date = ext.mime.format_date(0)
            assert(type(date) == "string")
            assert(#date > 20, "date too short: " .. date)
        "#).exec().unwrap();
    }
```

- [ ] **Step 2: 运行全量测试**

```powershell
cargo test --lib 2>&1
```
Expected: 所有测试通过（包含新增的 MIME 测试）

- [ ] **Step 3: 提交**

```powershell
git add rust/src/lib.rs
git commit -m "test(mime): add integration tests for ext.mime module"
```

---

### Task 16: 最终验证

- [ ] **Step 1: 运行全量 cargo test**

```powershell
cargo test 2>&1
```
Expected: ALL tests pass

- [ ] **Step 2: 运行 cargo build 确保无警告（或仅可接受警告）**

```powershell
cargo build 2>&1
```
Expected: 编译成功

- [ ] **Step 3: 检查是否还有任何文件引用已删除的模块**

```powershell
git grep "xiyan.protocol.XiYuanMIME" src/ 2>&1
git grep "xiyan.protocol.XiYuanMIMEBuilder" src/ 2>&1
```
Expected: 无结果（所有引用均已迁移）

- [ ] **Step 4: 最终提交（如有残留改动）**

```powershell
git status
git add -A
git commit -m "chore(mime): final cleanup after MIME Rust migration"
```

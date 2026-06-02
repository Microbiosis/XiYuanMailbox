# XiYuan Mailbox API 文档

**版本**: V3.5.3 "Pearl"
**最后更新**: 2026-06-02

> Lua 已从项目中完全移除。架构从三层（Rust -> Lua -> Flutter）简化为两层（Rust -> Flutter）。
> 插件系统已迁移到 WASM（wasmtime 运行时）。

---

## 目录

1. [Flutter Bridge API](#1-flutter-bridge-api)
2. [WASM 插件 API](#2-wasm-插件-api)
3. [错误代码](#3-错误代码)

---

## 1. Flutter Bridge API

Rust 宿主通过 `flutter_rust_bridge` 向 Flutter 暴露类型安全的 FFI 接口。

**源码**: `rust/src/api/mod.rs`、`rust/src/api/storage.rs`、`rust/src/api/canvas.rs`

### 1.1 数据模型

```rust
/// 邮件信息
pub struct MailInfo {
    pub id: String,
    pub message_id: Option<String>,
    pub from: String,
    pub to: String,
    pub cc: Option<String>,
    pub subject: String,
    pub body: Option<String>,
    pub date: Option<String>,
    pub is_read: bool,
    pub is_starred: bool,
    pub tags: Vec<String>,
    pub attachments: Vec<AttachmentInfo>,
}

/// 附件信息
pub struct AttachmentInfo {
    pub filename: String,
    pub mime_type: String,
    pub size: u64,
    pub content_id: Option<String>,
}

/// 账户信息
pub struct AccountInfo {
    pub name: String,
    pub email: String,
    pub provider: String,
    pub connected: bool,
}

/// 搜索结果
pub struct SearchResult {
    pub mails: Vec<MailInfo>,
    pub total: u64,
}

/// 发送结果
pub struct SendResult {
    pub success: bool,
    pub message: Option<String>,
}

/// 插件审查结果
pub struct PluginInspectResult {
    pub name: String,
    pub id: String,
    pub version: Option<String>,
    pub permissions: Vec<String>,
    pub risk_level: u8,
    pub passed: bool,
    pub error: Option<String>,
}

/// 联系人信息
pub struct ContactInfo {
    pub id: String,
    pub name: String,
    pub email: String,
    pub phone: Option<String>,
    pub group_name: Option<String>,
    pub avatar_url: Option<String>,
}
```

### 1.2 初始化 API

```rust
/// 初始化后端（使用当前目录作为数据根）
pub fn api_init() -> Result<String>

/// 初始化后端并设置数据根路径
/// 从 config 加载账户配置注入 ACTIVE_ACCOUNT
pub fn api_init_with_root(root_path: String) -> Result<String>

/// 设置活跃账户（存入 Rust 全局）
/// 通常由 init_app 自动从 config 注入，此函数保留供外部覆盖
pub fn api_set_active_account(account_json: String) -> Result<bool>

/// 获取数据根路径
pub fn api_data_root() -> Result<String>

/// 健康检查
pub fn api_health_check() -> Result<String>
```

### 1.3 邮件发送 API

```rust
/// 发送邮件（直通轨，通过 Rust SmtpSession 直连 SMTP 服务器）
pub fn api_send_mail(
    to: String,
    subject: String,
    body: String,
    cc: Option<String>,
) -> Result<SendResult>
```

### 1.4 账户与附件 API

```rust
/// 获取账户信息（从 Rust 全局 ACTIVE_ACCOUNT 解析）
pub fn api_account_info() -> Result<AccountInfo>

/// 下载附件（从 storage 读取附件内容，返回 JSON 含 base64 编码）
pub fn api_download_attachment(mail_id: String, filename: String) -> Result<Vec<u8>>
```

### 1.5 插件管理 API

```rust
/// 审查插件源码（解析 manifest，不执行代码）
pub fn api_plugin_inspect(source_code: String) -> Result<PluginInspectResult>

/// 安装 WASM 插件
/// source_code 为 plugin.toml 清单内容。
/// 流程: 解析清单 -> 校验权限 -> 查找 WASM 文件 -> 加载到运行时
pub fn api_plugin_install(source_code: String) -> Result<PluginInspectResult>
```

### 1.6 事件总线 API

```rust
/// 事件推送流 — frb 将此 StreamSink 映射为 Dart Stream<Vec<u8>>
/// Flutter 端通过 apiEventStream().listen(...) 消费事件
pub fn api_event_stream(s: StreamSink<Vec<u8>>)

/// 轮询获取待处理事件
pub fn api_event_poll() -> Result<Vec<serde_json::Value>>

/// 发布事件（event_type 白名单校验 + payload JSON 合法性校验）
pub fn api_event_publish(event_type: String, payload_json: String) -> Result<bool>
```

### 1.7 联系人 API

```rust
/// 获取联系人列表
pub fn api_fetch_contacts() -> Result<Vec<ContactInfo>>

/// 添加联系人
pub fn api_add_contact(
    name: String,
    email: String,
    phone: Option<String>,
    group_name: Option<String>,
) -> Result<ContactInfo>

/// 更新联系人
pub fn api_update_contact(
    id: String,
    name: Option<String>,
    email: Option<String>,
    phone: Option<String>,
    group_name: Option<String>,
) -> Result<bool>

/// 删除联系人
pub fn api_delete_contact(id: String) -> Result<bool>
```

### 1.8 存储引擎直通轨 API

存储引擎采用惰性初始化，首次调用时自动创建 `Store` (redb) 和 `Searcher` (tantivy)。

```rust
/// 初始化存储引擎
pub fn api_storage_init() -> Result<bool>

/// 搜索邮件（支持多条件过滤）
pub fn api_storage_search(
    text: Option<String>,
    folder: Option<String>,
    is_read: Option<bool>,
    is_starred: Option<bool>,
    has_attachments: Option<bool>,
    limit: Option<usize>,
    offset: Option<usize>,
) -> Result<Vec<MailInfo>>

/// 切换已读状态
pub fn api_storage_toggle_read(mail_id: String) -> Result<bool>

/// 切换星标状态
pub fn api_storage_toggle_star(mail_id: String) -> Result<bool>

/// 删除邮件
pub fn api_storage_delete(mail_id: String) -> Result<bool>

/// 获取单封邮件
pub fn api_storage_fetch_mail(mail_id: String) -> Result<Option<MailInfo>>

/// 按文件夹获取邮件列表
pub fn api_storage_fetch_inbox(folder: String, limit: u32, offset: u32) -> Result<Vec<MailInfo>>

/// IMAP 风格查询字符串搜索
/// 支持语法: from:xxx to:xxx is:read has:attachment after:YYYY-MM-DD folder:xxx tag:xxx
pub fn api_storage_search_query(query: String) -> Result<SearchResult>
```

### 1.9 兼容层 API

以下函数为旧接口的薄包装，委托到存储引擎直通轨。新代码建议直接使用 `api_storage_*` 系列。

```rust
pub fn api_fetch_inbox(folder: String, limit: u32, offset: u32) -> Result<Vec<MailInfo>>
pub fn api_fetch_mail(mail_id: String) -> Result<MailInfo>
pub fn api_delete_mail(mail_id: String) -> Result<bool>
pub fn api_search_mails(query: String) -> Result<SearchResult>
pub fn api_toggle_star(mail_id: String) -> Result<bool>
pub fn api_toggle_read(mail_id: String) -> Result<bool>
```

### 1.10 Canvas 像素画布 API

```rust
/// 创建画布
pub fn api_canvas_create(name: String, width: u32, height: u32) -> Result<u64>

/// 销毁画布
pub fn api_canvas_destroy(name: String) -> Result<()>

/// 刷新画布
pub fn api_canvas_flush(name: String) -> Result<()>
```

---

## 2. WASM 插件 API

WASM 插件通过 `wasmtime` 运行时在沙箱中执行。插件通过 `env` 命名空间导入主机函数。

**源码**: `rust/src/wasm/imports.rs`、`rust/src/wasm/runtime.rs`

### 2.1 内存约定

- 插件 **必须** 导出名为 `memory` 的 WebAssembly 线性内存。
- 主机通过线性内存读写传递数据：字符串和二进制数据使用 **指针 (i32) + 长度 (i32)** 传递。
- 插件负责分配输出缓冲区，主机将结果写入 `out_ptr` 指向的内存区域。
- 返回值为写入的字节数（i32），0 表示失败或空结果。

### 2.2 日志函数

```wasm
;; 写入一条日志消息（info 级别）
;; msg_ptr: 消息字符串在 WASM 内存中的起始偏移
;; msg_len: 消息字符串的字节长度
(import "env" "plugin_log" (func $plugin_log (param $msg_ptr i32) (param $msg_len i32)))
```

### 2.3 配置读写函数

```wasm
;; 读取配置值（带容量检查）
;; key_ptr / key_len: 键名
;; out_ptr / out_capacity: 输出缓冲区及其容量
;; 返回值: >0 写入字节数, <0 |返回值| 为所需容量, 0 键不存在
;; 注意: __*__ 键为宿主内部使用，插件读写均被拒绝
(import "env" "config_get"
  (func $config_get
    (param $key_ptr i32) (param $key_len i32) (param $out_ptr i32) (param $out_capacity i32)
    (result i32)))

;; 写入配置值
;; key_ptr / key_len: 键名（不可为 __*__ 内部键）
;; val_ptr / val_len: 值
(import "env" "config_set"
  (func $config_set
    (param $key_ptr i32) (param $key_len i32) (param $val_ptr i32) (param $val_len i32)))
```

### 2.4 事件发布函数

```wasm
;; 发布事件到事件总线（需要 notification 权限）
;; type_ptr / type_len: 事件类型（需在白名单内）
;; payload_ptr / payload_len: JSON 格式的负载数据
(import "env" "event_emit"
  (func $event_emit
    (param $type_ptr i32) (param $type_len i32)
    (param $payload_ptr i32) (param $payload_len i32)))
```

### 2.5 邮件查询函数（需要 mail.read 权限）

```wasm
;; 获取邮件列表（带容量检查 + 超时保护）
;; folder_ptr / folder_len: 文件夹名称
;; limit / offset: 分页参数
;; out_ptr / out_capacity: 输出缓冲区及其容量
;; 返回值: >0 JSON 字节数, <0 缓冲区不足, 0 错误, -1 超时
(import "env" "mail_list"
  (func $mail_list
    (param $folder_ptr i32) (param $folder_len i32)
    (param $limit i32) (param $offset i32)
    (param $out_ptr i32) (param $out_capacity i32)
    (result i32)))

;; 获取单封邮件（带容量检查 + 超时保护，需要 mail.read 权限）
;; id_ptr / id_len: 邮件 ID
;; out_ptr / out_capacity: 输出缓冲区及其容量
;; 返回值: >0 JSON 字节数, 0 错误/未找到
(import "env" "mail_get"
  (func $mail_get
    (param $id_ptr i32) (param $id_len i32)
    (param $out_ptr i32) (param $out_capacity i32)
    (result i32)))

;; 搜索邮件（带容量检查 + 超时保护，需要 mail.read 权限）
;; query_ptr / query_len: IMAP 风格查询字符串
;; out_ptr / out_capacity: 输出缓冲区及其容量
;; 返回值: >0 JSON 字节数, <0 缓冲区不足, 0 错误, -1 超时
(import "env" "mail_search"
  (func $mail_search
    (param $query_ptr i32) (param $query_len i32)
    (param $out_ptr i32) (param $out_capacity i32)
    (result i32)))
```

### 2.6 工具函数

```wasm
;; SHA-256 哈希
;; data_ptr / data_len: 输入数据
;; out_ptr: 输出缓冲区（需要 32 字节）
(import "env" "util_hash_sha256"
  (func $util_hash_sha256
    (param $data_ptr i32) (param $data_len i32) (param $out_ptr i32)))

;; 获取当前时间戳（毫秒，Unix epoch）
;; 返回值: i64 时间戳
(import "env" "util_now_ms"
  (func $util_now_ms (result i64)))

;; 带级别的日志
;; level: 0=error, 1=warn, 2=info, 3+=debug
;; msg_ptr / msg_len: 日志消息
(import "env" "util_log"
  (func $util_log
    (param $level i32) (param $msg_ptr i32) (param $msg_len i32)))
```

---

## 3. 错误代码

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

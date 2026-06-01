// host.mbt — 宿主 WASM 导入函数声明
//
// 这些函数由汐源邮箱宿主提供，插件通过 WASM import 调用。
// 底层接口，插件开发者应使用 sdk.mbt 中的封装函数。

// ── 日志 ──────────────────────────────────────────

/// 写入日志（info 级别）
fn plugin_log(ptr : Int, len : Int) -> Unit = "env" "plugin_log"

/// 带级别的日志 (0=error, 1=warn, 2=info, 3=debug)
pub fn util_log(level : Int, ptr : Int, len : Int) -> Unit = "env" "util_log"

// ── 配置（键值存储）───────────────────────────────

/// 读取配置值，返回写入 out 的字节数
pub fn config_get(key_ptr : Int, key_len : Int, out_ptr : Int, out_capacity : Int) -> Int =
  "env" "config_get"

/// 写入配置
pub fn config_set(key_ptr : Int, key_len : Int, val_ptr : Int, val_len : Int) -> Unit =
  "env" "config_set"

// ── 邮件 ──────────────────────────────────────────

/// 列出邮件，返回写入 out 的字节数
pub fn mail_list(
  folder_ptr : Int, folder_len : Int,
  limit : Int, offset : Int,
  out_ptr : Int, out_capacity : Int
) -> Int = "env" "mail_list"

/// 获取单封邮件
pub fn mail_get(id_ptr : Int, id_len : Int, out_ptr : Int, out_capacity : Int) -> Int =
  "env" "mail_get"

/// 搜索邮件
pub fn mail_search(query_ptr : Int, query_len : Int, out_ptr : Int, out_capacity : Int) -> Int =
  "env" "mail_search"

// ── 事件 ──────────────────────────────────────────

/// 发布事件
pub fn event_emit(
  type_ptr : Int, type_len : Int,
  payload_ptr : Int, payload_len : Int
) -> Unit = "env" "event_emit"

// ── 工具 ──────────────────────────────────────────

/// 获取当前时间戳（毫秒）
pub fn util_now_ms() -> Int64 = "env" "util_now_ms"

/// SHA-256 哈希（结果写入 out_ptr，32 字节）
pub fn util_hash_sha256(data_ptr : Int, data_len : Int, out_ptr : Int) -> Unit =
  "env" "util_hash_sha256"

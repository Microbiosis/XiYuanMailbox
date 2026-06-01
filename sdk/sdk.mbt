// sdk.mbt — 汐源邮箱插件 SDK（开发者友好 API）

/// 返回字符串结果给宿主（写入输出缓冲区）
pub fn return_string(s : String) -> Int {
  write_output_string(s)
}

/// 返回原始字节给宿主
pub fn return_bytes(data : Bytes) -> Int {
  write_output_utf8(data)
}

/// 获取当前时间戳（毫秒）
pub fn now_ms() -> Int64 {
  util_now_ms()
}

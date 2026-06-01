// protocol.mbt — 固定偏移量内存协议
//
// 内存布局：
//   0x0100 : 输出缓冲区地址 (i32)
//   0x0104 : 输出长度 (i32)
//   0x8000 : 输出缓冲区起始 (最大 16KB)

extern "wasm" fn poke_i32(addr : Int, val : Int) -> Unit =
  #|(func (param i32 i32) (i32.store (local.get 0) (local.get 1)))

extern "wasm" fn peek_i32(addr : Int) -> Int =
  #|(func (param i32) (result i32) (i32.load (local.get 0)))

extern "wasm" fn poke_byte(addr : Int, val : Int) -> Unit =
  #|(func (param i32 i32) (i32.store8 (local.get 0) (local.get 1)))

/// 向输出缓冲区 (0x8000) 写入 UTF-8 字节，更新协议头 (0x100/0x104)
pub fn write_output_utf8(data : Bytes) -> Int {
  let len = data.length()
  let safe_len = if len > 0x4000 { 0x4000 } else { len }
  let mut i = 0
  while i < safe_len {
    poke_byte(0x8000 + i, data[i].to_int())
    i = i + 1
  }
  poke_i32(0x100, 0x8000)
  poke_i32(0x104, safe_len)
  safe_len
}

/// 字符串 → UTF-8 → 输出缓冲区
pub fn write_output_string(s : String) -> Int {
  write_output_utf8(@utf8.encode(s))
}

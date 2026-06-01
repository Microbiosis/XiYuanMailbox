// MoonBit WASM 插件 — 固定偏移量内存协议（UTF-8 版）
//
// 内存布局（1 页 = 64KB）：
//   0x0100-0x0107 : 协议头（输出地址 i32 + 输出长度 i32）
//   0x8000-0xBFFF : 输出缓冲区（16KB）

fn host_now_ms() -> Int64 = "env" "util_now_ms"

extern "wasm" fn poke_i32(addr : Int, val : Int) -> Unit =
  #|(func (param i32 i32) (i32.store (local.get 0) (local.get 1)))

extern "wasm" fn poke_byte(addr : Int, val : Int) -> Unit =
  #|(func (param i32 i32) (i32.store8 (local.get 0) (local.get 1)))

/// 向输出缓冲区 (0x8000) 逐字节写入 UTF-8 编码数据
fn write_output(data : Bytes) -> Int {
  let len = data.length()
  let mut i = 0
  while i < len {
    poke_byte(0x8000 + i, data[i].to_int())
    i = i + 1
  }
  poke_i32(0x100, 0x8000)
  poke_i32(0x104, len)
  len
}

/// 将字符串编码为 UTF-8 并写入输出缓冲区
fn write_string(s : String) -> Int {
  let utf8 = @utf8.encode(s)
  write_output(utf8)
}

pub fn plugin_main(_ctx_ptr : Int, _ctx_len : Int) -> Int {
  let _ts = host_now_ms()
  write_string("Hello from MoonBit plugin!")
}

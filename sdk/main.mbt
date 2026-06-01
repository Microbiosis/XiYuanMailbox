// 示例插件 — 汐源邮箱 MoonBit WASM 插件

pub fn plugin_main(_ctx_ptr : Int, _ctx_len : Int) -> Int {
  let _ts = now_ms()
  return_string("Hello from MoonBit plugin!")
}

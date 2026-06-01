// main.mbt — 插件入口
//
// 修改此文件实现你的插件逻辑。
// 可用 API（来自 sdk.mbt）：
//   return_string(s) — 返回字符串给宿主
//   return_bytes(b)  — 返回原始字节给宿主
//   now_ms()         — 获取当前时间戳（毫秒）

pub fn plugin_main(_ctx_ptr : Int, _ctx_len : Int) -> Int {
  return_string("Hello from MoonBit plugin!")
}

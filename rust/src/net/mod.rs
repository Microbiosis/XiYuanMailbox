// net/mod.rs — 网络访问统一入口
//
// 所有对外 HTTP 请求经此模块，避免各模块重复实现与不一致的错误处理。

pub mod http;

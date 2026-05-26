// mail/mod.rs — 邮件工具模块 (纯 Rust, 无 Lua 依赖)
//
// 对应已删除的 XiYuanMail.lua 中的纯逻辑部分。
// MIME parse/build 等重操作仍由 mime/ 模块处理。

pub mod helpers;
pub mod parse;
pub mod types;

pub use helpers::*;
pub use parse::*;
pub use types::*;

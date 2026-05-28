// mail/mod.rs — 邮件工具模块 (纯 Rust)
// MIME parse/build 等重操作仍由 mime/ 模块处理。

pub mod helpers;
pub mod parse;
pub mod types;

pub use helpers::*;
pub use parse::*;
pub use types::*;

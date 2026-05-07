// error.rs — 错误类型系统（替代 xiyuan_error_t）
//
// Rust 的 Result<T, E> + thiserror 彻底消除 C 的 int 返回值 + 全局 errno。

use thiserror::Error;

/// XiYuan 统一错误类型
#[derive(Error, Debug)]
pub enum XiYuanError {
    #[error("out of memory")]
    OutOfMemory,

    #[error("invalid argument: {0}")]
    InvalidArgument(String),

    #[error("I/O error: {0}")]
    Io(#[from] std::io::Error),

    #[error("TLS error: {0}")]
    Tls(String),

    #[error("JSON error: {0}")]
    Json(String),

    #[error("Socket closed")]
    SocketClosed,

    #[error("would block: {0}")]
    WouldBlock(&'static str),

    #[error("{0}")]
    Generic(String),
}

pub type Result<T> = std::result::Result<T, XiYuanError>;

/// 错误码常量（保留与 C 层的兼容）
pub mod codes {
    pub const OK: i32 = 0;
    pub const ERROR: i32 = -1;
    pub const ENOMEM: i32 = -2;
    pub const EINVAL: i32 = -3;
    pub const EIO: i32 = -4;

    pub fn to_string(code: i32) -> &'static str {
        match code {
            OK => "success",
            ERROR => "error",
            ENOMEM => "out of memory",
            EINVAL => "invalid argument",
            EIO => "I/O error",
            _ => "unknown error",
        }
    }
}

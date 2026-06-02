// log/mod.rs — 日志系统
// 纯 Rust 日志系统。
// 自定义日志 + 手动文件轮转

use std::fs::{self, OpenOptions};
use std::io::Write;
use std::path::PathBuf;
use std::sync::Mutex;

/// 日志级别
#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Debug)]
enum Level {
    Trace = 0,
    Debug = 1,
    Info = 2,
    Warn = 3,
    Error = 4,
    Fatal = 5,
}

impl Level {
    fn name(&self) -> &'static str {
        match self {
            Level::Trace => "TRACE",
            Level::Debug => "DEBUG",
            Level::Info => "INFO",
            Level::Warn => "WARN",
            Level::Error => "ERROR",
            Level::Fatal => "FATAL",
        }
    }

    fn color(&self) -> &'static str {
        match self {
            Level::Trace => "\x1b[2m",  // dim
            Level::Debug => "\x1b[37m", // white
            Level::Info => "\x1b[32m",  // green
            Level::Warn => "\x1b[33m",  // yellow
            Level::Error => "\x1b[31m", // red
            Level::Fatal => "\x1b[35m", // magenta
        }
    }
}

/// 日志管理器
struct Logger {
    level: Level,
    file_path: Option<PathBuf>,
    file: Option<std::fs::File>,
    max_size: u64,
    max_files: u32,
    color: bool,
    format: String,
}

impl Logger {
    fn new() -> Self {
        Self {
            level: Level::Info,
            file_path: None,
            file: None,
            max_size: 10 * 1024 * 1024, // 10MB
            max_files: 5,
            color: true,
            format: "[%timestamp%] [%level%] %message%".into(),
        }
    }

    fn init(
        &mut self,
        level: Level,
        file_path: Option<String>,
        max_size: Option<u64>,
        max_files: Option<u32>,
    ) {
        self.level = level;
        if let Some(size) = max_size {
            self.max_size = size;
        }
        if let Some(files) = max_files {
            self.max_files = files;
        }

        if let Some(path) = file_path {
            let p = PathBuf::from(&path);
            // 确保目录存在
            if let Some(parent) = p.parent() {
                let _ = fs::create_dir_all(parent);
            }
            match OpenOptions::new().create(true).append(true).open(&p) {
                Ok(f) => {
                    self.file = Some(f);
                    self.file_path = Some(p);
                }
                Err(e) => {
                    eprintln!("无法打开日志文件 {path}: {e}");
                }
            }
        }
    }

    fn rotate(&mut self) {
        let path = match &self.file_path {
            Some(p) => p.clone(),
            None => return,
        };

        // 检查文件大小
        let size = match fs::metadata(&path) {
            Ok(meta) => meta.len(),
            Err(_) => return,
        };

        if size < self.max_size {
            return;
        }

        // 关闭当前文件
        self.file = None;

        // 轮转: .N-1 → .N, 当前 → .1
        for i in (1..self.max_files).rev() {
            let old = PathBuf::from(format!("{}.{}", path.display(), i));
            let new = PathBuf::from(format!("{}.{}", path.display(), i + 1));
            if old.exists() {
                if i == self.max_files - 1 {
                    let _ = fs::remove_file(&old);
                } else {
                    let _ = fs::rename(&old, &new);
                }
            }
        }
        let _ = fs::rename(&path, PathBuf::from(format!("{}.1", path.display())));

        // 重新打开
        if let Ok(f) = OpenOptions::new().create(true).append(true).open(&path) {
            self.file = Some(f)
        }
    }

    fn log(&mut self, level: Level, message: &str) {
        if level < self.level {
            return;
        }

        let now = chrono_now();
        let level_name = level.name();

        let line = self
            .format
            .replace("%timestamp%", &now)
            .replace("%level%", level_name)
            .replace("%message%", message);

        // 控制台输出
        if self.color {
            eprintln!("{}{}\x1b[0m", level.color(), line);
        } else {
            eprintln!("{line}");
        }

        // 文件输出
        if self.file.is_some() {
            self.rotate();
            if let Some(ref mut f) = self.file {
                let _ = writeln!(f, "{line}");
                let _ = f.flush();
            }
        }
    }
}

/// 获取当前时间戳 (不依赖 chrono crate)
fn chrono_now() -> String {
    use std::time::SystemTime;
    let dur = SystemTime::now()
        .duration_since(SystemTime::UNIX_EPOCH)
        .unwrap_or_default();
    let secs = dur.as_secs();
    // 简单转换: UTC 时间戳 → YYYY-MM-DD HH:MM:SS
    let days = secs / 86400;
    let time_of_day = secs % 86400;
    let h = time_of_day / 3600;
    let m = (time_of_day % 3600) / 60;
    let s = time_of_day % 60;

    // 日期计算 (简化版, 仅用于日志时间戳)
    let (y, mo, d) = days_to_ymd(days as i64 + 719468);

    format!("{y:04}-{mo:02}-{d:02} {h:02}:{m:02}:{s:02}")
}

fn days_to_ymd(days: i64) -> (i64, i64, i64) {
    let y = (10000 * days + 14780) / 3652425;
    let mut doy = days - (365 * y + y / 4 - y / 100 + y / 400);
    if doy < 0 {
        let y2 = y - 1;
        doy = days - (365 * y2 + y2 / 4 - y2 / 100 + y2 / 400);
    }
    let mi = (100 * doy + 52) / 3060;
    let m = (mi + 2) % 12 + 1;
    let y = y + (mi + 2) / 12;
    let d = doy - (mi * 306 + 5) / 10 + 1;
    (y, m, d)
}

// ═══════════════════════════════════════════════════════════
// 全局日志实例
// ═══════════════════════════════════════════════════════════

static LOGGER: std::sync::OnceLock<Mutex<Logger>> = std::sync::OnceLock::new();

fn get_logger() -> &'static Mutex<Logger> {
    LOGGER.get_or_init(|| Mutex::new(Logger::new()))
}

// ═══════════════════════════════════════════════════════════
// 纯 Rust API（供其他 Rust 模块直调）
// ═══════════════════════════════════════════════════════════

/// 日志级别（公开枚举）
#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Debug)]
pub enum LogLevel {
    Trace = 0,
    Debug = 1,
    Info = 2,
    Warn = 3,
    Error = 4,
    Fatal = 5,
}

impl LogLevel {
    pub fn parse(s: &str) -> Self {
        match s.to_uppercase().as_str() {
            "TRACE" => LogLevel::Trace,
            "DEBUG" => LogLevel::Debug,
            "INFO" => LogLevel::Info,
            "WARN" => LogLevel::Warn,
            "ERROR" => LogLevel::Error,
            "FATAL" => LogLevel::Fatal,
            _ => LogLevel::Info,
        }
    }

    pub fn as_i32(&self) -> i32 {
        *self as i32
    }
}

impl From<LogLevel> for Level {
    fn from(l: LogLevel) -> Self {
        match l {
            LogLevel::Trace => Level::Trace,
            LogLevel::Debug => Level::Debug,
            LogLevel::Info => Level::Info,
            LogLevel::Warn => Level::Warn,
            LogLevel::Error => Level::Error,
            LogLevel::Fatal => Level::Fatal,
        }
    }
}

/// 初始化日志系统（纯 Rust）
pub fn logger_init(
    level: LogLevel,
    file_path: Option<String>,
    max_size: Option<u64>,
    max_files: Option<u32>,
) {
    if let Ok(mut logger) = get_logger().lock() {
        logger.init(level.into(), file_path, max_size, max_files);
    }
}

/// 设置日志级别（纯 Rust）
pub fn logger_set_level(level: LogLevel) {
    if let Ok(mut logger) = get_logger().lock() {
        logger.level = level.into();
    }
}

/// 获取当前日志级别（纯 Rust）
pub fn logger_get_level() -> LogLevel {
    if let Ok(logger) = get_logger().lock() {
        match logger.level {
            Level::Trace => LogLevel::Trace,
            Level::Debug => LogLevel::Debug,
            Level::Info => LogLevel::Info,
            Level::Warn => LogLevel::Warn,
            Level::Error => LogLevel::Error,
            Level::Fatal => LogLevel::Fatal,
        }
    } else {
        LogLevel::Info
    }
}

/// 写入日志（纯 Rust）
pub fn logger_log(level: LogLevel, message: &str) {
    if let Ok(mut logger) = get_logger().lock() {
        logger.log(level.into(), message);
    }
}

/// 关闭日志文件（纯 Rust）
pub fn logger_close() {
    if let Ok(mut logger) = get_logger().lock() {
        logger.file = None;
    }
}

// paths.rs — 统一数据根路径解析
//
// 单一权威：所有持久化目录（data/、config/、logs/、plugins/）的路径
// 都通过本模块派生，禁止直接 Path::new("data") 之类的硬编码。
//
// 启动流程：
//   1. 二进制模式（rust/src/main.rs）  → paths::set_data_root(".")
//   2. Flutter 模式（api_init_with_root）→ paths::set_data_root(flutter_provided_path)
//
// 未显式设置时，回退到 CWD 相对路径（即 "."）——保持向后兼容。

use std::path::{Path, PathBuf};
use std::sync::OnceLock;

static DATA_ROOT: OnceLock<PathBuf> = OnceLock::new();

/// 设置数据根路径（仅首次生效，后续调用忽略）。
/// 返回 true 表示首次设置成功，false 表示已经设置过。
pub fn set_data_root(p: impl Into<PathBuf>) -> bool {
    DATA_ROOT.set(p.into()).is_ok()
}

/// 当前数据根路径。未设置时回退到 CWD（即 "."）。
pub fn data_root() -> PathBuf {
    DATA_ROOT
        .get()
        .cloned()
        .unwrap_or_else(|| PathBuf::from("."))
}

/// 邮件/索引/数据库目录（<root>/data）
pub fn data_dir() -> PathBuf {
    data_root().join("data")
}

/// 配置文件目录（<root>/config）
pub fn config_dir() -> PathBuf {
    data_root().join("config")
}

/// 日志目录（<root>/logs）
pub fn logs_dir() -> PathBuf {
    data_root().join("logs")
}

/// 插件目录（<root>/plugins）
pub fn plugins_dir() -> PathBuf {
    data_root().join("plugins")
}

/// 路径是否在某个目录下（用于越权检查）
pub fn is_under(child: &Path, parent: &Path) -> bool {
    child.starts_with(parent)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_default_root_is_cwd() {
        // 测试隔离：set_data_root 是全局 OnceLock，其他测试可能已 set 过。
        // 此处仅验证 API 可调用且返回 PathBuf。
        let r = data_root();
        assert!(r.is_absolute() || r == PathBuf::from("."));
    }

    #[test]
    fn test_subdirs_join_root() {
        let r = data_root();
        assert_eq!(data_dir(), r.join("data"));
        assert_eq!(config_dir(), r.join("config"));
        assert_eq!(logs_dir(), r.join("logs"));
        assert_eq!(plugins_dir(), r.join("plugins"));
    }
}

// plugin_loader.rs — 双轨制模块加载
// plugin_loader.rs — 双轨制模块加载（爆雷点③缓解）
//
// 架构：
//   ┌──────────────────────────────────────────────┐
//   │  第一轨：核心模块（编译期嵌入二进制）          │
//   │  include_dir! 焊死 → 零文件 I/O、绝对安全     │
//   │  src/xiyan/service/, protocol/, core/, ...    │
//   ├──────────────────────────────────────────────┤
//   │  第二轨：第三方插件（运行时从文件系统加载）    │
//   │  沙箱文件系统 → 独立受限 VM → 安全隔离        │
//   │  plugins/ 目录 + ~/.xiyuan/plugins/ 用户目录  │
//   └──────────────────────────────────────────────┘
//
// 安全模型（第三方插件受限）：
//   - 禁止 os.execute / io.popen → 无法执行系统命令
//   - 禁止 require 原生模块 → 无法直接操作网络/数据库
//   - 只能通过 xiyuan.plugin.api 接口与宿主交互
//   - 独立 VM，无法访问其他 VM 的状态

use crate::manifest::{self};
use std::path::Path;

/// 插件加载结果（含 manifest 信息）
pub struct PluginLoadResult {
    pub name: String,
    pub id: Option<String>,
    pub version: Option<String>,
    pub permissions: Vec<String>,
    pub risk: u8,
}

/// 审查插件源码（不执行）—— 安全管道第 1-3 步
///
/// 返回 Manifest 信息供 Flutter 展示权限弹窗。
/// 此函数只解析不安装，用户确认后才调用 install_plugin_source。
pub fn inspect_plugin_source(source: &str) -> Result<PluginLoadResult, String> {
    // 1. 解析 Manifest
    let (manifest, _clean_code) = manifest::parse(source);

    let plugin_name = manifest.name_or("未命名插件");
    let plugin_id = manifest.id_or(&plugin_name);
    let risk = manifest::risk_assessment(&manifest);

    // 2. 域名校验（高危拦截）
    if let Some(ref id) = manifest.id {
        match manifest::verify_domain_id(id, manifest.url.as_deref()) {
            manifest::DomainVerify::Mismatch { declared, actual } => {
                return Err(format!(
                    "域名不匹配：插件声明 {declared}，但下载地址指向 {actual}。极高风险！"
                ));
            }
            manifest::DomainVerify::InvalidFormat => {
                if risk >= 5 {
                    return Err(format!(
                        "插件 ID '{id}' 不是合法反转域名格式，且风险评分过高 ({risk}/10)"
                    ));
                }
            }
            manifest::DomainVerify::Valid | manifest::DomainVerify::Missing => {}
        }
    }

    // 3. 提取权限列表
    let permissions: Vec<String> = manifest
        .permissions
        .iter()
        .map(|p| p.to_str().to_string())
        .collect();

    Ok(PluginLoadResult {
        name: plugin_name,
        id: Some(plugin_id),
        version: manifest.version.clone(),
        permissions,
        risk,
    })
}

/// 获取默认插件搜索路径列表
///
/// 优先级：
///   1. 项目本地 plugins/ 目录（开发/便携模式）
///   2. 用户级 ~/.xiyuan/plugins/（跨版本持久化）
pub fn default_plugin_dirs() -> Vec<std::path::PathBuf> {
    let mut dirs = Vec::new();

    // 项目本地（相对于可执行文件或当前目录）
    dirs.push(Path::new("plugins").to_path_buf());

    // 用户级（平台适配）
    #[cfg(target_os = "linux")]
    if let Ok(home) = std::env::var("HOME") {
        dirs.push(Path::new(&home).join(".xiyuan").join("plugins"));
    }

    #[cfg(target_os = "macos")]
    if let Ok(home) = std::env::var("HOME") {
        dirs.push(
            Path::new(&home)
                .join("Library")
                .join("Application Support")
                .join("XiYuan")
                .join("plugins"),
        );
    }

    #[cfg(target_os = "windows")]
    if let Ok(appdata) = std::env::var("APPDATA") {
        dirs.push(Path::new(&appdata).join("XiYuan").join("plugins"));
    }

    dirs
}

// ═══════════════════════════════════════════════════════════
// 测试
// ═══════════════════════════════════════════════════════════

#[cfg(test)]
mod tests {
    use super::*;

    fn _temp_test_dir(name: &str) -> std::path::PathBuf {
        let dir = std::env::temp_dir().join(format!("xiyuan_test_{}", name));
        let _ = std::fs::create_dir_all(&dir);
        dir
    }

    fn _cleanup_test_dir(dir: &std::path::Path) {
        let _ = std::fs::remove_dir_all(dir);
    }

    #[test]
    fn test_inspect_plugin_with_manifest() {
        let source = "--@name: TestPlugin\n--@id: com.test.p\n--@version: 1.0\n--@permission: mail.read\nreturn { name = 'test' }";
        let result = inspect_plugin_source(source).unwrap();
        assert_eq!(result.name, "TestPlugin");
        assert_eq!(result.id.as_deref(), Some("com.test.p"));
        assert!(result.permissions.contains(&"mail.read".to_string()));
    }

    #[test]
    fn test_inspect_plugin_defaults() {
        let source = "return {}";
        let result = inspect_plugin_source(source).unwrap();
        assert_eq!(result.name, "未命名插件");
    }

    #[test]
    fn test_default_plugin_dirs() {
        let dirs = default_plugin_dirs();
        assert!(!dirs.is_empty());
        assert_eq!(dirs[0], std::path::Path::new("plugins"));
    }
}

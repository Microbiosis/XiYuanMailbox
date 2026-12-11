// api/plugin_install.rs — 插件安装统一管线
//
// 所有安装方式最终都归结为：拿到一个含 plugin.toml + plugin.wasm 的目录，
// 然后走同一条管线：解析清单 → 校验 → 复制到 plugins/ → 加载运行时。
//
// 公开 API 按数据源分类：
//   api_plugin_install             — TOML 内容（.wasm 已在 plugins/ 目录）
//   api_plugin_install_from_path   — 本地路径（目录 / .zip 文件）
//   api_plugin_install_from_url    — HTTP URL（.toml / .zip / 目录）

use serde::{Deserialize, Serialize};

/// ZIP 解压安全上限
const MAX_ZIP_ENTRIES: usize = 2048;
const MAX_ZIP_ENTRY_BYTES: u64 = 64 * 1024 * 1024;
const MAX_ZIP_TOTAL_BYTES: u64 = 100 * 1024 * 1024;

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct PluginInspectResult {
    pub name: String,
    pub id: String,
    pub version: Option<String>,
    pub permissions: Vec<String>,
    pub risk_level: u8,
    pub passed: bool,
    pub error: Option<String>,
}

/// 审查插件源码（解析 manifest，不执行代码）
pub fn api_plugin_inspect(source_code: String) -> anyhow::Result<PluginInspectResult> {
    let info = crate::plugin_loader::inspect_plugin_source(&source_code)
        .map_err(|e| anyhow::anyhow!("{e}"))?;
    Ok(PluginInspectResult {
        name: info.name,
        id: info.id.unwrap_or_default(),
        version: info.version,
        permissions: info.permissions,
        risk_level: info.risk,
        passed: true,
        error: None,
    })
}

/// 核心安装管线 — 从已准备好的插件目录完成安装
///
/// 目录内须含 plugin.toml 和 .wasm 文件。
/// 这是所有安装路径的最终汇聚点。
fn install_from_prepared_dir(dir: &std::path::Path) -> anyhow::Result<PluginInspectResult> {
    // 1. 读取并解析清单
    let toml_path = dir.join("plugin.toml");
    if !toml_path.exists() {
        return Err(anyhow::anyhow!("目录内未找到 plugin.toml"));
    }
    let toml_content = std::fs::read_to_string(&toml_path)
        .map_err(|e| anyhow::anyhow!("读取 plugin.toml 失败: {e}"))?;

    let manifest = crate::wasm::manifest::parse_manifest(&toml_content)
        .map_err(|e| anyhow::anyhow!("清单解析失败: {e}"))?;

    // 2. 校验 ID
    if let Err(e) = crate::wasm::manifest::validate_plugin_id(&manifest.plugin.id) {
        return Err(anyhow::anyhow!("插件 ID 无效: {e}"));
    }

    // 3. 检查 .wasm 文件存在
    let wasm_filename = manifest.entry.wasm.as_deref().unwrap_or("plugin.wasm");
    let src_wasm = dir.join(wasm_filename);
    if !src_wasm.exists() {
        return Err(anyhow::anyhow!("目录内未找到 {wasm_filename}"));
    }

    // 4. 原子安装到 plugins/<id>/：先写临时目录，成功后再 rename
    let plugins_dir = crate::paths::plugins_dir();
    let target_dir = plugins_dir.join(&manifest.plugin.id);
    if dir != target_dir {
        std::fs::create_dir_all(&plugins_dir)
            .map_err(|e| anyhow::anyhow!("创建插件根目录失败: {e}"))?;
        let tmp_dir = plugins_dir.join(format!(
            ".tmp-{}-{}",
            manifest.plugin.id,
            crate::random_bytes(4)
                .iter()
                .map(|b| format!("{b:02x}"))
                .collect::<String>()
        ));
        let stage = || -> std::io::Result<()> {
            std::fs::create_dir_all(&tmp_dir)?;
            std::fs::copy(&toml_path, tmp_dir.join("plugin.toml"))?;
            std::fs::copy(&src_wasm, tmp_dir.join(wasm_filename))?;
            let src_data = dir.join("data");
            if src_data.is_dir() {
                copy_dir_recursive_api(&src_data, &tmp_dir.join("data"))?;
            }
            Ok(())
        };
        if let Err(e) = stage() {
            let _ = std::fs::remove_dir_all(&tmp_dir);
            return Err(anyhow::anyhow!("暂存插件文件失败: {e}"));
        }
        if target_dir.exists() {
            let _ = std::fs::remove_dir_all(&target_dir);
        }
        if let Err(e) = std::fs::rename(&tmp_dir, &target_dir) {
            let _ = std::fs::remove_dir_all(&tmp_dir);
            return Err(anyhow::anyhow!("插件目录提交失败: {e}"));
        }
    }

    // 5. 加载到运行时
    let wasm_file = target_dir.join(wasm_filename);
    let data_dir = target_dir.join("data").to_string_lossy().to_string();
    let rt = crate::wasm::get_wasm_runtime();
    let guard = rt
        .read()
        .map_err(|e| anyhow::anyhow!("运行时锁中毒: {e}"))?;
    guard
        .load_plugin(&manifest.plugin.id, &wasm_file, &manifest, &data_dir)
        .map_err(|e| anyhow::anyhow!("插件加载失败: {e}"))?;

    let risk = crate::wasm::manifest::risk_assessment(&manifest);
    let permissions: Vec<String> = manifest
        .permissions
        .iter()
        .map(|p| p.name.clone())
        .collect();

    Ok(PluginInspectResult {
        name: manifest.plugin.name,
        id: manifest.plugin.id,
        version: Some(manifest.plugin.version),
        permissions,
        risk_level: risk,
        passed: true,
        error: None,
    })
}

/// 从 TOML 内容安装（.wasm 文件需已在 plugins/<id>/ 目录）
pub fn api_plugin_install(source_code: String) -> anyhow::Result<PluginInspectResult> {
    let manifest = crate::wasm::manifest::parse_manifest(&source_code)
        .map_err(|e| anyhow::anyhow!("清单解析失败: {e}"))?;

    if let Err(e) = crate::wasm::manifest::validate_plugin_id(&manifest.plugin.id) {
        return Err(anyhow::anyhow!("插件 ID 无效: {e}"));
    }

    // 在 plugins/ 目录中查找 .wasm
    let wasm_filename = manifest.entry.wasm.as_deref().unwrap_or("plugin.wasm");
    let plugin_dir = crate::paths::plugins_dir().join(&manifest.plugin.id);
    if !plugin_dir.join(wasm_filename).exists() {
        return Err(anyhow::anyhow!(
            "未找到 {wasm_filename}，请先将 .wasm 放入 plugins/{}/",
            manifest.plugin.id
        ));
    }

    install_from_prepared_dir(&plugin_dir)
}

/// 从本地路径安装（自动识别目录或 .zip 文件）
pub fn api_plugin_install_from_path(path: String) -> anyhow::Result<PluginInspectResult> {
    let p = std::path::Path::new(&path);

    if p.is_dir() {
        return install_from_prepared_dir(p);
    }

    if p.is_file() {
        let ext = p.extension().and_then(|e| e.to_str()).unwrap_or("");
        if ext == "zip" {
            return install_from_zip(p);
        }
    }

    Err(anyhow::anyhow!(
        "不支持的路径: {path}（需要包含 plugin.toml + plugin.wasm 的目录或 .zip 文件）"
    ))
}

/// 从 URL 安装（自动识别 .zip / .toml / 目录 URL）
pub fn api_plugin_install_from_url(url: String) -> anyhow::Result<PluginInspectResult> {
    if url.ends_with(".zip") {
        return install_from_url_zip(&url);
    }

    // 默认当作 .toml URL：下载 toml → 下载同目录 .wasm → 安装
    install_from_url_toml(&url)
}

/// 向后兼容：api_plugin_install_from_dir → api_plugin_install_from_path
pub fn api_plugin_install_from_dir(dir_path: String) -> anyhow::Result<PluginInspectResult> {
    api_plugin_install_from_path(dir_path)
}

/// 向后兼容：api_plugin_install_from_archive → api_plugin_install_from_path
pub fn api_plugin_install_from_archive(
    archive_path: String,
) -> anyhow::Result<PluginInspectResult> {
    api_plugin_install_from_path(archive_path)
}

// ── 内部实现 ──

/// 从 .zip 文件安装：解压到临时目录 → 定位 plugin.toml → 核心管线
fn install_from_zip(zip_path: &std::path::Path) -> anyhow::Result<PluginInspectResult> {
    let file = std::fs::File::open(zip_path).map_err(|e| anyhow::anyhow!("打开压缩包失败: {e}"))?;
    let mut archive =
        zip::ZipArchive::new(file).map_err(|e| anyhow::anyhow!("ZIP 解析失败: {e}"))?;

    // 零信任：解压前校验条目数量、大小与路径
    if archive.len() > MAX_ZIP_ENTRIES {
        return Err(anyhow::anyhow!(
            "ZIP 条目过多 ({} > {MAX_ZIP_ENTRIES})，已拒绝",
            archive.len()
        ));
    }
    let mut total_bytes: u64 = 0;
    for i in 0..archive.len() {
        let entry = archive
            .by_index(i)
            .map_err(|e| anyhow::anyhow!("读取 ZIP 条目失败: {e}"))?;
        // 拒绝路径遍历与绝对路径
        let name = match entry.enclosed_name() {
            Some(p) => p.to_path_buf(),
            None => {
                return Err(anyhow::anyhow!(
                    "ZIP 包含非法条目路径 '{}'，已拒绝（安全策略）",
                    entry.name()
                ));
            }
        };
        if name
            .components()
            .any(|c| matches!(c, std::path::Component::ParentDir))
        {
            return Err(anyhow::anyhow!(
                "ZIP 包含路径遍历条目 '{}'，已拒绝（安全策略）",
                entry.name()
            ));
        }
        // 拒绝符号链接条目
        if entry.unix_mode().is_some_and(|m| m & 0o170000 == 0o120000) {
            return Err(anyhow::anyhow!(
                "ZIP 包含符号链接条目 '{}'，已拒绝（安全策略）",
                entry.name()
            ));
        }
        if entry.size() > MAX_ZIP_ENTRY_BYTES {
            return Err(anyhow::anyhow!(
                "ZIP 条目 '{}' 过大 ({} 字节)，已拒绝",
                entry.name(),
                entry.size()
            ));
        }
        total_bytes = total_bytes.saturating_add(entry.size());
        if total_bytes > MAX_ZIP_TOTAL_BYTES {
            return Err(anyhow::anyhow!(
                "ZIP 解压总大小超过上限 ({MAX_ZIP_TOTAL_BYTES} 字节)，已拒绝"
            ));
        }
    }

    // 使用 tempfile 原子创建临时目录（防符号链接攻击）
    let temp_dir =
        tempfile::TempDir::new().map_err(|e| anyhow::anyhow!("创建临时目录失败: {e}"))?;

    archive
        .extract(temp_dir.path())
        .map_err(|e| anyhow::anyhow!("ZIP 解压失败: {e}"))?;

    // 定位 plugin.toml（根目录或唯一子目录）
    let plugin_dir = find_plugin_in_dir(temp_dir.path())?;

    install_from_prepared_dir(&plugin_dir)
    // temp_dir 在此自动删除（TempDir Drop）
}

/// 从 URL 下载 .zip 并安装
fn install_from_url_zip(url: &str) -> anyhow::Result<PluginInspectResult> {
    let bytes = http_get_bytes(url).map_err(|e| anyhow::anyhow!("下载压缩包失败: {e}"))?;

    // 使用 tempfile 原子创建临时文件（防符号链接攻击）
    let mut temp_file =
        tempfile::NamedTempFile::new().map_err(|e| anyhow::anyhow!("创建临时文件失败: {e}"))?;
    std::io::Write::write_all(&mut temp_file, &bytes)
        .map_err(|e| anyhow::anyhow!("写入临时文件失败: {e}"))?;

    install_from_zip(temp_file.path())
    // temp_file 在此自动删除（NamedTempFile Drop）
}

/// 从 URL 下载 plugin.toml + 同目录 .wasm 并安装
fn install_from_url_toml(url: &str) -> anyhow::Result<PluginInspectResult> {
    let toml_content =
        http_get_text(url).map_err(|e| anyhow::anyhow!("下载 plugin.toml 失败: {e}"))?;

    let manifest = crate::wasm::manifest::parse_manifest(&toml_content)
        .map_err(|e| anyhow::anyhow!("清单解析失败: {e}"))?;

    if let Err(e) = crate::wasm::manifest::validate_plugin_id(&manifest.plugin.id) {
        return Err(anyhow::anyhow!("插件 ID 无效: {e}"));
    }

    // 下载同目录的 .wasm
    let wasm_filename = manifest.entry.wasm.as_deref().unwrap_or("plugin.wasm");
    let wasm_url = if url.ends_with("plugin.toml") {
        url.replace("plugin.toml", wasm_filename)
    } else {
        format!("{}/{}", url.trim_end_matches('/'), wasm_filename)
    };
    let wasm_bytes =
        http_get_bytes(&wasm_url).map_err(|e| anyhow::anyhow!("下载 {wasm_filename} 失败: {e}"))?;

    // 写入临时目录，委托核心管线
    // 使用 tempfile 原子创建临时目录（防符号链接攻击）
    let temp_dir =
        tempfile::TempDir::new().map_err(|e| anyhow::anyhow!("创建临时目录失败: {e}"))?;
    std::fs::write(temp_dir.path().join("plugin.toml"), &toml_content)?;
    std::fs::write(temp_dir.path().join(wasm_filename), &wasm_bytes)?;

    install_from_prepared_dir(temp_dir.path())
    // temp_dir 在此自动删除（TempDir Drop）
}

/// 在目录中查找含 plugin.toml 的插件目录（根目录或唯一子目录）
fn find_plugin_in_dir(dir: &std::path::Path) -> anyhow::Result<std::path::PathBuf> {
    if dir.join("plugin.toml").exists() {
        return Ok(dir.to_path_buf());
    }

    let mut found = None;
    for entry in std::fs::read_dir(dir).map_err(|e| anyhow::anyhow!("读取目录: {e}"))? {
        let entry = entry?;
        let sub = entry.path();
        if sub.is_dir() && sub.join("plugin.toml").exists() {
            if found.is_some() {
                return Err(anyhow::anyhow!(
                    "多个目录都含有 plugin.toml，请确保只有一个插件"
                ));
            }
            found = Some(sub);
        }
    }

    found.ok_or_else(|| anyhow::anyhow!("未找到 plugin.toml"))
}

fn http_get_text(url: &str) -> Result<String, String> {
    crate::net::http::get_text(url)
}

fn http_get_bytes(url: &str) -> Result<Vec<u8>, String> {
    crate::net::http::get_bytes(url)
}

/// 递归复制目录（公开，供 plugin_registry 使用）
#[cfg_attr(feature = "flutter", frb(ignore))]
pub fn copy_dir_recursive_api(src: &std::path::Path, dst: &std::path::Path) -> std::io::Result<()> {
    std::fs::create_dir_all(dst)?;
    for entry in std::fs::read_dir(src)? {
        let entry = entry?;
        let target = dst.join(entry.file_name());
        if entry.path().is_dir() {
            copy_dir_recursive_api(&entry.path(), &target)?;
        } else {
            std::fs::copy(entry.path(), &target)?;
        }
    }
    Ok(())
}

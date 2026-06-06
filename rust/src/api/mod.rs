// api/mod.rs — Flutter ↔ Rust 桥接层 (flutter_rust_bridge 生成入口)
//
// 编译期 frb_codegen 从此文件生成 Dart 类。
//
// 调用路径:
//   直通轨 (已迁移): Dart → FRB → api/storage.rs → storage/store.rs (redb)
//     - fetch_inbox, fetch_mail, toggle_read, toggle_star, delete, search, search_query
//     - account_info (从 ACTIVE_ACCOUNT 全局解析)
//   直通轨: 所有函数均走 Rust 直调

use serde::{Deserialize, Serialize};
use serde_json::json;
use std::sync::{Arc, Mutex, OnceLock};

// storage 子模块在 api/storage.rs 中导入，此处保留全局句柄类型引用
use crate::storage::{Searcher, Store};

/// 活跃账户配置 JSON — init_app 从 config 注入
/// V3.5.3+: Mutex 支持多次设置（账户切换/更新）
pub(crate) static ACTIVE_ACCOUNT: Mutex<Option<String>> = Mutex::new(None);

/// IDLE 监视器全局句柄（每账户一个，启动/停止由 API 控制）
static IDLE_WATCHER: Mutex<Option<crate::protocol::imap::idle::IdleWatcher>> = Mutex::new(None);

/// 双核存储引擎全局句柄（首次访问时惰性初始化，Flutter/CLI 共享）
static STORE: OnceLock<Arc<Store>> = OnceLock::new();
static SEARCHER: OnceLock<Arc<Searcher>> = OnceLock::new();
static STORAGE_INIT: std::sync::Mutex<()> = std::sync::Mutex::new(());

// frb_generated.rs 生成代码需要此类型在 api 模块作用域内
#[doc(hidden)]
pub use serde_json::Value;

// ═══════════════════════════════════════════════════════════
// 数据模型
// ═══════════════════════════════════════════════════════════

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct MailInfo {
    pub id: String,
    #[serde(default)]
    pub message_id: Option<String>,
    pub from: String,
    pub to: String,
    #[serde(default)]
    pub cc: Option<String>,
    pub subject: String,
    #[serde(default)]
    pub body: Option<String>,
    /// HTML 正文（有 HTML 邮件时非空，供 WebView 渲染）
    #[serde(default)]
    pub body_html: Option<String>,
    /// 纯文本正文（始终可用，供 AI / 回复引用 / 搜索）
    #[serde(default)]
    pub body_text: Option<String>,
    #[serde(default)]
    pub date: Option<String>,
    #[serde(default)]
    pub is_read: bool,
    #[serde(default)]
    pub is_starred: bool,
    #[serde(default)]
    pub tags: Vec<String>,
    #[serde(default)]
    pub attachments: Vec<AttachmentInfo>,
    #[serde(default)]
    pub is_encrypted: bool,
    #[serde(default)]
    pub is_signed: bool,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct AttachmentInfo {
    pub filename: String,
    pub mime_type: String,
    pub size: u64,
    #[serde(default)]
    pub content_id: Option<String>,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct AccountInfo {
    pub name: String,
    pub email: String,
    pub provider: String,
    pub connected: bool,
}

#[derive(Clone, Debug, Serialize, Deserialize, Default)]
pub struct SearchResult {
    #[serde(default)]
    pub mails: Vec<MailInfo>,
    pub total: u64,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct SendResult {
    pub success: bool,
    pub message: Option<String>,
}

// ═══════════════════════════════════════════════════════════
// API 函数
// ═══════════════════════════════════════════════════════════

/// 初始化后端
pub fn api_init() -> anyhow::Result<String> {
    api_init_with_root(".".to_string())
}

/// 设置活跃账户（存入 Rust 全局）
///
/// V3.5.3: 通常由 init_app 自动从 config 注入，此函数保留供外部覆盖。
pub fn api_set_active_account(account_json: String) -> anyhow::Result<bool> {
    *crate::lock_or_recover(&ACTIVE_ACCOUNT, "ACTIVE_ACCOUNT") = Some(account_json);
    Ok(true)
}

/// 初始化后端并设置数据根路径
///
/// V3.5.3: 纯 Rust 初始化。
/// 设置全局数据根路径，从 config 加载账户配置注入 ACTIVE_ACCOUNT。
pub fn api_init_with_root(root_path: String) -> anyhow::Result<String> {
    // 存储数据根路径（paths 模块的 DATA_ROOT 被所有持久化层共享）
    let _ = crate::paths::set_data_root(&root_path);

    // 纯 Rust 配置加载
    let config_path = crate::paths::config_dir().join("default.toml");
    if let Err(e) = crate::config::config_load_file(config_path.to_string_lossy().as_ref()) {
        tracing::warn!("配置加载失败: {e}");
    }

    // 注入账户信息到 ACTIVE_ACCOUNT
    if let Some(account_json) = crate::config::config_get_string("accounts") {
        *crate::lock_or_recover(&ACTIVE_ACCOUNT, "ACTIVE_ACCOUNT") = Some(account_json);
    }

    Ok(format!("Pearl {}", env!("CARGO_PKG_VERSION")))
}

/// 获取数据根路径
pub fn api_data_root() -> anyhow::Result<String> {
    Ok(crate::paths::data_root().to_string_lossy().into_owned())
}

/// 发送邮件（直通轨，通过 Rust SmtpSession 直连 SMTP 服务器）
pub fn api_send_mail(
    to: String,
    subject: String,
    body: String,
    cc: Option<String>,
    encrypt: Option<bool>,
) -> anyhow::Result<SendResult> {
    // 读取 SMTP 配置
    let smtp_host = crate::config::config_get_string("accounts.smtp_host")
        .or_else(|| crate::config::config_get_string("server.smtp.host"))
        .unwrap_or_default();
    let smtp_port = crate::config::config_get_int("accounts.smtp_port")
        .or_else(|| crate::config::config_get_int("server.smtp.port"))
        .unwrap_or(587) as u16;
    let username = crate::config::config_get_string("accounts.username")
        .or_else(|| crate::config::config_get_string("accounts.email"))
        .unwrap_or_default();
    let password = {
        let vault = crate::vault::global_vault();
        let acct_id = crate::config::config_get_string("accounts.id").unwrap_or_default();
        if vault.is_initialized() && !acct_id.is_empty() {
            vault
                .get(&format!("account:{acct_id}:password"))
                .unwrap_or_default()
        } else {
            String::new()
        }
    };
    let from_email =
        crate::config::config_get_string("accounts.email").unwrap_or_else(|| username.clone());

    if smtp_host.is_empty() || username.is_empty() {
        return Ok(SendResult {
            success: false,
            message: Some("SMTP 未配置，请在设置中配置发件服务器".into()),
        });
    }

    // 连接 SMTP 服务器
    let mut session = crate::protocol::smtp::SmtpSession::new(&smtp_host, smtp_port);
    if let Err(e) = session.connect(&username, &password) {
        return Ok(SendResult {
            success: false,
            message: Some(format!("SMTP 连接失败: {e}")),
        });
    }

    // 解析收件人列表
    let to_list: Vec<String> = to
        .split(',')
        .map(|s| s.trim().to_string())
        .filter(|s| !s.is_empty())
        .collect();
    let cc_list: Option<Vec<String>> = cc.map(|c| {
        c.split(',')
            .map(|s| s.trim().to_string())
            .filter(|s| !s.is_empty())
            .collect()
    });

    // PGP 加密处理
    let final_body = if encrypt == Some(true) {
        let first_recipient = to_list.first().cloned().unwrap_or_default();
        match e2ee::api_e2ee_encrypt_mail(body.clone(), first_recipient) {
            Ok(encrypted) => encrypted,
            Err(e) => {
                return Ok(SendResult {
                    success: false,
                    message: Some(format!("加密失败: {e}")),
                });
            }
        }
    } else {
        body.clone()
    };

    // 发送
    match session.send(
        &from_email,
        &to_list,
        cc_list.as_deref(),
        &subject,
        &final_body,
    ) {
        Ok(_) => Ok(SendResult {
            success: true,
            message: Some("发送成功".into()),
        }),
        Err(e) => Ok(SendResult {
            success: false,
            message: Some(format!("发送失败: {e}")),
        }),
    }
}

/// 获取账户信息（直通轨，从 Rust 全局 ACTIVE_ACCOUNT 解析）
pub fn api_account_info() -> anyhow::Result<AccountInfo> {
    let guard = crate::lock_or_recover(&ACTIVE_ACCOUNT, "ACTIVE_ACCOUNT");
    match guard.as_ref() {
        Some(json_str) => {
            let v: serde_json::Value = serde_json::from_str(json_str)?;
            Ok(AccountInfo {
                name: v["name"].as_str().unwrap_or("未命名").to_string(),
                email: v["email"].as_str().unwrap_or("").to_string(),
                provider: v["provider"].as_str().unwrap_or("unknown").to_string(),
                connected: true,
            })
        }
        None => Ok(AccountInfo {
            name: "未配置".to_string(),
            email: String::new(),
            provider: "none".to_string(),
            connected: false,
        }),
    }
}

/// 下载附件（直通轨，从 storage 读取附件内容，返回 JSON 含 base64）
pub fn api_download_attachment(mail_id: String, filename: String) -> anyhow::Result<Vec<u8>> {
    let store = storage::ensure_store()?;
    let mail = store
        .get_mail(&mail_id)
        .map_err(|e| anyhow::anyhow!("{e}"))?
        .ok_or_else(|| anyhow::anyhow!("邮件不存在: {mail_id}"))?;

    // 按文件名匹配附件
    let attachment = mail
        .attachments
        .iter()
        .find(|a| a.filename == filename)
        .ok_or_else(|| anyhow::anyhow!("附件 '{filename}' 不存在"))?;

    if attachment.content.is_empty() {
        return Err(anyhow::anyhow!("附件内容为空（旧数据未存储二进制内容）"));
    }

    // base64 编码内容
    let content_b64 = crate::encoding::base64_encode(&attachment.content);

    let response = serde_json::json!({
        "filename": attachment.filename,
        "mime_type": attachment.mime_type,
        "content_base64": content_b64,
        "size": attachment.size,
    });
    Ok(response.to_string().into_bytes())
}

/// 健康检查
pub fn api_health_check() -> anyhow::Result<String> {
    Ok("ok".to_string())
}

// ═══════════════════════════════════════════════════════════
// 插件 API
// ═══════════════════════════════════════════════════════════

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

// ═══════════════════════════════════════════════════════════
// 插件安装 — 统一管线
//
// 所有安装方式最终都归结为：拿到一个含 plugin.toml + plugin.wasm 的目录，
// 然后走同一条管线：解析清单 → 校验 → 复制到 plugins/ → 加载运行时。
//
// 公开 API 按数据源分类：
//   api_plugin_install             — TOML 内容（.wasm 已在 plugins/ 目录）
//   api_plugin_install_from_path   — 本地路径（目录 / .zip 文件）
//   api_plugin_install_from_url    — HTTP URL（.toml / .zip / 目录）
// ═══════════════════════════════════════════════════════════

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

    // 4. 复制到 plugins/<id>/（如果不是已经在目标位置）
    let target_dir = std::path::Path::new("plugins").join(&manifest.plugin.id);
    if dir != target_dir {
        std::fs::create_dir_all(&target_dir)
            .map_err(|e| anyhow::anyhow!("创建插件目录失败: {e}"))?;
        std::fs::copy(&toml_path, target_dir.join("plugin.toml"))
            .map_err(|e| anyhow::anyhow!("复制 plugin.toml 失败: {e}"))?;
        std::fs::copy(&src_wasm, target_dir.join(wasm_filename))
            .map_err(|e| anyhow::anyhow!("复制 {wasm_filename} 失败: {e}"))?;
        let src_data = dir.join("data");
        if src_data.is_dir() {
            copy_dir_recursive_api(&src_data, &target_dir.join("data"))
                .map_err(|e| anyhow::anyhow!("复制 data 目录失败: {e}"))?;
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
    let plugin_dir = std::path::Path::new("plugins").join(&manifest.plugin.id);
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

    // 零信任：解压前校验所有条目路径，拒绝路径遍历
    for i in 0..archive.len() {
        let entry = archive
            .by_index(i)
            .map_err(|e| anyhow::anyhow!("读取 ZIP 条目失败: {e}"))?;
        let name = match entry.enclosed_name() {
            Some(p) => p.to_path_buf(),
            None => std::path::PathBuf::from(entry.name()),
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

/// HTTP GET 文本
fn http_get_text(url: &str) -> Result<String, String> {
    let resp = reqwest::blocking::get(url).map_err(|e| format!("HTTP 请求失败: {e}"))?;
    resp.text().map_err(|e| format!("读取响应失败: {e}"))
}

/// HTTP GET 字节
fn http_get_bytes(url: &str) -> Result<Vec<u8>, String> {
    let resp = reqwest::blocking::get(url).map_err(|e| format!("HTTP 请求失败: {e}"))?;
    resp.bytes()
        .map(|b| b.to_vec())
        .map_err(|e| format!("读取响应失败: {e}"))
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

// ═══════════════════════════════════════════════════════════
// 插件生命周期 API — FRB codegen 扫描入口
// ═══════════════════════════════════════════════════════════

/// 已安装插件信息（从 plugins/ 目录扫描）
#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct PluginInstalledInfo {
    pub id: String,
    pub name: String,
    pub version: String,
    pub description: Option<String>,
    pub author: Option<String>,
    pub permissions: Vec<String>,
    pub risk_level: u8,
    pub enabled: bool,
    pub has_actions: bool,
    /// 插件目录绝对路径
    pub path: String,
}

/// 列出所有已安装插件
///
/// 扫描 plugins/ 目录，读取每个插件的 plugin.toml，
/// 结合启用状态配置返回完整列表。
pub fn api_plugin_list() -> anyhow::Result<Vec<PluginInstalledInfo>> {
    let plugin_dirs = crate::plugin_loader::default_plugin_dirs();
    let mut plugins = Vec::new();
    let disabled = load_disabled_set();

    for dir in &plugin_dirs {
        if !dir.exists() {
            continue;
        }
        if let Ok(entries) = std::fs::read_dir(dir) {
            for entry in entries.flatten() {
                let path = entry.path();
                if !path.is_dir() {
                    continue;
                }
                let toml_path = path.join("plugin.toml");
                if !toml_path.exists() {
                    continue;
                }
                let content = match std::fs::read_to_string(&toml_path) {
                    Ok(c) => c,
                    Err(_) => continue,
                };
                let manifest = match crate::wasm::manifest::parse_manifest(&content) {
                    Ok(m) => m,
                    Err(_) => continue,
                };
                let perms: Vec<String> = manifest
                    .permissions
                    .iter()
                    .map(|p| p.name.clone())
                    .collect();
                let risk = crate::wasm::manifest::risk_assessment(&manifest);
                let enabled = !disabled.contains(&manifest.plugin.id);
                plugins.push(PluginInstalledInfo {
                    id: manifest.plugin.id,
                    name: manifest.plugin.name,
                    version: manifest.plugin.version,
                    description: manifest.plugin.description,
                    author: manifest.plugin.author,
                    permissions: perms,
                    risk_level: risk,
                    enabled,
                    has_actions: !manifest.actions.is_empty(),
                    path: path.to_string_lossy().to_string(),
                });
            }
        }
    }
    Ok(plugins)
}

/// 卸载插件（删除插件目录）
pub fn api_plugin_uninstall(plugin_id: String) -> anyhow::Result<bool> {
    let plugin_dirs = crate::plugin_loader::default_plugin_dirs();
    for dir in &plugin_dirs {
        let target = dir.join(&plugin_id);
        if target.exists() {
            // 从运行时卸载
            let rt = crate::wasm::get_wasm_runtime();
            let guard = rt
                .read()
                .map_err(|e| anyhow::anyhow!("运行时锁中毒: {e}"))?;
            guard.unload_plugin(&plugin_id);
            drop(guard);

            // 删除目录
            std::fs::remove_dir_all(&target)
                .map_err(|e| anyhow::anyhow!("删除插件目录失败: {e}"))?;
            return Ok(true);
        }
    }
    Err(anyhow::anyhow!("插件 {plugin_id} 未找到"))
}

/// 启用插件
pub fn api_plugin_enable(plugin_id: String) -> anyhow::Result<bool> {
    let mut disabled = load_disabled_set();
    disabled.remove(&plugin_id);
    save_disabled_set(&disabled);

    // 尝试加载到 WASM 运行时
    load_plugin_to_runtime(&plugin_id);
    Ok(true)
}

/// 禁用插件（不删除，仅停止运行）
pub fn api_plugin_disable(plugin_id: String) -> anyhow::Result<bool> {
    let mut disabled = load_disabled_set();
    disabled.insert(plugin_id.clone());
    save_disabled_set(&disabled);

    // 从运行时卸载
    let rt = crate::wasm::get_wasm_runtime();
    let guard = rt
        .read()
        .map_err(|e| anyhow::anyhow!("运行时锁中毒: {e}"))?;
    guard.unload_plugin(&plugin_id);
    Ok(true)
}

// ── 插件启用状态持久化（disabled 集合存入 config） ──

fn disabled_config_path() -> std::path::PathBuf {
    crate::paths::config_dir().join("disabled_plugins.json")
}

fn load_disabled_set() -> std::collections::HashSet<String> {
    let path = disabled_config_path();
    if let Ok(content) = std::fs::read_to_string(&path) {
        serde_json::from_str(&content).unwrap_or_default()
    } else {
        std::collections::HashSet::new()
    }
}

fn save_disabled_set(set: &std::collections::HashSet<String>) {
    let path = disabled_config_path();
    let _ = std::fs::create_dir_all(path.parent().unwrap());
    let _ = std::fs::write(&path, serde_json::to_string(set).unwrap_or_default());
}

/// 将单个插件加载到 WASM 运行时
fn load_plugin_to_runtime(plugin_id: &str) {
    let plugin_dirs = crate::plugin_loader::default_plugin_dirs();
    for dir in &plugin_dirs {
        let plugin_dir = dir.join(plugin_id);
        let toml_path = plugin_dir.join("plugin.toml");
        if !toml_path.exists() {
            continue;
        }
        let content = match std::fs::read_to_string(&toml_path) {
            Ok(c) => c,
            Err(_) => continue,
        };
        let manifest = match crate::wasm::manifest::parse_manifest(&content) {
            Ok(m) => m,
            Err(_) => continue,
        };
        let wasm_filename = manifest.entry.wasm.as_deref().unwrap_or("plugin.wasm");
        let wasm_path = plugin_dir.join(wasm_filename);
        if !wasm_path.exists() {
            tracing::warn!("WASM 文件不存在: {}", wasm_path.display());
            continue;
        }
        let data_dir = plugin_dir.join("data").to_string_lossy().to_string();
        let rt = crate::wasm::get_wasm_runtime();
        if let Ok(guard) = rt.read() {
            let _ = guard.load_plugin(plugin_id, &wasm_path, &manifest, &data_dir);
        }
        return;
    }
}

// ═══════════════════════════════════════════════════════════
// 插件仓库管理 API — FRB codegen 扫描入口
// ═══════════════════════════════════════════════════════════

/// 仓库信息
#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct RepoInfo {
    pub owner: String,
    pub name: String,
    pub branch: String,
    pub enabled: bool,
    pub base_url: String,
}

/// 可发现的插件信息
#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct DiscoverablePluginInfo {
    pub repo_owner: String,
    pub repo_name: String,
    pub plugin_id: String,
    pub name: String,
    pub version: String,
    pub description: Option<String>,
    pub author: Option<String>,
    pub permissions: Vec<String>,
    pub installed: bool,
    pub download_url: String,
    pub asset_size: u64,
    pub release_tag: String,
    pub prerelease: bool,
}

/// 更新信息
#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct PluginUpdateInfoResult {
    pub plugin_id: String,
    pub current_version: String,
    pub latest_version: String,
    pub repo_owner: String,
    pub repo_name: String,
    pub download_url: String,
    pub release_tag: String,
}

/// 列出已配置的仓库
pub fn api_plugin_repo_list() -> anyhow::Result<Vec<RepoInfo>> {
    let registry = crate::plugin_registry::load_registry();
    Ok(registry
        .repos
        .iter()
        .map(|r| RepoInfo {
            owner: r.owner.clone(),
            name: r.name.clone(),
            branch: r.branch.clone(),
            enabled: r.enabled,
            base_url: r.base_url.clone(),
        })
        .collect())
}

/// 添加仓库
pub fn api_plugin_repo_add(
    owner: String,
    name: String,
    branch: Option<String>,
    base_url: Option<String>,
) -> anyhow::Result<bool> {
    let mut registry = crate::plugin_registry::load_registry();
    if registry
        .repos
        .iter()
        .any(|r| r.owner == owner && r.name == name)
    {
        return Err(anyhow::anyhow!("仓库 {owner}/{name} 已存在"));
    }
    registry.repos.push(crate::plugin_registry::PluginRepo {
        owner,
        name,
        branch: branch.unwrap_or_else(|| "main".into()),
        enabled: true,
        base_url: base_url.unwrap_or_else(|| "https://api.github.com".into()),
    });
    crate::plugin_registry::save_registry(&registry);
    Ok(true)
}

/// 从 URL 添加仓库（一键导入）
pub fn api_plugin_repo_add_from_url(url: String) -> anyhow::Result<bool> {
    let repo = crate::plugin_registry::parse_repo_url(&url).map_err(|e| anyhow::anyhow!("{e}"))?;
    let mut registry = crate::plugin_registry::load_registry();
    if registry
        .repos
        .iter()
        .any(|r| r.owner == repo.owner && r.name == repo.name)
    {
        return Err(anyhow::anyhow!("仓库 {}/{} 已存在", repo.owner, repo.name));
    }
    registry.repos.push(repo);
    crate::plugin_registry::save_registry(&registry);
    Ok(true)
}

/// 删除仓库
pub fn api_plugin_repo_remove(owner: String, name: String) -> anyhow::Result<bool> {
    let mut registry = crate::plugin_registry::load_registry();
    registry
        .repos
        .retain(|r| !(r.owner == owner && r.name == name));
    crate::plugin_registry::save_registry(&registry);
    Ok(true)
}

/// 切换仓库启用状态
pub fn api_plugin_repo_toggle(owner: String, name: String, enabled: bool) -> anyhow::Result<bool> {
    let mut registry = crate::plugin_registry::load_registry();
    if let Some(repo) = registry
        .repos
        .iter_mut()
        .find(|r| r.owner == owner && r.name == name)
    {
        repo.enabled = enabled;
        crate::plugin_registry::save_registry(&registry);
        Ok(true)
    } else {
        Err(anyhow::anyhow!("仓库 {owner}/{name} 未找到"))
    }
}

/// 发现所有仓库中的可用插件
pub fn api_plugin_discover() -> anyhow::Result<Vec<DiscoverablePluginInfo>> {
    let plugins =
        crate::plugin_registry::discover_available().map_err(|e| anyhow::anyhow!("{e}"))?;
    Ok(plugins
        .into_iter()
        .map(|p| DiscoverablePluginInfo {
            repo_owner: p.repo_owner,
            repo_name: p.repo_name,
            plugin_id: p.plugin_id,
            name: p.name,
            version: p.version,
            description: p.description,
            author: p.author,
            permissions: p.permissions,
            installed: p.installed,
            download_url: p.download_url,
            asset_size: p.asset_size,
            release_tag: p.release_tag,
            prerelease: p.prerelease,
        })
        .collect())
}

/// 从仓库 Release 安装插件
pub fn api_plugin_install_from_repo(
    owner: String,
    name: String,
    plugin_id: String,
    download_url: String,
    release_tag: String,
) -> anyhow::Result<bool> {
    crate::plugin_registry::install_from_repo(
        &owner,
        &name,
        &plugin_id,
        &download_url,
        &release_tag,
    )
    .map_err(|e| anyhow::anyhow!("{e}"))?;

    load_plugin_to_runtime(&plugin_id);
    Ok(true)
}

/// 检查可用更新
pub fn api_plugin_check_updates() -> anyhow::Result<Vec<PluginUpdateInfoResult>> {
    let updates = crate::plugin_registry::check_updates().map_err(|e| anyhow::anyhow!("{e}"))?;
    Ok(updates
        .into_iter()
        .map(|u| PluginUpdateInfoResult {
            plugin_id: u.plugin_id,
            current_version: u.current_version,
            latest_version: u.latest_version,
            repo_owner: u.repo_owner,
            repo_name: u.repo_name,
            download_url: u.download_url,
            release_tag: u.release_tag,
        })
        .collect())
}

/// 更新插件（从 Release 重新下载）
pub fn api_plugin_update(
    plugin_id: String,
    download_url: String,
    release_tag: String,
) -> anyhow::Result<bool> {
    crate::plugin_registry::update_plugin(&plugin_id, &download_url, &release_tag)
        .map_err(|e| anyhow::anyhow!("{e}"))?;

    load_plugin_to_runtime(&plugin_id);
    Ok(true)
}

// ═══════════════════════════════════════════════════════════
// 插件功能键 API — FRB codegen 扫描入口
// ═══════════════════════════════════════════════════════════

/// 插件功能键信息（传递给 Flutter 渲染按钮）
#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct PluginActionInfo {
    /// 所属插件 ID
    pub plugin_id: String,
    /// 插件名称
    pub plugin_name: String,
    /// 功能键 ID
    pub action_id: String,
    /// 按钮显示文本
    pub label: String,
    /// Lucide 图标名
    pub icon: Option<String>,
    /// 出现位置
    pub location: String,
    /// 是否需要确认
    pub confirm: bool,
    /// 快捷键
    pub shortcut: Option<String>,
}

/// 获取指定位置的所有插件功能键
///
/// location: "mail_detail" / "compose" / "toolbar"
/// 返回所有已加载插件在该位置注册的功能键列表。
pub fn api_plugin_actions(location: String) -> anyhow::Result<Vec<PluginActionInfo>> {
    let rt = crate::wasm::get_wasm_runtime();
    let guard = rt
        .read()
        .map_err(|e| anyhow::anyhow!("运行时锁中毒: {e}"))?;
    let loaded = guard.loaded_plugins();
    drop(guard);

    let mut actions = Vec::new();
    // 扫描 plugins/ 目录获取所有已安装插件的清单
    let plugin_dirs = crate::plugin_loader::default_plugin_dirs();
    for dir in &plugin_dirs {
        if let Ok(infos) = crate::wasm::scan_plugins(&dir.to_string_lossy()) {
            for info in &infos {
                if !loaded.contains(&info.id) {
                    continue;
                }
                // 读取清单获取 actions
                let toml_path = dir.join(&info.id).join("plugin.toml");
                if let Ok(content) = std::fs::read_to_string(&toml_path) {
                    if let Ok(manifest) = crate::wasm::manifest::parse_manifest(&content) {
                        for action in &manifest.actions {
                            if action.location == location {
                                actions.push(PluginActionInfo {
                                    plugin_id: info.id.clone(),
                                    plugin_name: info.name.clone(),
                                    action_id: action.id.clone(),
                                    label: action.label.clone(),
                                    icon: action.icon.clone(),
                                    location: action.location.clone(),
                                    confirm: action.confirm,
                                    shortcut: action.shortcut.clone(),
                                });
                            }
                        }
                    }
                }
            }
        }
    }
    Ok(actions)
}

/// 调用插件功能键
///
/// 安全检查链：
///   1. plugin_id 格式校验（反向域名）
///   2. 插件已加载且已启用
///   3. action_id 存在于清单
///   4. context_json 大小限制 + JSON 合法性校验
///   5. 调用记录审计日志
pub fn api_plugin_call_action(
    plugin_id: String,
    action_id: String,
    context_json: String,
) -> anyhow::Result<bool> {
    // ── 安全检查 1: plugin_id 格式 ──
    if crate::wasm::manifest::validate_plugin_id(&plugin_id).is_err() {
        return Err(anyhow::anyhow!("无效的插件 ID: {plugin_id}"));
    }

    // ── 安全检查 2: 插件已启用 ──
    let disabled = load_disabled_set();
    if disabled.contains(&plugin_id) {
        return Err(anyhow::anyhow!("插件 {plugin_id} 已禁用"));
    }

    // ── 安全检查 3: 读取清单，找到 action + 权限 ──
    let plugin_dirs = crate::plugin_loader::default_plugin_dirs();
    let mut func_name = None;
    let mut manifest_permissions: Vec<String> = Vec::new();
    let mut action_found = false;

    for dir in &plugin_dirs {
        let toml_path = dir.join(&plugin_id).join("plugin.toml");
        if let Ok(content) = std::fs::read_to_string(&toml_path) {
            if let Ok(manifest) = crate::wasm::manifest::parse_manifest(&content) {
                manifest_permissions = manifest
                    .permissions
                    .iter()
                    .map(|p| p.name.clone())
                    .collect();
                for action in &manifest.actions {
                    if action.id == action_id {
                        func_name = Some(action.func.clone());
                        action_found = true;
                        break;
                    }
                }
                if action_found {
                    break;
                }
            }
        }
    }

    if !action_found {
        return Err(anyhow::anyhow!(
            "功能键 {plugin_id}::{action_id} 未在清单中声明"
        ));
    }
    let func = func_name.unwrap();

    // ── 安全检查 4: context_json 校验 ──
    if context_json.len() > 64 * 1024 {
        return Err(anyhow::anyhow!(
            "上下文数据过大 ({} > 64KB)",
            context_json.len()
        ));
    }
    // 校验 JSON 合法性（防止注入非法数据）
    let _parsed_ctx: serde_json::Value = serde_json::from_str(&context_json)
        .map_err(|e| anyhow::anyhow!("上下文 JSON 格式错误: {e}"))?;

    // ── 审计日志 ──
    tracing::info!(
        "插件动作调用: plugin={plugin_id} action={action_id} func={func} \
         permissions={:?} ctx_len={}",
        manifest_permissions,
        context_json.len()
    );

    // ── 调用 ──
    let rt = crate::wasm::get_wasm_runtime();
    let guard = rt
        .read()
        .map_err(|e| anyhow::anyhow!("运行时锁中毒: {e}"))?;

    // 注入上下文到插件 config（使用保留键 action.context，非内部键）
    {
        let mut instances = guard.instances_for_action();
        if let Some(inst) = instances.get_mut(&plugin_id) {
            inst.store
                .data_mut()
                .config
                .insert("action.context".to_string(), context_json.clone());
        } else {
            return Err(anyhow::anyhow!("插件 {plugin_id} 未加载到运行时"));
        }
    }

    // 调用 WASM 函数
    // 插件通过 config_get("action.context") 获取上下文
    match guard.call_plugin_func(&plugin_id, &func, 0, 0) {
        Ok(_) => Ok(true),
        Err(e) => Err(anyhow::anyhow!("功能键调用失败: {e}")),
    }
}

// ═══════════════════════════════════════════════════════════
// 事件总线 API
// ═══════════════════════════════════════════════════════════

/// 事件推送流 — frb 将此 StreamSink 映射为 Dart `Stream<Uint8List>`。
///
/// Flutter 端通过 `apiEventStream().listen(...)` 消费事件，
/// 无需定时轮询。线程通过 blocking_recv 阻塞等待新事件，
/// Sink 关闭（Flutter 取消订阅）时自动退出。
pub fn api_event_stream(s: crate::frb_generated::StreamSink<Vec<u8>>) {
    let mut rx = crate::event_bus::subscribe();
    std::thread::spawn(move || {
        loop {
            match rx.blocking_recv() {
                Ok(event) => {
                    let json = serde_json::to_vec(&event).unwrap_or_default();
                    if s.add(json).is_err() {
                        break; // Sink 已关闭
                    }
                }
                Err(tokio::sync::broadcast::error::RecvError::Closed) => break,
                Err(tokio::sync::broadcast::error::RecvError::Lagged(n)) => {
                    let resync = crate::event_bus::Event::FullResync {
                        lost_count: n,
                        reason: format!("broadcast lagged {} events", n),
                    };
                    let json = serde_json::to_vec(&resync).unwrap_or_default();
                    if s.add(json).is_err() {
                        break;
                    }
                }
            }
        }
    });
}

pub fn api_event_poll() -> anyhow::Result<Vec<serde_json::Value>> {
    let mut rx = crate::event_bus::subscribe();
    let mut events = Vec::new();
    let mut lagged_count: u64 = 0;

    loop {
        match rx.try_recv() {
            Ok(event) => events.push(serde_json::to_value(&event)?),
            Err(tokio::sync::broadcast::error::TryRecvError::Empty) => break,
            Err(tokio::sync::broadcast::error::TryRecvError::Closed) => break,
            Err(tokio::sync::broadcast::error::TryRecvError::Lagged(n)) => {
                lagged_count += n;
                continue;
            }
        }
    }

    if lagged_count > 0 {
        let resync = crate::event_bus::Event::FullResync {
            lost_count: lagged_count,
            reason: format!("broadcast buffer overflow: {} events dropped", lagged_count),
        };
        events.insert(0, serde_json::to_value(&resync)?);
    }

    Ok(events)
}

/// 发布事件 — event_type 白名单校验 + payload 合法性校验
pub fn api_event_publish(event_type: String, payload_json: String) -> anyhow::Result<bool> {
    if !crate::event_bus::Event::is_valid_event_type(&event_type) {
        return Err(anyhow::anyhow!("未知事件类型: {}", event_type));
    }
    // 校验 payload 为合法 JSON（防止结构注）
    let payload: serde_json::Value = serde_json::from_str(&payload_json)
        .map_err(|e| anyhow::anyhow!("payload_json 不是有效 JSON: {e}"))?;

    let full_json = json!({
        "type": event_type,
        "data": payload,
    });
    let event: crate::event_bus::Event = serde_json::from_value(full_json)?;
    crate::event_bus::publish(event);
    Ok(true)
}

// ═══════════════════════════════════════════════════════════
// 联系人 API
// ═══════════════════════════════════════════════════════════

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct ContactInfo {
    pub id: String,
    pub name: String,
    pub email: String,
    #[serde(default)]
    pub phone: Option<String>,
    #[serde(default)]
    pub group_name: Option<String>,
    #[serde(default)]
    pub avatar_url: Option<String>,
}

// ═══════════════════════════════════════════════════════════
// 联系人 API — 委托 contact 子模块 (redb 持久化)
// ═══════════════════════════════════════════════════════════

/// 获取联系人列表
pub fn api_fetch_contacts() -> anyhow::Result<Vec<ContactInfo>> {
    contact::api_contact_fetch_all()
}

/// 添加联系人
pub fn api_add_contact(
    name: String,
    email: String,
    phone: Option<String>,
    group_name: Option<String>,
) -> anyhow::Result<ContactInfo> {
    contact::api_contact_add(name, email, phone, group_name)
}

/// 更新联系人
pub fn api_update_contact(
    id: String,
    name: Option<String>,
    email: Option<String>,
    phone: Option<String>,
    group_name: Option<String>,
) -> anyhow::Result<bool> {
    contact::api_contact_update(id, name, email, phone, group_name)
}

/// 删除联系人
pub fn api_delete_contact(id: String) -> anyhow::Result<bool> {
    contact::api_contact_delete(id)
}

// ═══════════════════════════════════════════════════════════
// 子模块声明 — 按子系统拆分，消除 589 行单文件
// ═══════════════════════════════════════════════════════════

pub mod account;
pub mod ai;
pub mod canvas;
pub mod cleanup;
pub mod contact;
pub mod e2ee;
pub mod export;
pub mod offline;
pub mod rule;
pub mod storage;

// Canvas 像素画布 API
pub use canvas::*;

// ═══════════════════════════════════════════════════════════
// 存储引擎直通轨 — 薄包装函数 (FRB codegen 扫描入口)
//
// FRB 只扫描 rust_input (crate::api) 中直接定义的 pub fn，
// 子模块函数需在此处显式委托，Dart 侧才能生成绑定。
// Rust 内部仍可直接调用 storage::* 函数。
// ═══════════════════════════════════════════════════════════

/// 初始化存储引擎（直通轨惰性初始化）
#[cfg_attr(feature = "flutter", frb(sync))]
pub fn api_storage_init() -> anyhow::Result<bool> {
    storage::api_storage_init()
}

/// 搜索邮件（直通轨，支持多条件过滤）
pub fn api_storage_search(
    text: Option<String>,
    folder: Option<String>,
    is_read: Option<bool>,
    is_starred: Option<bool>,
    has_attachments: Option<bool>,
    limit: Option<usize>,
    offset: Option<usize>,
) -> anyhow::Result<Vec<MailInfo>> {
    storage::api_storage_search(
        text,
        folder,
        is_read,
        is_starred,
        has_attachments,
        limit,
        offset,
    )
}

/// 切换已读状态（直通轨）
#[cfg_attr(feature = "flutter", frb(sync))]
pub fn api_storage_toggle_read(mail_id: String) -> anyhow::Result<bool> {
    storage::api_storage_toggle_read(mail_id)
}

/// 切换星标状态（直通轨）
#[cfg_attr(feature = "flutter", frb(sync))]
pub fn api_storage_toggle_star(mail_id: String) -> anyhow::Result<bool> {
    storage::api_storage_toggle_star(mail_id)
}

/// 删除邮件（直通轨）
#[cfg_attr(feature = "flutter", frb(sync))]
pub fn api_storage_delete(mail_id: String) -> anyhow::Result<bool> {
    storage::api_storage_delete(mail_id)
}

/// 获取单封邮件（直通轨）
#[cfg_attr(feature = "flutter", frb(sync))]
pub fn api_storage_fetch_mail(mail_id: String) -> anyhow::Result<Option<MailInfo>> {
    storage::api_storage_fetch_mail(mail_id)
}

/// 按文件夹获取邮件列表（直通轨）
pub fn api_storage_fetch_inbox(
    folder: String,
    limit: u32,
    offset: u32,
) -> anyhow::Result<Vec<MailInfo>> {
    storage::api_storage_fetch_inbox(folder, limit, offset)
}

/// IMAP 风格查询字符串搜索（直通轨）
pub fn api_storage_search_query(query: String) -> anyhow::Result<SearchResult> {
    storage::api_storage_search_query(query)
}

// ═══════════════════════════════════════════════════════════
// 兼容层 — FRB 生成代码仍引用旧函数名，委托到直通轨
// ═══════════════════════════════════════════════════════════

/// 获取收件箱（兼容旧名，委托 storage 直通轨）
pub fn api_fetch_inbox(folder: String, limit: u32, offset: u32) -> anyhow::Result<Vec<MailInfo>> {
    storage::api_storage_fetch_inbox(folder, limit, offset)
}

/// 获取单封邮件（兼容旧名，委托 storage 直通轨）
pub fn api_fetch_mail(mail_id: String) -> anyhow::Result<MailInfo> {
    storage::api_storage_fetch_mail(mail_id)?.ok_or_else(|| anyhow::anyhow!("邮件不存在"))
}

/// 删除邮件（兼容旧名，委托 storage 直通轨）
pub fn api_delete_mail(mail_id: String) -> anyhow::Result<bool> {
    storage::api_storage_delete(mail_id)
}

/// 搜索邮件（兼容旧名，委托 storage 直通轨）
pub fn api_search_mails(query: String) -> anyhow::Result<SearchResult> {
    storage::api_storage_search_query(query)
}

/// 切换星标（兼容旧名，委托 storage 直通轨）
pub fn api_toggle_star(mail_id: String) -> anyhow::Result<bool> {
    storage::api_storage_toggle_star(mail_id)
}

/// 切换已读（兼容旧名，委托 storage 直通轨）
pub fn api_toggle_read(mail_id: String) -> anyhow::Result<bool> {
    storage::api_storage_toggle_read(mail_id)
}

// ═══════════════════════════════════════════════════════════
// 账户管理直通轨 — FRB codegen 扫描入口
// ═══════════════════════════════════════════════════════════

/// 保存账户（直通轨）
pub fn api_account_save(
    name: String,
    email: String,
    password: String,
    imap_host: String,
    imap_port: u16,
    smtp_host: String,
    smtp_port: u16,
    auth_type: String,
) -> anyhow::Result<account::AccountListItem> {
    account::api_account_save(
        name, email, password, imap_host, imap_port, smtp_host, smtp_port, auth_type,
    )
}

/// 列出所有账户（直通轨）
pub fn api_account_list() -> anyhow::Result<Vec<account::AccountListItem>> {
    account::api_account_list()
}

/// 删除账户（直通轨）
pub fn api_account_delete(id: String) -> anyhow::Result<bool> {
    account::api_account_delete(id)
}

/// 测试账户连接（直通轨）
pub fn api_account_test_connection(id: String) -> anyhow::Result<account::ConnectionTestResult> {
    account::api_account_test_connection(id)
}

/// 切换活跃账户（直通轨）
pub fn api_account_set_active(id: String) -> anyhow::Result<bool> {
    account::api_account_set_active(id)
}

// ═══════════════════════════════════════════════════════════
// E2EE 直通轨 — FRB codegen 扫描入口
// ═══════════════════════════════════════════════════════════

/// 生成 PGP 密钥对
pub fn api_e2ee_generate_keypair(
    user_id: String,
    passphrase: String,
) -> anyhow::Result<e2ee::E2EEKeyInfo> {
    e2ee::api_e2ee_generate_keypair(user_id, passphrase)
}

/// 导出公钥
pub fn api_e2ee_export_public_key(fingerprint: String) -> anyhow::Result<String> {
    e2ee::api_e2ee_export_public_key(fingerprint)
}

/// 导入公钥
pub fn api_e2ee_import_public_key(armored_key: String) -> anyhow::Result<e2ee::E2EEKeyInfo> {
    e2ee::api_e2ee_import_public_key(armored_key)
}

/// 加载私钥
pub fn api_e2ee_load_private_key(
    fingerprint: String,
    passphrase: String,
) -> anyhow::Result<e2ee::E2EEOperationResult> {
    e2ee::api_e2ee_load_private_key(fingerprint, passphrase)
}

/// 列出密钥
pub fn api_e2ee_list_keys() -> anyhow::Result<Vec<e2ee::E2EEKeyInfo>> {
    e2ee::api_e2ee_list_keys()
}

/// 删除密钥
pub fn api_e2ee_delete_key(fingerprint: String) -> anyhow::Result<e2ee::E2EEOperationResult> {
    e2ee::api_e2ee_delete_key(fingerprint)
}

/// 加密邮件
pub fn api_e2ee_encrypt_mail(plaintext: String, recipient_email: String) -> anyhow::Result<String> {
    e2ee::api_e2ee_encrypt_mail(plaintext, recipient_email)
}

/// 解密邮件
pub fn api_e2ee_decrypt_mail(ciphertext: String) -> anyhow::Result<String> {
    e2ee::api_e2ee_decrypt_mail(ciphertext)
}

// ═══════════════════════════════════════════════════════════
// 离线队列直通轨 — FRB codegen 扫描入口
// ═══════════════════════════════════════════════════════════

/// 入队离线操作
pub fn api_offline_enqueue(
    op_type: String,
    params: std::collections::HashMap<String, String>,
    priority: Option<u8>,
) -> anyhow::Result<bool> {
    offline::api_offline_enqueue(op_type, params, priority)
}

/// 列出所有离线操作
pub fn api_offline_list() -> anyhow::Result<Vec<offline::OfflineOpInfo>> {
    offline::api_offline_list()
}

/// 获取队列大小
pub fn api_offline_size() -> anyhow::Result<u32> {
    offline::api_offline_size()
}

/// 清空队列
pub fn api_offline_clear() -> anyhow::Result<bool> {
    offline::api_offline_clear()
}

/// 设置网络状态
pub fn api_offline_set_network(status: String) -> anyhow::Result<bool> {
    offline::api_offline_set_network(status)
}

/// 手动触发重放
pub fn api_offline_replay() -> anyhow::Result<u32> {
    offline::api_offline_replay()
}

// ═══════════════════════════════════════════════════════════
// 规则引擎直通轨 — FRB codegen 扫描入口
// ═══════════════════════════════════════════════════════════

/// 添加规则
pub fn api_rule_add(rule_info: rule::RuleInfo) -> anyhow::Result<String> {
    rule::api_rule_add(rule_info)
}

/// 获取规则
pub fn api_rule_get(id: String) -> anyhow::Result<Option<rule::RuleInfo>> {
    rule::api_rule_get(id)
}

/// 列出规则 ID
pub fn api_rule_list() -> anyhow::Result<Vec<String>> {
    rule::api_rule_list()
}

/// 删除规则
pub fn api_rule_delete(id: String) -> anyhow::Result<bool> {
    rule::api_rule_delete(id)
}

/// 更新规则
pub fn api_rule_update(
    id: String,
    patch: std::collections::HashMap<String, String>,
) -> anyhow::Result<bool> {
    rule::api_rule_update(id, patch)
}

/// 设置启用状态
pub fn api_rule_set_enabled(id: String, enabled: bool) -> anyhow::Result<bool> {
    rule::api_rule_set_enabled(id, enabled)
}

/// 复制规则
pub fn api_rule_duplicate(id: String, new_name: Option<String>) -> anyhow::Result<Option<String>> {
    rule::api_rule_duplicate(id, new_name)
}

/// 执行规则匹配 + 动作
pub fn api_rule_execute(
    fields: std::collections::HashMap<String, String>,
    folder: Option<String>,
    mode: Option<String>,
    mail_id: String,
) -> anyhow::Result<rule::RuleExecuteResult> {
    rule::api_rule_execute(fields, folder, mode, mail_id)
}

/// 规则统计
pub fn api_rule_stats() -> anyhow::Result<std::collections::HashMap<String, u32>> {
    rule::api_rule_stats()
}

/// 导出规则 JSON
pub fn api_rule_export() -> anyhow::Result<String> {
    rule::api_rule_export()
}

/// 导入规则 JSON
pub fn api_rule_import(json: String) -> anyhow::Result<u32> {
    rule::api_rule_import(json)
}

/// 清空规则
pub fn api_rule_clear() -> anyhow::Result<bool> {
    rule::api_rule_clear()
}

// ═══════════════════════════════════════════════════════════
// 数据导出直通轨 — FRB codegen 扫描入口
// ═══════════════════════════════════════════════════════════

/// 导出邮件为 CSV
pub fn api_export_mails_csv(folder: Option<String>, limit: Option<u32>) -> anyhow::Result<String> {
    export::api_export_mails_csv(folder, limit)
}

/// 导出邮件为 HTML
pub fn api_export_mails_html(folder: Option<String>, limit: Option<u32>) -> anyhow::Result<String> {
    export::api_export_mails_html(folder, limit)
}

/// 导出邮件为 JSON
pub fn api_export_mails_json(folder: Option<String>, limit: Option<u32>) -> anyhow::Result<String> {
    export::api_export_mails_json(folder, limit)
}

/// 导出联系人为 vCard
pub fn api_export_contacts_vcf() -> anyhow::Result<String> {
    export::api_export_contacts_vcf()
}

/// 导出联系人为 CSV
pub fn api_export_contacts_csv() -> anyhow::Result<String> {
    export::api_export_contacts_csv()
}

/// 导出联系人为 JSON
pub fn api_export_contacts_json() -> anyhow::Result<String> {
    export::api_export_contacts_json()
}

// ═══════════════════════════════════════════════════════════
// 清理向导直通轨 — FRB codegen 扫描入口
// ═══════════════════════════════════════════════════════════

/// 获取清理预设列表
pub fn api_cleanup_presets() -> anyhow::Result<Vec<cleanup::CleanupPresetInfo>> {
    cleanup::api_cleanup_presets()
}

/// 分析存储
pub fn api_cleanup_analyze(preset_name: String) -> anyhow::Result<cleanup::CleanupAnalysisResult> {
    cleanup::api_cleanup_analyze(preset_name)
}

/// 执行清理
pub fn api_cleanup_execute(preset_name: String) -> anyhow::Result<u32> {
    cleanup::api_cleanup_execute(preset_name)
}

/// 估算可释放空间
pub fn api_cleanup_estimate(preset_name: String) -> anyhow::Result<u64> {
    cleanup::api_cleanup_estimate(preset_name)
}

// ═══════════════════════════════════════════════════════════
// AI 集成直通轨 — FRB codegen 扫描入口
// ═══════════════════════════════════════════════════════════

/// 配置 AI 后端（自动探测协议 + 自动判定信任等级）
pub fn api_ai_setup(
    endpoint: String,
    api_key: Option<String>,
    model: Option<String>,
) -> anyhow::Result<ai::AiBackendInfo> {
    ai::api_ai_setup(endpoint, api_key, model)
}

/// 确认隐私风险
pub fn api_ai_confirm_privacy() -> anyhow::Result<bool> {
    ai::api_ai_confirm_privacy()
}

/// 获取 AI 状态
pub fn api_ai_status() -> anyhow::Result<ai::AiStatus> {
    ai::api_ai_status()
}

/// 检查 AI 是否可用
pub fn api_ai_is_available() -> anyhow::Result<bool> {
    ai::api_ai_is_available()
}

/// 通用 Chat 请求
pub fn api_ai_chat(
    prompt: String,
    system_prompt: Option<String>,
    model: Option<String>,
) -> anyhow::Result<String> {
    ai::api_ai_chat(prompt, system_prompt, model)
}

/// 邮件摘要
pub fn api_ai_summarize(text: String) -> anyhow::Result<String> {
    ai::api_ai_summarize(text)
}

/// 邮件翻译
pub fn api_ai_translate(text: String, target_lang: Option<String>) -> anyhow::Result<String> {
    ai::api_ai_translate(text, target_lang)
}

/// AI 回复草稿
pub fn api_ai_reply_draft(original_email: String, tone: Option<String>) -> anyhow::Result<String> {
    ai::api_ai_reply_draft(original_email, tone)
}

// 向后兼容包装（frb_generated.rs 旧版引用，codegen 后删除）
pub fn api_ai_setup_ollama(host: String) -> anyhow::Result<bool> {
    ai::api_ai_setup(host, None, None).map(|_| true)
}
pub fn api_ai_setup_openai(
    endpoint: String,
    api_key: String,
    model: Option<String>,
) -> anyhow::Result<bool> {
    ai::api_ai_setup(endpoint, Some(api_key), model).map(|_| true)
}

// ═══════════════════════════════════════════════════════════
// IMAP IDLE 推送直通轨 — FRB codegen 扫描入口
// ═══════════════════════════════════════════════════════════

/// 启动 IMAP IDLE 推送监听
///
/// 从配置读取 IMAP 连接信息，启动后台 IDLE 线程。
/// 新邮件到达时通过 EventBus 发布 MailReceived 事件。
pub fn api_idle_start(folder: Option<String>) -> anyhow::Result<bool> {
    let mut watcher = crate::lock_or_recover(&IDLE_WATCHER, "IDLE_WATCHER");

    // 先停止已有监视器
    if let Some(w) = watcher.as_mut() {
        w.stop();
    }

    let imap_host = crate::config::config_get_string("accounts.imap_host")
        .or_else(|| crate::config::config_get_string("server.imap.host"))
        .unwrap_or_default();
    let imap_port = crate::config::config_get_int("accounts.imap_port")
        .or_else(|| crate::config::config_get_int("server.imap.port"))
        .unwrap_or(993) as u16;
    let username = crate::config::config_get_string("accounts.username")
        .or_else(|| crate::config::config_get_string("accounts.email"))
        .unwrap_or_default();
    let password = {
        let vault = crate::vault::global_vault();
        let acct_id = crate::config::config_get_string("accounts.id").unwrap_or_default();
        if vault.is_initialized() && !acct_id.is_empty() {
            vault
                .get(&format!("account:{acct_id}:password"))
                .unwrap_or_default()
        } else {
            String::new()
        }
    };
    let folder = folder.unwrap_or_else(|| "INBOX".to_string());

    if imap_host.is_empty() || username.is_empty() {
        return Err(anyhow::anyhow!("IMAP 未配置，无法启动 IDLE"));
    }

    let w = crate::protocol::imap::idle::IdleWatcher::start(
        imap_host, imap_port, username, password, folder,
    );
    *watcher = Some(w);
    Ok(true)
}

/// 停止 IMAP IDLE 推送监听
pub fn api_idle_stop() -> anyhow::Result<bool> {
    let mut watcher = crate::lock_or_recover(&IDLE_WATCHER, "IDLE_WATCHER");
    if let Some(w) = watcher.as_mut() {
        w.stop();
    }
    *watcher = None;
    Ok(true)
}

/// 查询 IDLE 是否正在运行
pub fn api_idle_is_running() -> anyhow::Result<bool> {
    let watcher = crate::lock_or_recover(&IDLE_WATCHER, "IDLE_WATCHER");
    Ok(watcher.as_ref().is_some_and(|w| w.is_running()))
}

// ═══════════════════════════════════════════════════════════
// 模板引擎直通轨 — FRB codegen 扫描入口
// ═══════════════════════════════════════════════════════════

/// 渲染模板
///
/// template: 模板字符串，支持 {{var}} {{#if}} {{#each}} {{>partial}} 语法
/// context_json: 变量上下文 JSON 字符串（如 {"name":"Alice","items":["A","B"]}）
/// partials_json: 局部模板注册表 JSON（如 {"header":"<h1>{{title}}</h1>"}）
pub fn api_template_render(
    template: String,
    context_json: String,
    partials_json: Option<String>,
) -> anyhow::Result<String> {
    let ctx: crate::template::Context = serde_json::from_str(&context_json)
        .map_err(|e| anyhow::anyhow!("context JSON 解析失败: {e}"))?;
    let partials: crate::template::Partials = match partials_json {
        Some(s) => {
            serde_json::from_str(&s).map_err(|e| anyhow::anyhow!("partials JSON 解析失败: {e}"))?
        }
        None => crate::template::Partials::new(),
    };
    crate::template::render_with_partials(&template, &ctx, &partials)
        .map_err(|e| anyhow::anyhow!("模板渲染失败: {e}"))
}

/// 验证模板语法（不执行渲染）
pub fn api_template_validate(template: String) -> anyhow::Result<bool> {
    let ctx = crate::template::Context::new();
    crate::template::render(&template, &ctx).map_err(|e| anyhow::anyhow!("模板语法错误: {e}"))?;
    Ok(true)
}

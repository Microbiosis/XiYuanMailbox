// manifest.rs — 插件元数据解析器
//
// 从 Lua 源码注释中提取插件的身份、权限和签名信息。
// 解析格式：--@field: value
//
// 示例：
//   --@name: 邮件翻译插件
//   --@id: com.github.username.mail_translator
//   --@version: 1.0.0
//   --@permission: network
//   --@permission: vault.read
//   --@description: 调用 AI 翻译邮件正文
//   --@author: 张三
//   --@url: https://github.com/username/mail_translator

use std::collections::HashSet;

/// 插件权限（基于能力的权限模型）
#[derive(Clone, Debug, PartialEq, Eq, Hash)]
pub enum Permission {
    /// 网络访问（调用外部 API）
    Network,
    /// 读取密钥金库中的 API Key
    VaultRead,
    /// 写入密钥金库
    VaultWrite,
    /// 读取邮件内容
    MailRead,
    /// 修改邮件状态（标记已读/移动文件夹）
    MailWrite,
    /// 发送邮件
    MailSend,
    /// 读取文件系统（限定在插件自身目录）
    FileRead,
    /// 写入文件系统（限定在插件自身目录）
    FileWrite,
    /// 系统通知
    Notification,
    /// 访问贝叶斯分类器
    BayesClassify,
    /// 贝叶斯训练
    BayesTrain,
}

impl Permission {
    pub fn parse(s: &str) -> Option<Self> {
        match s.trim().to_lowercase().as_str() {
            "network" => Some(Permission::Network),
            "vault.read" | "vault read" => Some(Permission::VaultRead),
            "vault.write" | "vault write" => Some(Permission::VaultWrite),
            "mail.read" | "mail read" => Some(Permission::MailRead),
            "mail.write" | "mail write" => Some(Permission::MailWrite),
            "mail.send" | "mail send" => Some(Permission::MailSend),
            "file.read" | "file read" => Some(Permission::FileRead),
            "file.write" | "file write" => Some(Permission::FileWrite),
            "notification" => Some(Permission::Notification),
            "bayes.classify" | "bayes classify" => Some(Permission::BayesClassify),
            "bayes.train" | "bayes train" => Some(Permission::BayesTrain),
            _ => None,
        }
    }

    pub fn danger_level(&self) -> u8 {
        match self {
            Permission::Network => 3,
            Permission::VaultRead => 3,
            Permission::VaultWrite => 4,
            Permission::MailRead => 2,
            Permission::MailWrite => 2,
            Permission::MailSend => 3,
            Permission::FileRead => 2,
            Permission::FileWrite => 2,
            Permission::Notification => 1,
            Permission::BayesClassify => 1,
            Permission::BayesTrain => 1,
        }
    }

    /// 返回权限的字符串表示（如 "mail.read"）
    pub fn to_str(&self) -> &'static str {
        match self {
            Permission::Network => "network",
            Permission::VaultRead => "vault.read",
            Permission::VaultWrite => "vault.write",
            Permission::MailRead => "mail.read",
            Permission::MailWrite => "mail.write",
            Permission::MailSend => "mail.send",
            Permission::FileRead => "file.read",
            Permission::FileWrite => "file.write",
            Permission::Notification => "notification",
            Permission::BayesClassify => "bayes.classify",
            Permission::BayesTrain => "bayes.train",
        }
    }
}

/// 域名反转 ID 的校验结果
#[derive(Clone, Debug, PartialEq)]
pub enum DomainVerify {
    /// ID 格式正确
    Valid,
    /// 格式错误（不是 com.xxx.yyy 格式）
    InvalidFormat,
    /// 声明域名与下载域名不匹配（高危）
    Mismatch { declared: String, actual: String },
    /// ID 缺失
    Missing,
}

/// 插件元数据
#[derive(Clone, Debug, Default)]
pub struct Manifest {
    pub name: Option<String>,
    pub id: Option<String>,
    pub version: Option<String>,
    pub description: Option<String>,
    pub author: Option<String>,
    pub url: Option<String>,
    /// 插件申请的所有权限
    pub permissions: HashSet<Permission>,
    pub raw: Vec<(String, String)>,
}

impl Manifest {
    pub fn name_or(&self, default: &str) -> String {
        self.name.clone().unwrap_or_else(|| default.to_string())
    }

    pub fn id_or(&self, default: &str) -> String {
        self.id.clone().unwrap_or_else(|| default.to_string())
    }
}

/// 解析 Lua 源码中的 @field: value 注释，返回
///  - 提取出的 Manifest
///  - 剥离注释后的纯代码（用于后续沙箱执行）
pub fn parse(source: &str) -> (Manifest, String) {
    let mut manifest = Manifest::default();
    let mut clean_lines = Vec::with_capacity(source.lines().count());

    for line in source.lines() {
        let trimmed = line.trim_start();
        if let Some(rest) = trimmed.strip_prefix("--@") {
            // 解析 --@field: value 或 --@field value
            if let Some((key, value)) = parse_annotation(rest) {
                process_annotation(&mut manifest, &key, &value);
            }
            // 注释行不加入 clean_lines
        } else if trimmed.starts_with("--") {
            // 普通注释，跳过但不处理
        } else {
            clean_lines.push(line);
        }
    }

    (manifest, clean_lines.join("\n"))
}

fn parse_annotation(s: &str) -> Option<(String, String)> {
    // 支持 --@field: value 和 --@field value 两种格式
    if let Some(pos) = s.find(':') {
        let key = s[..pos].trim().to_lowercase();
        let value = s[pos + 1..].trim().to_string();
        Some((key, value))
    } else if let Some(pos) = s.find(|c: char| c.is_whitespace()) {
        let key = s[..pos].trim().to_lowercase();
        let value = s[pos..].trim().to_string();
        Some((key, value))
    } else {
        None
    }
}

fn process_annotation(m: &mut Manifest, key: &str, value: &str) {
    m.raw.push((key.to_string(), value.to_string()));

    match key {
        "name" => m.name = Some(value.to_string()),
        "id" => m.id = Some(value.to_string()),
        "version" => m.version = Some(value.to_string()),
        "description" | "desc" => m.description = Some(value.to_string()),
        "author" => m.author = Some(value.to_string()),
        "url" | "homepage" => m.url = Some(value.to_string()),
        "permission" | "perm" => {
            // 逗号分隔的权限列表
            for p in value.split(',') {
                if let Some(perm) = Permission::parse(p) {
                    m.permissions.insert(perm);
                }
            }
        }
        _ => {} // 忽略未知字段
    }
}

/// 校验插件 ID 是否为合法的反转域名格式
pub fn verify_domain_id(id: &str, download_url: Option<&str>) -> DomainVerify {
    // 必须至少包含 2 个点（com.github.xxx）
    let parts: Vec<&str> = id.split('.').collect();
    if parts.len() < 3 {
        return DomainVerify::InvalidFormat;
    }

    // 前两段应该是 TLD + 域名（如 com.github）
    if parts[0].is_empty() || parts[1].is_empty() {
        return DomainVerify::InvalidFormat;
    }

    // 如果有下载 URL，检查域名是否与 ID 前两段匹配
    if let Some(url) = download_url {
        // 取 ID 的前两段组成域名：com.github → github.com
        let declared_domain = format!("{}.{}", parts[1], parts[0]); // github.com
        if let Some(actual_domain) = extract_domain(url) {
            if actual_domain != declared_domain
                && !actual_domain.ends_with(&format!(".{declared_domain}"))
                && declared_domain != "localhost.localhost"
            {
                return DomainVerify::Mismatch {
                    declared: declared_domain,
                    actual: actual_domain,
                };
            }
        }
    }

    DomainVerify::Valid
}

fn extract_domain(url: &str) -> Option<String> {
    // 从 URL 中提取域名
    let s = url
        .trim_start_matches("https://")
        .trim_start_matches("http://")
        .trim_start_matches("git@")
        .replace(':', "/");

    let domain = s.split('/').next()?.split('@').next_back()?;
    Some(domain.to_lowercase())
}

/// 评估插件的总体风险等级 (0-10)
pub fn risk_assessment(manifest: &Manifest) -> u8 {
    let mut score: u8 = 0;

    // 域名验证
    if let Some(ref id) = manifest.id {
        if verify_domain_id(id, manifest.url.as_deref()) != DomainVerify::Valid {
            score += 5;
        }
    } else {
        score += 3; // 无 ID
    }

    // 权限风险累加
    for perm in &manifest.permissions {
        score += perm.danger_level();
    }

    score.min(10)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_parse_basic_manifest() {
        let source = r#"
--@name: 邮件翻译
--@id: com.github.alice.translator
--@version: 1.0.0
--@permission: network, vault.read
--@description: AI 翻译邮件

local function translate(text)
    return "translated"
end
return { run = translate }
"#;

        let (manifest, clean) = parse(source);

        assert_eq!(manifest.name.as_deref(), Some("邮件翻译"));
        assert_eq!(manifest.id.as_deref(), Some("com.github.alice.translator"));
        assert_eq!(manifest.version.as_deref(), Some("1.0.0"));
        assert!(manifest.permissions.contains(&Permission::Network));
        assert!(manifest.permissions.contains(&Permission::VaultRead));
        assert_eq!(manifest.permissions.len(), 2);

        // 验证代码中不含注释
        assert!(!clean.contains("--@"));
        assert!(clean.contains("local function translate"));
    }

    #[test]
    fn test_verify_domain_valid() {
        assert_eq!(
            verify_domain_id(
                "com.github.alice.plugin",
                Some("https://github.com/alice/plugin")
            ),
            DomainVerify::Valid
        );
    }

    #[test]
    fn test_verify_domain_mismatch() {
        let result = verify_domain_id("com.github.alice.plugin", Some("https://evil.com/plugin"));
        assert!(matches!(result, DomainVerify::Mismatch { .. }));
    }

    #[test]
    fn test_verify_domain_invalid() {
        assert_eq!(
            verify_domain_id("myplugin", None),
            DomainVerify::InvalidFormat
        );
    }

    #[test]
    fn test_parse_multiple_permissions() {
        let source = "--@permission: network\n--@permission: mail.read, mail.write\n";
        let (m, _) = parse(source);
        assert!(m.permissions.contains(&Permission::Network));
        assert!(m.permissions.contains(&Permission::MailRead));
        assert!(m.permissions.contains(&Permission::MailWrite));
    }

    #[test]
    fn test_no_manifest_in_code() {
        let source = "local x = 1\nreturn x";
        let (m, clean) = parse(source);
        assert!(m.name.is_none());
        assert!(m.permissions.is_empty());
        assert_eq!(clean, source);
    }

    #[test]
    fn test_risk_high_permissions() {
        let mut m = Manifest::default();
        m.permissions.insert(Permission::Network);
        m.permissions.insert(Permission::VaultWrite);
        m.permissions.insert(Permission::MailSend);
        let risk = risk_assessment(&m);
        // 3(network) + 4(vault.write) + 3(mail.send) + 3(no_id) = 13, capped at 10
        assert!(risk >= 8);
    }

    #[test]
    fn test_extract_domain() {
        assert_eq!(
            extract_domain("https://github.com/user/repo"),
            Some("github.com".into())
        );
        assert_eq!(
            extract_domain("https://gitlab.com/x/y"),
            Some("gitlab.com".into())
        );
    }
}

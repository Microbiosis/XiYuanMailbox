# manifest

> 插件元数据解析器 + 域名校验 + 风险评估

## 文件

`manifest.rs` (359 行)

## 核心结构

```rust
pub struct Manifest {
    pub name: Option<String>,
    pub id: Option<String>,       // 反转域名格式 com.github.xxx
    pub version: Option<String>,
    pub description: Option<String>,
    pub author: Option<String>,
    pub url: Option<String>,
    pub permissions: HashSet<Permission>,
    pub raw: Vec<(String, String)>,
}

pub enum Permission {
    Network, VaultRead, VaultWrite, MailRead, MailWrite, MailSend,
    FileRead, FileWrite, Notification, BayesClassify, BayesTrain,
}

pub enum DomainVerify { Valid, InvalidFormat, Mismatch { declared, actual }, Missing }
```

## 解析格式

从 Lua 源码注释中提取 `--@field: value`：

```lua
--@name: 邮件翻译插件
--@id: com.github.username.mail_translator
--@version: 1.0.0
--@permission: network, vault.read
--@description: 调用 AI 翻译邮件正文
```

## API

| 函数 | 功能 |
|------|------|
| parse(source) | 解析注释 → (Manifest, 剥离注释后的纯代码) |
| verify_domain_id(id, url) | 校验反转域名 ID 格式 + 下载域名匹配 |
| risk_assessment(manifest) | 评估总体风险等级 (0-10) |

## 权限风险等级

| 权限 | 等级 |
|------|------|
| Notification, BayesClassify, BayesTrain | 1 (低) |
| MailRead, MailWrite, FileRead, FileWrite | 2 (中) |
| Network, VaultRead, MailSend | 3 (高) |
| VaultWrite | 4 (极高) |

## 关联

- [[plugin_loader]] — 调用 parse() + verify + risk_assessment
- [[feed]] — 订阅源安装时校验
- [[plugin_sandbox]] — 权限注入

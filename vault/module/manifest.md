# manifest

> 最后核对：2026-12-12（依据：`rust/src/manifest.rs`、`rust/src/plugin_loader.rs`、`rust/src/feed.rs`、`rust/src/wasm/imports.rs`）

> 插件元数据解析器 + 域名校验 + 风险评估

## 文件

`rust/src/manifest.rs` (359 行)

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

从插件源码注释中提取 `--@field: value`（也支持 `--@field value`）：

```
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
| verify_domain_id(id, url) | 校验反转域名 ID 格式（≥3 段）+ 下载域名匹配 |
| risk_assessment(manifest) | 评估总体风险等级 (0-10) |

风险评分：无 ID +3；域名校验不通过 +5；再累加各权限的 `danger_level()`，上限 10。

## 权限风险等级

| 权限 | 等级 |
|------|------|
| Notification, BayesClassify, BayesTrain | 1 (低) |
| MailRead, MailWrite, FileRead, FileWrite | 2 (中) |
| Network, VaultRead, MailSend | 3 (高) |
| VaultWrite | 4 (极高) |

## 关联

- [[plugin_loader]] — 调用 parse() + verify_domain_id + risk_assessment
- [[feed]] — 订阅源安装时解析清单
- `rust/src/wasm/imports.rs` — 插件运行时的权限校验（`check_permission` 实际只校验 `mail.read` 与 `notification`）

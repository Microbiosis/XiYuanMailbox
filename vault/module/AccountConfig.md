# AccountConfig

> 账户配置结构

> 最后核对：2026-12-12（依据：rust/src/protocol/account.rs、rust/src/protocol/pool.rs）

## 定义

`protocol/account.rs`（相对 `rust/src/`）

```rust
pub struct AccountConfig {
    pub email: String,
    pub name: String,
    pub imap_host: String,
    pub imap_port: u16,
    pub smtp_host: String,
    pub smtp_port: u16,
    pub auth: AuthMethod,
}

pub enum AuthMethod {
    Password { username: String, password: String },
    OAuth2 { access_token: String, refresh_token: Option<String>, token_url: String },
}
```

`AuthMethod` 带 `#[serde(tag = "type")]`（变体名 `password` / `oauth2`）；`password`、`access_token`、`refresh_token` 标 `#[serde(skip_serializing)]`，不随配置序列化输出。

## 来源

Rust 内部类型：仅 `protocol/pool.rs` 使用（`connect(pool, config)` 与 `SessionPool.configs`）。

Flutter 侧账户不走这个结构：`api/account.rs` 的 `api_account_save(name, email, password, imap_host, imap_port, smtp_host, smtp_port, auth_type)` 直接写 redb + Vault + TOML 配置，返回 `AccountListItem`。

## 消费者

- [[SessionPool]] — connect 时使用
- [[IMAP]] — 连接参数
- [[SMTP]] — 连接参数

## 关联

- [[OAuth2]] — OAuth2 认证模式
- [[protocol]] — 父模块

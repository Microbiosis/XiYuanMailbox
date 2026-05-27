# AccountConfig

> 账户配置结构

## 定义

`protocol/account.rs`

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

## 来源

Flutter 通过 FRB 传入 → Rust 反序列化为 `AccountConfig` 结构体

## 消费者

- [[SessionPool]] — connect 时使用
- [[IMAP]] — 连接参数
- [[SMTP]] — 连接参数

## 关联

- [[OAuth2]] — OAuth2 认证模式
- [[protocol]] — 父模块

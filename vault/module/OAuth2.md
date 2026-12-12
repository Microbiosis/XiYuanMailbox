# OAuth2

> OAuth2 token 存储与自动刷新

> 最后核对：2026-12-12（依据：rust/src/protocol/auth.rs、rust/src/protocol/pool.rs）

## 文件

`protocol/auth.rs`（相对 `rust/src/`）

## 核心结构

```rust
pub struct OAuth2Store {
    tokens: Mutex<HashMap<String, OAuth2Token>>,
}

pub struct OAuth2Token {
    pub access_token: String,
    pub refresh_token: String,
    pub expires_at: u64,
}
```

## 方法

| 方法 | 功能 |
|------|------|
| get_token(account_id) | 获取 token（5 分钟缓冲视为过期：`expires_at > now + 300`） |
| store_token(account_id, at, rt, expires_in) | 存储 token |
| refresh_access_token(token_url, refresh_token, client_id) | 自由函数 — 异步 POST 刷新，返回 `(access_token, expires_in)`，`expires_in` 缺省 3600 |

`OAuth2Token` 实现了 `Drop`，析构时用 `zeroize` 清零 `access_token` / `refresh_token`，防止进程转储泄露。

## 自动刷新流程

[[SessionPool]] connect 时：

```
1. 检查 OAuth2Store 缓存 → 有效则直接用
2. 缓存过期 + 有 refresh_token + 有 token_url
   → POST token_url { grant_type=refresh_token }
   → 获取新 access_token + expires_in
3. 刷新失败 → 回退到配置中的 token
```

## 关联

- [[SessionPool]] — 调用方
- [[protocol]] — 父模块

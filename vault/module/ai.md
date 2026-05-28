# ai

> AI 后端集成 (Ollama / OpenAI)

## 文件

`ai.rs` (411 行, 单文件模块)

## 全局状态

`OnceLock<AiConfig>` (AiConfig 内部用 RwLock)

## 核心结构

```rust
enum AiBackend { Ollama { host }, OpenAi { endpoint, api_key, model } }
struct AiConfig { backend: RwLock<Option<AiBackend>>, default_model: RwLock<String>, timeout: Duration }
struct AiClient;  // unit struct, 所有方法为关联函数
```

## Rust API (纯 Rust)

AI 模块已迁移为纯 Rust 实现，通过 flutter_rust_bridge 暴露给 Flutter：

```rust
// 核心方法（AiClient 关联函数）
setup_ollama(host?)                → Result<()>
setup_openai(endpoint, key, model?) → Result<()>
ask(prompt, system?, model?)       → Result<String>
summarize(text)                    → Result<String>
translate(text, target_lang?)      → Result<String>
reply_draft(original_email)        → Result<String>
is_available()                     → bool
```

## 超时保护

HTTP/HTTPS 请求均包裹 60s 超时：`tokio::time::timeout(Duration::from_secs(60), ...)`

## 设计模式

[[全局状态模式]]（OnceLock, 内部 RwLock）

## 关联

- [[tls]] — HTTPS 请求
- [[I/O 隔离策略]] — 超时保护方案

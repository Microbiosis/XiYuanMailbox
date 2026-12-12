# ai

> AI 后端集成 (Ollama / OpenAI)

> 最后核对：2026-12-12（依据：rust/src/ai.rs、rust/src/api/ai.rs）

## 文件

`ai.rs` (495 行, 单文件模块)（相对 `rust/src/`）

## 全局状态

`OnceLock<AiConfig>` (AiConfig 内部用 RwLock) — `static AI_CONFIG: OnceLock<AiConfig>`，经 `global_config()` 取 `&'static AiConfig`

## 核心结构

```rust
struct AiBackend { endpoint: String, api_key: Option<String>, model: String, protocol: Protocol, privacy_level: PrivacyLevel, privacy_confirmed: bool }
enum Protocol { Ollama, OpenAi }
struct AiConfig { backend: RwLock<Option<AiBackend>>, timeout: Duration }  // timeout 默认 60s
struct AiClient;  // unit struct, 所有方法为关联函数
```

## Rust API (纯 Rust)

AI 模块已迁移为纯 Rust 实现，通过 flutter_rust_bridge 暴露给 Flutter：

```rust
// rust/src/ai.rs — 核心（AiClient 关联函数）
AiClient::chat(prompt, system_prompt?, model?) → Result<String>

// rust/src/api/ai.rs — 桥接层（FRB 扫描入口）
api_ai_setup(endpoint, api_key?, model?)    → AiBackendInfo  // 自动探测协议 + 自动判定信任等级
api_ai_confirm_privacy()                   → bool
api_ai_status()                            → AiStatus
api_ai_is_available()                      → bool
api_ai_chat(prompt, system_prompt?, model?) → String
api_ai_summarize(text)                     → String
api_ai_translate(text, target_lang?)       → String
api_ai_reply_draft(original_email, tone?)  → String
```

`api/mod.rs` 里另有两个向后兼容包装（FRB 旧名）：`api_ai_setup_ollama(host)`、`api_ai_setup_openai(endpoint, api_key, model)`，均转调 `api_ai_setup`。

协议由 `detect_protocol(endpoint, api_key?)` 探测（URL 含 `/api/chat` → Ollama；含 `/chat/completions` → OpenAI；否则请求 `/api/tags` 轻量探测，仍失败则按 OpenAI 兼容处理）。信任等级由 `classify_privacy(url)` 判定；非 `Trusted` 等级必须先 `api_ai_confirm_privacy()`，`chat` 才会放行。

## 超时保护

HTTP/HTTPS 请求均包裹 60s 超时：`tokio::time::timeout(Duration::from_secs(60), ...)`

## 设计模式

[[全局状态模式]]（OnceLock, 内部 RwLock）

## 关联

- [[tls]] — HTTPS 请求（`crate::tls::client_config()`）
- [[I-O 隔离策略]] — 异步阻塞隔离方案（`ai.rs` 用 `Handle::current().block_on` 包裹 60s 超时）

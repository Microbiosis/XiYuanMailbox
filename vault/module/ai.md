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

## Lua API

```lua
ext.ai.setup_ollama(host?)                → true  -- 默认 http://localhost:11434
ext.ai.setup_openai(endpoint, key, model?) → true
ext.ai.ask(prompt, system?, model?)       → string
ext.ai.summarize(text)                    → string (3 条要点)
ext.ai.translate(text, target_lang?)      → string (默认 Chinese)
ext.ai.reply_draft(original_email)        → string
ext.ai.is_available()                     → bool
```

## 超时保护

HTTP/HTTPS 请求均包裹 60s 超时：`tokio::time::timeout(Duration::from_secs(60), ...)`

## 设计模式

[[全局状态模式]]（OnceLock, 内部 RwLock）

## 关联

- [[tls]] — HTTPS 请求
- [[I/O 隔离策略]] — 超时保护方案

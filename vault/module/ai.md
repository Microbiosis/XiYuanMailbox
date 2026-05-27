# ai

> AI 后端集成 (Ollama / OpenAI)

## 文件

`ai.rs`（单文件模块）

## 全局状态

`OnceLock<Mutex<AiConfig>>`

## 核心结构

```rust
enum AiBackend { Ollama, OpenAi }
struct AiConfig { backend, api_url, api_key, model, temperature, max_tokens }
struct AiClient { config, client }
```

## Lua API

```lua
ext.ai.setup_ollama(url, model)      → true
ext.ai.setup_openai(url, key, model) → true
ext.ai.ask(prompt)                   → string
ext.ai.summarize(text)               → string
ext.ai.translate(text, lang)         → string
ext.ai.reply_draft(context)          → string
ext.ai.is_available()                → bool
```

## 设计模式

[[全局状态模式]]（Mutex，写操作频繁）

## 关联

- [[tls]] — HTTPS 请求

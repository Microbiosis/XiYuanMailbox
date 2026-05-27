# cleanup

> 存储清理向导

## 文件

`cleanup/mod.rs` (108 行)

## Lua API

```lua
ext.cleanup.analyze(mails?, options?)     → [CleanupSuggestion]
ext.cleanup.get_preset(name)              → [CleanupSuggestion]
ext.cleanup.estimate_savings(items)       → int
ext.cleanup.start_wizard(preset)          → step_name
ext.cleanup.next_step()                   → step_name
ext.cleanup.get_suggestions()             → [CleanupSuggestion]
```

## 设计模式

[[全局状态模式]]（WizardState 状态机）

## 关联

无外部模块依赖（self-contained）

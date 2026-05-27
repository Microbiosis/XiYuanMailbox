# log

> 日志系统

## 文件

`log/mod.rs`

## Lua API

```lua
ext.log.init(path, level)        → true
ext.log.set_level(level)         → true
ext.log.get_level()              → string
ext.log.log(level, message)      → true
ext.log.close()                  → true
```

## 级别

Trace → Debug → Info → Warn → Error → Fatal

## 关联

无外部模块依赖（self-contained）

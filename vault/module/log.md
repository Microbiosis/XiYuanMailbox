# log

> 日志系统 (tracing + 文件轮转 + ANSI 色彩)

## 文件

`log/mod.rs` (455 行)

## Lua API

```lua
-- 初始化
ext.log.init({
    level     = "INFO",       -- 日志级别
    file      = "logs/app.log", -- 日志文件路径
    max_size  = 10485760,     -- 最大文件大小 (字节)
    max_files = 5,            -- 最大轮转文件数
    color     = true,         -- 终端 ANSI 色彩
})

-- 快捷函数
ext.log.trace(msg)
ext.log.debug(msg)
ext.log.info(msg)
ext.log.warn(msg)
ext.log.error(msg)
ext.log.fatal(msg)

-- 通用
ext.log.log(level, msg)       → true
ext.log.set_level(level)      → true
ext.log.get_level()           → int (0=Trace..5=Fatal)
ext.log.close()               → true
```

## 级别常量

```lua
ext.log.TRACE  -- 0
ext.log.DEBUG  -- 1
ext.log.INFO   -- 2
ext.log.WARN   -- 3
ext.log.ERROR  -- 4
ext.log.FATAL  -- 5
```

## 关联

无外部模块依赖（self-contained）

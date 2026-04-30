---
--- 汐源邮箱日志系统入口
--- 整合 logger, writer, rotation, level 模块
---

local xiyuan_log = {}

-- 加载子模块
local logger = require("xiyuan.xiyuan_log.logger")
local writer = require("xiyuan.xiyuan_log.writer")
local rotation = require("xiyuan.xiyuan_log.rotation")
local level = require("xiyuan.xiyuan_log.level")

-- 导出子模块
xiyuan_log.logger = logger
xiyuan_log.writer = writer
xiyuan_log.rotation = rotation
xiyuan_log.level = level

-- 导出常量
xiyuan_log.LEVEL = logger.LEVEL
xiyuan_log.LEVEL_NAMES = logger.LEVEL_NAMES
xiyuan_log.ROTATION_TYPES = rotation.ROTATION_TYPES

-- ============================================
-- 日志器缓存
-- ============================================

local loggers = {}
local default_config = nil

--- 设置默认配置
function xiyuan_log.set_default_config(config)
    default_config = config
end

--- 获取日志器
function xiyuan_log.get_logger(module_name)
    if loggers[module_name] then
        return loggers[module_name]
    end

    local config = default_config or {}
    local logger_instance = logger.new(module_name, config)
    loggers[module_name] = logger_instance

    return logger_instance
end

--- 获取所有日志器
function xiyuan_log.get_all_loggers()
    return loggers
end

-- ============================================
-- 全局日志接口
-- ============================================

--- 创建全局日志器
function xiyuan_log.create_global_logger(name, config)
    name = name or "xiyuan"
    config = config or default_config or {}

    local logger_instance = logger.new(name, config)

    -- 创建全局函数
    local global = {}
    setmetatable(global, {
        __index = function(t, k)
            return function(...)
                local args = {...}
                -- 处理格式化
                if #args > 1 and type(args[1]) == "string" then
                    local fmt = args[1]
                    table.remove(args, 1)
                    local msg = string.format(fmt, unpack(args))
                    logger_instance:log(k, msg)
                else
                    logger_instance:log(k, unpack(args))
                end
            end
        end
    })

    return global, logger_instance
end

--- 安装全局日志器
function xiyuan_log.install_global(name, config)
    name = name or "xiyuan"
    local global, _ = xiyuan_log.create_global_logger(name, config)

    -- 安装到全局命名空间
    _G[name] = global

    return global
end

-- ============================================
-- 快捷方法
-- ============================================

--- 快速记录日志
function xiyuan_log.trace(msg, ...)
    xiyuan_log.get_logger("xiyuan"):trace(msg, ...)
end

function xiyuan_log.debug(msg, ...)
    xiyuan_log.get_logger("xiyuan"):debug(msg, ...)
end

function xiyuan_log.info(msg, ...)
    xiyuan_log.get_logger("xiyuan"):info(msg, ...)
end

function xiyuan_log.warn(msg, ...)
    xiyuan_log.get_logger("xiyuan"):warn(msg, ...)
end

function xiyuan_log.error(msg, ...)
    xiyuan_log.get_logger("xiyuan"):error(msg, ...)
end

function xiyuan_log.fatal(msg, ...)
    xiyuan_log.get_logger("xiyuan"):fatal(msg, ...)
end

-- ============================================
-- 工具方法
-- ============================================

--- 解析日志文件
function xiyuan_log.parse_log_file(path, options)
    options = options or {}
    local filter_level = options.level
    local filter_module = options.module
    local limit = options.limit or 1000
    local offset = options.offset or 0

    local file = io.open(path, "r")
    if not file then
        return nil, "Cannot open log file"
    end

    local lines = {}
    local count = 0

    for line in file:lines() do
        count = count + 1

        if count <= offset then
            -- 跳过偏移
        elseif limit and #lines >= limit then
            -- 达到限制
            break
        else
            -- 解析行
            local timestamp, lvl, module, msg = line:match(
                "%[(.-)%]%[(%w+)%]%[([^%]]+)%]%s*(.*)"
            )

            if timestamp and lvl then
                local should_add = true

                if filter_level then
                    local filter_level_value = level.value(filter_level)
                    local line_level_value = level.value(lvl)
                    should_add = line_level_value >= filter_level_value
                end

                if should_add and filter_module then
                    should_add = module == filter_module
                end

                if should_add then
                    table.insert(lines, {
                        timestamp = timestamp,
                        level = lvl,
                        module = module,
                        message = msg,
                        line = count,
                    })
                end
            end
        end
    end

    file:close()

    return lines
end

--- 清理旧日志
function xiyuan_log.cleanup(path, options)
    options = options or {}
    local max_age = options.max_age or 7
    local max_size = options.max_size or 100 * 1024 * 1024

    rotation.executor({
        path = path,
        max_age = max_age,
        max_files = 10,
    }):cleanup()

    return true
end

return xiyuan_log

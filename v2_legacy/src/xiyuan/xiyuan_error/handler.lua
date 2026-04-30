---
--- 汐源邮箱错误处理器
--- 全局错误处理策略
---

local xiyuan_error_handler = {}

-- ============================================
-- 错误处理器状态
-- ============================================

local handlers = {}
local default_handler = nil
local error_count = {}
local error_history = {}
local max_history = 100

-- ============================================
-- 错误处理策略
-- ============================================

local STRATEGIES = {
    THROW = "throw",         -- 直接抛出
    LOG = "log",             -- 仅记录
    IGNORE = "ignore",       -- 忽略
    RETRY = "retry",         -- 重试
    FALLBACK = "fallback",   -- 使用默认值
    CASCADE = "cascade",     -- 级联处理
}

xiyuan_error_handler.STRATEGIES = STRATEGIES

-- ============================================
-- 错误处理器创建
-- ============================================

--- 创建通用错误处理器
function xiyuan_error_handler.new(config)
    local self = setmetatable({}, {
        __index = xiyuan_error_handler,
    })

    config = config or {}

    self.strategy = config.strategy or STRATEGIES.THROW
    self.max_retries = config.max_retries or 3
    self.retry_delay = config.retry_delay or 1000  -- 毫秒
    self.fallback_value = config.fallback_value
    self.on_error = config.on_error
    self.logger = config.logger
    self.context = config.context

    self.retry_count = 0

    return self
end

-- ============================================
-- 错误处理方法
-- ============================================

--- 处理错误
function xiyuan_error_handler:handle(error, context)
    context = context or self.context or {}

    -- 记录错误
    self:log(error, context)

    -- 更新统计
    self:track(error)

    -- 执行策略
    if self.strategy == STRATEGIES.THROW then
        error(error)
    elseif self.strategy == STRATEGIES.LOG then
        -- 仅记录
    elseif self.strategy == STRATEGIES.IGNORE then
        return nil
    elseif self.strategy == STRATEGIES.RETRY then
        return self:retry(error, context)
    elseif self.strategy == STRATEGIES.FALLBACK then
        return self.fallback_value
    elseif self.strategy == STRATEGIES.CASCADE then
        return self:cascade(error, context)
    end
end

--- 记录错误
function xiyuan_error_handler:log(error, context)
    if self.logger then
        local msg = tostring(error)
        if context and next(context) then
            msg = msg .. " | Context: " .. require("xiyuan.xiyuan_utils").table.stringify(context)
        end
        self.logger:error(msg)
    end

    -- 触发错误事件
    local event = require("xiyuan.xiyuan_event")
    if event and event.emit then
        event.emit("error:occur", {
            error = error,
            context = context,
            handler = self,
        })
    end
end

--- 跟踪错误
function xiyuan_error_handler:track(error)
    local code = error.category .. error.code

    error_count[code] = (error_count[code] or 0) + 1

    -- 添加到历史
    table.insert(error_history, {
        error = error,
        timestamp = os.time(),
    })

    -- 限制历史大小
    while #error_history > max_history do
        table.remove(error_history, 1)
    end
end

--- 重试
function xiyuan_error_handler:retry(error, callback, ...)
    self.retry_count = self.retry_count or 0

    if self.retry_count >= self.max_retries then
        self.retry_count = 0
        error(error)
        return
    end

    self.retry_count = self.retry_count + 1

    -- 等待
    local sleep = self.retry_delay * self.retry_count
    if sleep > 0 then
        require("xiyuan.xiyuan_utils").time.sleep(sleep / 1000)
    end

    -- 再次尝试
    local ok, result = pcall(callback, ...)

    if ok then
        self.retry_count = 0
        return result
    else
        return self:retry(result, callback, ...)
    end
end

--- 级联处理
function xiyuan_error_handler:cascade(error, callbacks)
    if type(callbacks) ~= "table" then
        error(error)
        return
    end

    for _, callback in ipairs(callbacks) do
        local ok, result = pcall(callback, error)
        if ok and result ~= nil then
            return result
        end
    end

    error(error)
end

-- ============================================
-- 全局错误处理
-- ============================================

--- 设置默认处理器
function xiyuan_error_handler.set_default(handler)
    default_handler = handler
end

--- 获取默认处理器
function xiyuan_error_handler.get_default()
    return default_handler
end

--- 注册特定错误的处理器
function xiyuan_error_handler.register(category, code, handler)
    local key = category .. ":" .. tostring(code)
    handlers[key] = handler
end

--- 获取特定错误的处理器
function xiyuan_error_handler.get(category, code)
    local key = category .. ":" .. tostring(code)
    return handlers[key]
end

--- 移除特定错误的处理器
function xiyuan_error_handler.unregister(category, code)
    local key = category .. ":" .. tostring(code)
    handlers[key] = nil
end

--- 全局错误处理
function xiyuan_error_handler.process(error, context)
    -- 检查是否有特定处理器
    local key = error.category .. ":" .. tostring(error.code)
    local handler = handlers[key]

    if handler then
        return handler:handle(error, context)
    end

    -- 使用默认处理器
    if default_handler then
        return default_handler:handle(error, context)
    end

    -- 抛出错误
    error(error)
end

-- ============================================
-- 统计和历史
-- ============================================

--- 获取错误统计
function xiyuan_error_handler.get_stats()
    local stats = {
        total = 0,
        by_category = {},
        by_code = error_count,
        history_size = #error_history,
    }

    for code, count in pairs(error_count) do
        stats.total = stats.total + count
        local category = code:match("^(%u+)")
        stats.by_category[category] = (stats.by_category[category] or 0) + count
    end

    return stats
end

--- 获取错误历史
function xiyuan_error_handler.get_history(limit)
    limit = limit or max_history
    local history = {}

    local start = math.max(1, #error_history - limit + 1)
    for i = start, #error_history do
        table.insert(history, error_history[i])
    end

    return history
end

--- 清空错误历史
function xiyuan_error_handler.clear_history()
    error_history = {}
    error_count = {}
end

-- ============================================
-- 安全调用包装
-- ============================================

--- 安全调用函数
function xiyuan_error_handler.safe_call(func, ...)
    local ok, result = pcall(func, ...)
    if ok then
        return true, result
    end

    -- 转换为错误对象
    local xiyuan_error = require("xiyuan.xiyuan_error")
    local error_obj

    if type(result) == "table" and result.category then
        error_obj = result
    else
        error_obj = xiyuan_error.new("INT", 9999, tostring(result))
    end

    -- 处理错误
    if default_handler then
        local handled = default_handler:handle(error_obj, {func = tostring(func)})
        return false, error_obj, handled
    end

    return false, error_obj
end

--- 安全调用并返回默认值
function xiyuan_error_handler.call_with_fallback(func, fallback, ...)
    local ok, result = xiyuan_error_handler.safe_call(func, ...)
    if ok then
        return result
    end

    if type(fallback) == "function" then
        return fallback()
    end

    return fallback
end

-- ============================================
-- 预配置处理器
-- ============================================

--- 创建日志处理器
function xiyuan_error_handler.log_only(logger)
    return xiyuan_error_handler.new({
        strategy = STRATEGIES.LOG,
        logger = logger,
    })
end

--- 创建忽略处理器
function xiyuan_error_handler.ignore_all()
    return xiyuan_error_handler.new({
        strategy = STRATEGIES.IGNORE,
    })
end

--- 创建重试处理器
function xiyuan_error_handler.retry(max_retries, delay)
    return xiyuan_error_handler.new({
        strategy = STRATEGIES.RETRY,
        max_retries = max_retries,
        retry_delay = delay,
    })
end

--- 创建回退处理器
function xiyuan_error_handler.with_fallback(default_value)
    return xiyuan_error_handler.new({
        strategy = STRATEGIES.FALLBACK,
        fallback_value = default_value,
    })
end

return xiyuan_error_handler

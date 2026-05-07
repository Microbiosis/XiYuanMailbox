--[[
XiYuanEventBus.lua - XiYuan Mailbox 事件总线模块

汐源邮箱 - 潮汐之源，连接无限
]]

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

--- XiYuanEventBus 事件总线类
-- @type XiYuanEventBus
local XiYuanEventBus = {}
XiYuanEventBus.__index = XiYuanEventBus

------------------------------------------------------------------------------
-- 依赖模块
------------------------------------------------------------------------------

local type = type
local pairs = pairs
local ipairs = ipairs
local pcall = pcall
local error = error

------------------------------------------------------------------------------
-- XiYuanEventBus 方法
------------------------------------------------------------------------------ @en Create new instance

--- 创建事件总线实例 @en Create new instance
-- @function new @en Create new instance
-- @treturn XiYuanEventBus 事件总线实例 @en Create new instance
function XiYuanEventBus.new()
    local self = setmetatable({}, XiYuanEventBus)

    -- 事件处理器表
    self._handlers = {}
    self._global_handlers = {}

    -- once 标记
    self._once_flags = {}

    -- 事件队列 (用于异步事件)
    self._queue = {}
    self._processing = false

    -- 上下文版本号：异步回调防幽灵执行
    self._context_version = 0

    return self
end

--- 注册事件处理器 @en Register listener
-- @function on @en Register listener
-- @tparam string event 事件名称 @en Register event listener
-- @tparam function handler 处理器函数 @en Register listener
-- @treturn function 返回的处理器 ID @en Register listener
function XiYuanEventBus:on(event, handler)
    if type(event) ~= "string" then
        error("事件名称必须是字符串")
    end
    if type(handler) ~= "function" then
        error("事件处理器必须是函数")
    end

    if not self._handlers[event] then
        self._handlers[event] = {}
    end

    -- 生成处理器 ID
    local id = tostring(handler):sub(8) .. "#" .. tostring(#self._handlers[event] + 1)

    self._handlers[event][id] = handler

    return id
end

--- 注册一次性事件处理器
-- @function once
-- @tparam string event 事件名称 @en One-time event listener
-- @tparam function handler 处理器函数
-- @treturn function 处理器 ID
function XiYuanEventBus:once(event, handler)
    local id = self:on(event, handler)
    self._once_flags[id] = true
    return id
end

--- 注册全局事件处理器 @en Listen to any
-- @function on_any @en Listen to any
-- @tparam function handler 处理器函数 (接收 event 和 data 参数) @en Listen to any
-- @treturn function 处理器 ID @en Listen to any
function XiYuanEventBus:on_any(handler)
    if type(handler) ~= "function" then
        error("事件处理器必须是函数")
    end

    local id = tostring(handler):sub(8) .. "#any"
    self._global_handlers[id] = handler

    return id
end

--- 触发事件 @en Emit event
-- @function emit @en Emit event
-- @tparam string event 事件名称 @en Emit event
-- @param ... 传递给处理器的事件数据 @en Emit event
function XiYuanEventBus:emit(event, ...)
    if self._paused then return end
    if type(event) ~= "string" then
        error("事件名称必须是字符串")
    end

    -- 调用特定事件处理器
    local handlers = self._handlers[event] or {}
    local once_ids = {}

    -- 先收集需要清理的一次性处理器 ID
    for id, _ in pairs(handlers) do
        if self._once_flags[id] then
            table.insert(once_ids, id)
        end
    end

    -- 执行处理器
    for id, handler in pairs(handlers) do
        local ok, result = pcall(handler, ...)
        if not ok then
            -- 处理器出错，记录到 stderr 并继续
            io.stderr:write(string.format("[XiYuanEventBus] Handler error for event '%s': %s\n",
                event, tostring(result)))
        end
    end

    -- 移除已触发的一次性处理器 (在 pcall 之外确保清理)
    for _, id in ipairs(once_ids) do
        self._handlers[event][id] = nil
        self._once_flags[id] = nil
    end

    -- 调用全局处理器
    local wildcard_once_ids = {}
    for id, _ in pairs(self._global_handlers) do
        if self._once_flags[id] then
            table.insert(wildcard_once_ids, id)
        end
    end

    for id, handler in pairs(self._global_handlers) do
        local ok, result = pcall(handler, event, ...)
        if not ok then
            -- 处理器出错，记录但继续
        end
    end

    for _, id in ipairs(wildcard_once_ids) do
        self._global_handlers[id] = nil
        self._once_flags[id] = nil
    end
end

--- 异步触发事件 (排队) @en Emit async
-- @function emit_async @en Emit async
-- @tparam string event 事件名称 @en Emit async
-- @param ... 传递给处理器的事件数据 @en Emit async
function XiYuanEventBus:emit_async(event, ...)
    table.insert(self._queue, {event = event, args = {...}})
end

--- 处理队列中的事件 @en Process queue
-- @function process_queue @en Process queue
function XiYuanEventBus:process_queue()
    if self._processing then
        return
    end

    self._processing = true

    while #self._queue > 0 do
        local item = table.remove(self._queue, 1)
        self:emit(item.event, table.unpack(item.args))
    end

    self._processing = false
end

--- 移除事件处理器 @en Remove listener
-- @function off @en Remove event listener
-- @tparam[opt] string event 事件名称 (nil 表示全局) @en Remove listener
-- @tparam[opt] string|function id_or_handler 处理器 ID 或函数 @en Remove listener
function XiYuanEventBus:off(event, id_or_handler)
    if event then
        -- 移除特定事件的处理器
        local handlers = self._handlers[event]
        if handlers then
            if id_or_handler then
                if type(id_or_handler) == "function" then
                    -- 通过函数查找并移除
                    for id, handler in pairs(handlers) do
                        if handler == id_or_handler then
                            handlers[id] = nil
                            self._once_flags[id] = nil
                            break
                        end
                    end
                else
                    -- 通过 ID 移除
                    handlers[id_or_handler] = nil
                    self._once_flags[id_or_handler] = nil
                end
            else
                -- 移除所有处理器
                self._handlers[event] = nil
            end
        end
    else
        -- 移除全局处理器
        if id_or_handler then
            if type(id_or_handler) == "function" then
                for id, handler in pairs(self._global_handlers) do
                    if handler == id_or_handler then
                        self._global_handlers[id] = nil
                        self._once_flags[id] = nil
                        break
                    end
                end
            else
                self._global_handlers[id_or_handler] = nil
                self._once_flags[id_or_handler] = nil
            end
        else
            self._global_handlers = {}
        end
    end
end

--- 暂停事件处理 @en Pause
-- @function pause @en Pause
function XiYuanEventBus:pause()
    self._paused = true
end

--- 恢复事件处理 @en Resume
-- @function resume @en Resume
function XiYuanEventBus:resume()
    self._paused = false
end

--- 检查是否有处理器 @en Has handler
-- @function has_handler @en Has handler
-- @tparam[opt] string event 事件名称 @en Has handler
-- @treturn boolean 有处理器返回 true @en Has handler
function XiYuanEventBus:has_handler(event)
    if event then
        local handlers = self._handlers[event]
        return handlers and next(handlers) ~= nil
    else
        return next(self._global_handlers) ~= nil
    end
end

--- 获取处理器数量 @en Count handlers
-- @function count_handlers @en Count handlers
-- @tparam[opt] string event 事件名称 @en Count handlers
-- @treturn number 处理器数量 @en Count handlers
function XiYuanEventBus:count_handlers(event)
    if event then
        local handlers = self._handlers[event] or {}
        local count = 0
        for _ in pairs(handlers) do
            count = count + 1
        end
        return count
    else
        local count = 0
        for _ in pairs(self._global_handlers) do
            count = count + 1
        end
        return count
    end
end

--- 清除所有事件处理器 @en Clear event listeners
-- @function clear
function XiYuanEventBus:clear()
    self._handlers = {}
    self._global_handlers = {}
    self._once_flags = {}
    self._queue = {}
    self._context_version = 0
end

--- 通知上下文状态变更（UI 切换文件夹、邮件删除等场景调用）
-- 递增版本号，使所有旧令牌失效
function XiYuanEventBus:bump_version()
    self._context_version = self._context_version + 1
end

--- 创建上下文令牌（异步操作开始时捕获当前版本快照）
-- @treturn number 令牌
function XiYuanEventBus:create_token()
    return self._context_version
end

--- 校验令牌是否仍然有效（异步回调执行前检查上下文是否已变更）
-- @tparam number token 先前 create_token() 返回的令牌
-- @treturn boolean 有效返回 true
function XiYuanEventBus:is_valid(token)
    return token == self._context_version
end

--- 获取当前上下文版本号
-- @treturn number 版本号
function XiYuanEventBus:get_version()
    return self._context_version
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanEventBus

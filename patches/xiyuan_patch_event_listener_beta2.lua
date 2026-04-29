--- 补丁: A-002 内存泄漏修复 - 事件监听器清理
--- 文件: src/core/xiyuan_event/emitter.lua
--- 修复: 添加自动清理机制

local M = {}
M.__index = M

--- 创建事件发射器
function M.new()
    local self = setmetatable({}, M)
    self._listeners = {}      -- 监听器存储
    self._listener_ids = {}   -- ID -> listener 映射
    self._next_id = 1         -- 下一个可用 ID
    self._weak_refs = setmetatable({}, { __mode = "v" }) -- 弱引用追踪
    return self
end

--- 注册事件监听器
-- @param event string 事件名称
-- @param callback function 回调函数
-- @param opts table 可选参数
-- @return function 取消函数
function M:on(event, callback, opts)
    opts = opts or {}
    local id = self._next_id
    self._next_id = self._next_id + 1

    local listener = {
        id = id,
        event = event,
        callback = callback,
        enabled = true,
        once = opts.once or false,
        priority = opts.priority or 0,
        phase = opts.phase or "bubble",
    }

    -- 存储监听器
    if not self._listeners[event] then
        self._listeners[event] = {}
    end
    table.insert(self._listeners[event], listener)
    self._listener_ids[id] = listener

    -- 弱引用追踪，用于检测泄漏
    self._weak_refs[id] = listener

    -- 返回取消函数
    local emitter = self
    return function()
        emitter:off(event, id)
    end
end

--- 一次性监听
function M:once(event, callback, opts)
    opts = opts or {}
    opts.once = true
    return self:on(event, callback, opts)
end

--- 取消监听
-- @param event string 事件名称（可选）
-- @param id_or_callback function|number ID 或回调函数
function M:off(event, id_or_callback)
    if event then
        -- 按事件名称和 ID/回调取消
        local listeners = self._listeners[event]
        if listeners then
            for i = #listeners, 1, -1 do
                local listener = listeners[i]
                local should_remove = false

                if type(id_or_callback) == "number" then
                    should_remove = listener.id == id_or_callback
                else
                    should_remove = listener.callback == id_or_callback
                end

                if should_remove then
                    self._listener_ids[listener.id] = nil
                    self._weak_refs[listener.id] = nil
                    table.remove(listeners, i)
                end
            end

            if #listeners == 0 then
                self._listeners[event] = nil
            end
        end
    else
        -- 取消所有监听
        self._listeners = {}
        self._listener_ids = {}
        self._weak_refs = {}
    end
end

--- 销毁发射器并清理所有监听器
function M:destroy()
    self:off() -- 取消所有监听
    self._listeners = nil
    self._listener_ids = nil
    self._weak_refs = nil
end

--- 触发事件
-- @param event string 事件名称
-- @param data table 事件数据
-- @param opts table 可选参数
-- @return table 所有返回值
function M:emit(event, data, opts)
    opts = opts or {}
    local results = {}
    local listeners = self._listeners[event]

    if listeners then
        -- 按优先级排序
        table.sort(listeners, function(a, b)
            return a.priority > b.priority
        end)

        -- 收集需要移除的监听器
        local to_remove = {}

        for _, listener in ipairs(listeners) do
            if listener.enabled then
                -- 捕获保护
                local ok, result = pcall(listener.callback, data)
                if not ok then
                    -- 错误处理
                    print(string.format("[ERROR] Event listener error: %s", result))
                else
                    table.insert(results, result)
                end

                -- 一次性监听器标记移除
                if listener.once then
                    table.insert(to_remove, listener.id)
                end
            end
        end

        -- 移除一次性监听器
        for _, id in ipairs(to_remove) do
            self:off(event, id)
        end
    end

    return results
end

return M

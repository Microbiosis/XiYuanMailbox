---
--- 汐源邮箱 TUI - 事件钩子
---

local _M = {}
_M._VERSION = "2.0.0"

-- 预定义的钩子
_M.HOOKS = {
    -- 生命周期
    "on_create",      -- 创建时
    "on_destroy",     -- 销毁时
    "on_show",        -- 显示时
    "on_hide",        -- 隐藏时
    "on_focus",       -- 获得焦点时
    "on_blur",        -- 失去焦点时

    -- 渲染
    "on_draw",        -- 绘制时
    "on_redraw",     -- 重绘时
    "on_clear",       -- 清除时

    -- 输入
    "on_input",       -- 输入时
    "on_keypress",    -- 按键时
    "on_click",       -- 点击时
    "on_hover",       -- 悬停时

    -- 数据
    "on_change",      -- 值改变时
    "on_update",      -- 更新时
    "on_validate",    -- 验证时

    -- 状态
    "on_error",       -- 错误时
    "on_complete",   -- 完成时
}

-- 钩子管理器
local HookManager = {}
local _manager = nil

function _M.get_manager()
    if not _manager then
        _manager = setmetatable({}, {__index = HookManager})
    end
    return _manager
end

function HookManager:add(name, callback, priority)
    if not self[name] then
        self[name] = {}
    end

    table.insert(self[name], {
        callback = callback,
        priority = priority or 0,
    })

    -- 按优先级排序
    table.sort(self[name], function(a, b)
        return a.priority > b.priority
    end)
end

function HookManager:remove(name, callback)
    if not self[name] then return end

    for i, hook in ipairs(self[name]) do
        if hook.callback == callback then
            table.remove(self[name], i)
            return
        end
    end
end

function HookManager:trigger(name, ...)
    if not self[name] then return end

    for _, hook in ipairs(self[name]) do
        local result = hook.callback(...)
        if result == false then
            return false
        end
    end
end

function HookManager:clear(name)
    if name then
        self[name] = nil
    else
        for _, hook_name in ipairs(_M.HOOKS) do
            self[hook_name] = nil
        end
    end
end

return _M

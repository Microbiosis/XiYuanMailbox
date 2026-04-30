--[[
  xiyuan_desktop.component - 桌面组件库

  提供汐源邮箱桌面应用的 UI 组件
]]

local M = {}

-- 组件列表
M.components = {}

-- 注册组件
function M.register(name, component)
    M.components[name] = component
end

-- 获取组件
function M.get(name)
    return M.components[name]
end

-- 组件基类
local Component = {}
Component.__index = Component

function Component.new(options)
    local self = setmetatable({}, Component)

    options = options or {}

    -- 属性
    self.id = options.id or ("component_" .. os.time())
    self.name = options.name or "Component"
    self.x = options.x or 0
    self.y = options.y or 0
    self.width = options.width or 100
    self.height = options.height or 100
    self.visible = options.visible ~= false
    self.enabled = options.enabled ~= false

    -- 样式
    self.style = options.style or {}
    self.classes = options.classes or {}

    -- 事件
    self.events = {}

    return self
end

-- 设置属性
function Component:set(key, value)
    self[key] = value
    self:emit("change:" .. key, value)
end

-- 获取属性
function Component:get(key)
    return self[key]
end

-- 添加类
function Component:add_class(class)
    if not self:has_class(class) then
        table.insert(self.classes, class)
        self:emit("class:added", class)
    end
end

-- 移除类
function Component:remove_class(class)
    for i, c in ipairs(self.classes) do
        if c == class then
            table.remove(self.classes, i)
            self:emit("class:removed", class)
            return true
        end
    end
    return false
end

-- 检查类
function Component:has_class(class)
    for _, c in ipairs(self.classes) do
        if c == class then
            return true
        end
    end
    return false
end

-- 绑定事件
function Component:on(event, callback)
    if not self.events[event] then
        self.events[event] = {}
    end
    table.insert(self.events[event], callback)
end

-- 解绑事件
function Component:off(event, callback)
    if not self.events[event] then
        return
    end

    if callback then
        for i, cb in ipairs(self.events[event]) do
            if cb == callback then
                table.remove(self.events[event], i)
                return true
            end
        end
    else
        self.events[event] = nil
    end

    return false
end

-- 触发事件
function Component:emit(event, ...)
    if not self.events[event] then
        return false
    end

    for _, callback in ipairs(self.events[event]) do
        callback(self, ...)
    end

    return true
end

-- 渲染
function Component:render()
    -- 子类实现
end

-- 更新
function Component:update()
    -- 子类实现
end

-- 销毁
function Component:destroy()
    self.events = {}
    self:emit("destroyed")
end

M.Component = Component

-- 注册基础组件
M.register("component", Component)

return M

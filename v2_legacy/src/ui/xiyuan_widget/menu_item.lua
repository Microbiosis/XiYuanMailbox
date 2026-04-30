--[[
  xiyuan_widget/menu_item.lua - 菜单项组件

  提供菜单项数据类
]]

local MenuItem = {}
MenuItem.__index = MenuItem

-- 创建 MenuItem 实例
function MenuItem.new(options)
    local self = setmetatable({}, MenuItem)

    options = options or {}

    -- 属性
    self.text = options.text or ""
    self.shortcut = options.shortcut or nil
    self.icon = options.icon or nil
    self.enabled = options.enabled ~= false
    self.checked = options.checked or false
    self.radio = options.radio or false
    self.submenu = options.submenu or nil
    self.callback = options.callback or nil
    self.data = options.data or nil
    self.type = "normal"

    -- 父菜单引用
    self.parent_menu = options.parent_menu or nil

    return self
end

-- 检查是否启用
function MenuItem:is_enabled()
    return self.enabled
end

-- 设置启用状态
function MenuItem:set_enabled(enabled)
    self.enabled = enabled
end

-- 检查是否选中
function MenuItem:is_checked()
    return self.checked
end

-- 设置选中状态
function MenuItem:set_checked(checked)
    self.checked = checked
end

-- 激活
function MenuItem:activate()
    if self.callback then
        self.callback(self)
    end

    self:emit("activate")
end

-- 获取快捷键文本
function MenuItem:get_shortcut_text()
    if not self.shortcut then
        return ""
    end

    local parts = {}

    if self.shortcut.ctrl then
        table.insert(parts, "Ctrl")
    end
    if self.shortcut.shift then
        table.insert(parts, "Shift")
    end
    if self.shortcut.alt then
        table.insert(parts, "Alt")
    end

    table.insert(parts, self.shortcut.key:upper())

    return table.concat(parts, "+")
end

-- 事件支持
MenuItem.callbacks = {}

function MenuItem:on(event, callback)
    if not self.callbacks[event] then
        self.callbacks[event] = {}
    end
    table.insert(self.callbacks[event], callback)
    return self
end

function MenuItem:emit(event, ...)
    if self.callbacks[event] then
        for _, callback in ipairs(self.callbacks[event]) do
            callback(self, ...)
        end
    end
end

return MenuItem

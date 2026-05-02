--- XiYuanNotify.lua - 通知系统主入口
--- 整合通知核心、类型定义和桌面通知后端
-- @module XiYuanNotify
-- @release v3.2.0

-- 加载子模块
local XiYuanNotifyCoreModule = require("xiyan.ui.XiYuanNotifyCore")
local XiYuanNotifyTypes = require("xiyan.ui.XiYuanNotifyTypes")
local XiYuanNotifyDesktop = require("xiyan.ui.XiYuanNotifyDesktop")

-- 使用类引用
local XiYuanNotifyCore = XiYuanNotifyCoreModule._class

--- 通知系统包装器
local XiYuanNotify = setmetatable({}, {__index = XiYuanNotifyCore})
XiYuanNotify.__index = XiYuanNotify

--- 创建通知系统实例 @en Create new instance
---@param options table|nil 配置选项 @en Create new instance
---@return table @en Create new instance
function XiYuanNotify.new(options)
    -- 使用核心类创建实例，但将其元表设为 XiYuanNotify
    local self = XiYuanNotifyCore.new(options)
    return setmetatable(self, XiYuanNotify)
end

--- 从模板创建通知
---@param template_name string 模板名称
---@param params table 参数
---@return table
function XiYuanNotify.from_template(template_name, params)
    return XiYuanNotifyCore.from_template(template_name, params)
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return {
    new = XiYuanNotify.new,
    from_template = XiYuanNotify.from_template,

    -- 常量
    TYPE = XiYuanNotifyTypes.TYPE,
    PRIORITY = XiYuanNotifyTypes.PRIORITY,
    LEVEL = XiYuanNotifyTypes.PRIORITY,
    CHANNEL = XiYuanNotifyTypes.CHANNEL,
    DND_PRESET = XiYuanNotifyTypes.DND_PRESET,
    AGGREGATION = XiYuanNotifyTypes.AGGREGATION,
    BACKEND = XiYuanNotifyDesktop.BACKEND,
    ICON = XiYuanNotifyTypes.ICON,
    TEMPLATE = XiYuanNotifyTypes.TEMPLATE,
    CATEGORY_RULES = XiYuanNotifyTypes.CATEGORY_RULES,

    -- 子模块 (供高级用户直接访问)
    Core = XiYuanNotifyCore,
    Types = XiYuanNotifyTypes,
    Desktop = XiYuanNotifyDesktop,
}

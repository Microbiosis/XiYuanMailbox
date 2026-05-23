--[[
XiYuanTag.lua - 标签模块

汐源邮箱 - 潮汐之源，连接无限

标签：用于组织和分类邮件的彩色标签系统。
]]

local setmetatable = setmetatable
local type = type
local generate_id = require("xiyan.core.XiYuanStrings").generate_id
local pairs = pairs
local ipairs = ipairs
local table = table
local string = string
local os = os
local math = math

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

--- XiYuanTag - 标签
-- @type XiYuanTag
local XiYuanTag = {}
XiYuanTag.__index = XiYuanTag
XiYuanTag.__name = "XiYuanTag"

------------------------------------------------------------------------------
-- 预定义颜色
------------------------------------------------------------------------------

XiYuanTag.COLORS = {
    RED = "#F44336",
    PINK = "#E91E63",
    PURPLE = "#9C27B0",
    DEEP_PURPLE = "#673AB7",
    INDIGO = "#3F51B5",
    BLUE = "#2196F3",
    CYAN = "#00BCD4",
    TEAL = "#009688",
    GREEN = "#4CAF50",
    LIGHT_GREEN = "#8BC34A",
    LIME = "#CDDC39",
    YELLOW = "#FFEB3B",
    AMBER = "#FFC107",
    ORANGE = "#FF9800",
    DEEP_ORANGE = "#FF5722",
    BROWN = "#795548",
    GREY = "#9E9E9E",
    BLUE_GREY = "#607D8B",
}

XiYuanTag.DEFAULT_COLOR = XiYuanTag.COLORS.BLUE

------------------------------------------------------------------------------
-- 预定义标签
------------------------------------------------------------------------------

XiYuanTag.BUILT_IN_TAGS = {
    important = {
        id = "important",
        name = "重要",
        name_en = "Important",
        color = "#F44336",
        icon = "priority_high",
        is_system = true,
    },
    work = {
        id = "work",
        name = "工作",
        name_en = "Work",
        color = "#2196F3",
        icon = "work",
        is_system = true,
    },
    personal = {
        id = "personal",
        name = "个人",
        name_en = "Personal",
        color = "#4CAF50",
        icon = "person",
        is_system = true,
    },
    to_do = {
        id = "to_do",
        name = "待办",
        name_en = "To Do",
        color = "#FF9800",
        icon = "check_circle",
        is_system = true,
    },
    later = {
        id = "later",
        name = "稍后处理",
        name_en = "Later",
        color = "#9E9E9E",
        icon = "schedule",
        is_system = true,
    },
}

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------ @en Create new instance

--- 创建标签实例 @en Create new instance
-- @tparam table options 配置选项 @en Create new instance
-- @treturn XiYuanTag 标签实例 @en Create new instance
--- function XiYuanTag.new @en Function XiYuanTag.new
function XiYuanTag.new(options)
    local self = setmetatable({}, XiYuanTag)

    options = options or {}

    -- 验证颜色
    if options.color and not XiYuanTag:is_valid_color(options.color) then
        options.color = XiYuanTag.DEFAULT_COLOR
    end

    -- 配置
    self._options = {
        id = options.id or self:_generate_id(),
        name = options.name or "新建标签",
        name_en = options.name_en or "New Tag",
        color = options.color or XiYuanTag.DEFAULT_COLOR,
        icon = options.icon or "label",
        description = options.description or "",
        is_system = options.is_system or false,
        is_visible = options.is_visible ~= false,
        parent_id = options.parent_id or nil, -- 父标签 ID（用于层级）
        sort_order = options.sort_order or 0,
    }

    -- 状态
    self._mail_count = 0
    self._unread_count = 0

    return self
end

--- 从内置标签创建
function XiYuanTag.from_builtin(builtin_id)
    local config = XiYuanTag.BUILT_IN_TAGS[builtin_id]
    if not config then
        return nil
    end

    return XiYuanTag.new({
        id = config.id,
        name = config.name,
        name_en = config.name_en,
        color = config.color,
        icon = config.icon,
        is_system = config.is_system,
    })
end

--- 从 ID 列表创建标签
function XiYuanTag.from_ids(tag_ids, tag_manager)
    local tags = {}
    for _, id in ipairs(tag_ids or {}) do
        local tag = tag_manager and tag_manager:get_tag(id) or XiYuanTag.new({ id = id })
        if tag then
            table.insert(tags, tag)
        end
    end
    return tags
end

------------------------------------------------------------------------------
-- 属性访问
------------------------------------------------------------------------------

--- 获取 ID
function XiYuanTag:get_id()
    return self._options.id
end

--- 获取名称
function XiYuanTag:get_name()
    return self._options.name
end

--- 设置名称
function XiYuanTag:set_name(name)
    if not self._options.is_system then
        self._options.name = name
    end
end

--- 获取英文名称
function XiYuanTag:get_name_en()
    return self._options.name_en
end

--- 获取颜色
function XiYuanTag:get_color()
    return self._options.color
end

--- 设置颜色
function XiYuanTag:set_color(color)
    if not self._options.is_system and XiYuanTag:is_valid_color(color) then
        self._options.color = color
    end
end

--- 获取图标
function XiYuanTag:get_icon()
    return self._options.icon
end

--- 设置图标
function XiYuanTag:set_icon(icon)
    if not self._options.is_system then
        self._options.icon = icon
    end
end

--- 获取描述 @en Get description
function XiYuanTag:get_description()
    return self._options.description
end

--- 设置描述
function XiYuanTag:set_description(description)
    if not self._options.is_system then
        self._options.description = description
    end
end

--- 检查是否是系统标签
function XiYuanTag:is_system()
    return self._options.is_system
end

--- 检查是否可见
function XiYuanTag:is_visible()
    return self._options.is_visible
end

--- 设置可见性
function XiYuanTag:set_visible(visible)
    if not self._options.is_system then
        self._options.is_visible = visible
    end
end

--- 获取父标签 ID
function XiYuanTag:get_parent_id()
    return self._options.parent_id
end

--- 设置父标签 ID
function XiYuanTag:set_parent_id(parent_id)
    if not self._options.is_system then
        self._options.parent_id = parent_id
    end
end

--- 获取排序顺序
function XiYuanTag:get_sort_order()
    return self._options.sort_order
end

--- 设置排序顺序
function XiYuanTag:set_sort_order(order)
    self._options.sort_order = order
end

--- 获取邮件数量
function XiYuanTag:get_mail_count()
    return self._mail_count
end

--- 设置邮件数量
function XiYuanTag:set_mail_count(count)
    self._mail_count = count or 0
end

--- 获取未读数量
function XiYuanTag:get_unread_count()
    return self._unread_count
end

--- 设置未读数量
function XiYuanTag:set_unread_count(count)
    self._unread_count = count or 0
end

------------------------------------------------------------------------------
-- 颜色管理
------------------------------------------------------------------------------

--- 检查颜色是否有效
function XiYuanTag:is_valid_color(color)
    if not color or type(color) ~= "string" then
        return false
    end

    local color_lower = color:lower()

    -- 检查预定义颜色（支持键名和值，大小写不敏感）
    for key, predefined in pairs(XiYuanTag.COLORS) do
        if color_lower == key:lower() or color_lower == predefined:lower() then
            return true
        end
    end

    -- 检查十六进制格式 (#RGB 或 #RRGGBB)
    if color:match("^#[0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f]$") or color:match("^#[0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f]$") then
        return true
    end

    -- 检查 rgb/rgba 格式
    if color:match("^rgba?%s*%(%s*[%d%.]+%s*,%s*[%d%.]+%s*,%s*[%d%.]+%s*[,)]") then
        return true
    end

    return false
end

--- 从十六进制获取 RGB
function XiYuanTag:hex_to_rgb(hex)
    hex = hex:gsub("#", "")
    return {
        r = tonumber(hex:sub(1, 2), 16),
        g = tonumber(hex:sub(3, 4), 16),
        b = tonumber(hex:sub(5, 6), 16),
    }
end

--- 从 RGB 获取十六进制
function XiYuanTag:rgb_to_hex(r, g, b)
    return string.format("#%02X%02X%02X", r, g, b)
end

--- 获取颜色的亮度
function XiYuanTag:get_luminance(color)
    local rgb = XiYuanTag:hex_to_rgb(color)
    if not rgb then
        return 0.5
    end

    local function adjust(c)
        c = c / 255
        if c <= 0.03928 then
            return c / 12.92
        else
            return ((c + 0.055) / 1.055) ^ 2.4
        end
    end

    return 0.2126 * adjust(rgb.r) + 0.7152 * adjust(rgb.g) + 0.0722 * adjust(rgb.b)
end

--- 获取适合的文字颜色（黑或白）
function XiYuanTag:get_text_color()
    local luminance = self:get_luminance(self._options.color)
    return luminance > 0.5 and "#000000" or "#FFFFFF"
end

--- 获取颜色变体（更浅）
function XiYuanTag:lighten(amount)
    local rgb = self:hex_to_rgb(self._options.color)
    if not rgb then
        return self._options.color
    end

    amount = amount or 0.2
    local r = math.min(255, math.floor(rgb.r + (255 - rgb.r) * amount))
    local g = math.min(255, math.floor(rgb.g + (255 - rgb.g) * amount))
    local b = math.min(255, math.floor(rgb.b + (255 - rgb.b) * amount))

    return self:rgb_to_hex(r, g, b)
end

--- 获取颜色变体（更深）
function XiYuanTag:darken(amount)
    local rgb = self:hex_to_rgb(self._options.color)
    if not rgb then
        return self._options.color
    end

    amount = amount or 0.2
    local r = math.floor(rgb.r * (1 - amount))
    local g = math.floor(rgb.g * (1 - amount))
    local b = math.floor(rgb.b * (1 - amount))

    return self:rgb_to_hex(r, g, b)
end

------------------------------------------------------------------------------ @en Check equality
-- 比较和匹配 @en Check equality
------------------------------------------------------------------------------ @en Check equality

--- 比较两个标签是否相同 @en Check equality
function XiYuanTag:equals(other)
    if not other then
        return false
    end
    return self._options.id == other:get_id()
end

--- 检查标签名称是否匹配
function XiYuanTag:matches_name(pattern)
    if not pattern or pattern == "" then
        return true
    end

    local name = self._options.name:lower()
    local search = pattern:lower()

    if name:find(search, 1, true) then
        return true
    end

    -- 检查英文名称（如果存在）
    local name_en = self._options.name_en
    if name_en and name_en:lower():find(search, 1, true) then
        return true
    end

    return false
end

------------------------------------------------------------------------------ @en Serialize
-- 序列化 @en Serialize
------------------------------------------------------------------------------ @en Serialize

--- 获取序列化数据 @en Serialize
function XiYuanTag:serialize()
    return {
        id = self._options.id,
        name = self._options.name,
        name_en = self._options.name_en,
        color = self._options.color,
        icon = self._options.icon,
        description = self._options.description,
        is_system = self._options.is_system,
        is_visible = self._options.is_visible,
        parent_id = self._options.parent_id,
        sort_order = self._options.sort_order,
        mail_count = self._mail_count,
        unread_count = self._unread_count,
    }
end

--- 从序列化数据创建 @en Deserialize
function XiYuanTag.deserialize(data)
    return XiYuanTag.new(data)
end

------------------------------------------------------------------------------
-- 静态方法
------------------------------------------------------------------------------

--- 获取所有预定义颜色
function XiYuanTag.get_all_colors()
    local colors = {}
    for name, hex in pairs(XiYuanTag.COLORS) do
        table.insert(colors, {
            name = name,
            hex = hex,
        })
    end
    return colors
end

--- 获取所有内置标签
function XiYuanTag.get_built_in_tags()
    local tags = {}
    for id, config in pairs(XiYuanTag.BUILT_IN_TAGS) do
        table.insert(tags, XiYuanTag.new({
            id = config.id,
            name = config.name,
            name_en = config.name_en,
            color = config.color,
            icon = config.icon,
            is_system = config.is_system,
        }))
    end
    return tags
end

--- 获取所有可用的图标
function XiYuanTag.get_available_icons()
    return {
        "label",
        "bookmark",
        "flag",
        "star",
        "favorite",
        "priority_high",
        "work",
        "person",
        "group",
        "mail",
        "send",
        "inbox",
        "archive",
        "delete",
        "check_circle",
        "schedule",
        "local_offer",
        "price_tag",
        "loyalty",
        "sell",
    }
end

------------------------------------------------------------------------------
-- 辅助方法
------------------------------------------------------------------------------

--- 生成唯一 ID
function XiYuanTag:_generate_id()
    return generate_id("tag_")
end

--- 获取显示名称（支持国际化）
function XiYuanTag:get_display_name(locale)
    locale = locale or "zh_CN"
    if locale:match("^zh") then
        return self._options.name
    else
        return self._options.name_en
    end
end

--- 获取标签样式
function XiYuanTag:get_style()
    return {
        background_color = self._options.color,
        text_color = self:get_text_color(),
        icon = self._options.icon,
    }
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanTag

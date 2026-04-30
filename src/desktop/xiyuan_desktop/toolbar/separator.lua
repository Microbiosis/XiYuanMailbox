--[[
  xiyuan_desktop/toolbar/separator.lua - 工具栏分隔符组件

  提供工具栏中的分隔线组件
]]

local Separator = {}
Separator.__index = Separator

-- 分隔符类型
local SEPARATOR_TYPE = {
    VERTICAL = "vertical",     -- 垂直分隔线
    HORIZONTAL = "horizontal", -- 水平分隔线
    SPACE = "space",           -- 空白间隔
}

-- 创建分隔符
function Separator.new(config)
    local self = setmetatable({}, Separator)

    self.type = config.type or SEPARATOR_TYPE.VERTICAL
    self.width = config.width or 2
    self.height = config.height or 1
    self.visible = true

    -- 样式
    self.style = config.style or {
        vertical = "│",
        horizontal = "─",
        space = " ",
    }

    return self
end

-- 渲染分隔符
function Separator:render(screen, x, y, width, height)
    if not self.visible then
        return
    end

    if self.type == SEPARATOR_TYPE.VERTICAL then
        self:_render_vertical(screen, x, y, height)
    elseif self.type == SEPARATOR_TYPE.HORIZONTAL then
        self:_render_horizontal(screen, x, y, width)
    else
        self:_render_space(screen, x, y, width, height)
    end
end

-- 渲染垂直分隔符
function Separator:_render_vertical(screen, x, y, height)
    height = height or self.height

    if height <= 0 then
        return
    end

    -- 上边缘
    if height > 2 then
        screen:set(x, y, "├")
    end

    -- 中间
    local mid = math.floor(height / 2)
    for i = 1, height - 2 do
        if i == mid then
            screen:set(x, y + i, self.style.vertical)
        else
            screen:set(x, y + i, self.style.vertical)
        end
    end

    -- 下边缘
    if height > 1 then
        screen:set(x, y + height - 1, "┤")
    end
end

-- 渲染水平分隔符
function Separator:_render_horizontal(screen, x, y, width)
    width = width or self.width

    local char = self.style.horizontal
    screen:set(x, y, "├")
    for i = 1, width - 2 do
        screen:set(x + i, y, char)
    end
    screen:set(x + width - 1, y, "┤")
end

-- 渲染空白间隔
function Separator:_render_space(screen, x, y, width, height)
    width = width or self.width
    height = height or self.height
    screen:fill(x, y, width, height, self.style.space)
end

-- 设置可见性
function Separator:set_visible(visible)
    self.visible = visible
end

-- 获取宽度
function Separator:get_width()
    if self.type == SEPARATOR_TYPE.SPACE then
        return self.width
    else
        return 1
    end
end

-- 获取高度
function Separator:get_height()
    if self.type == SEPARATOR_TYPE.HORIZONTAL then
        return 1
    else
        return self.height
    end
end

-- 工厂方法：创建标准工具栏分隔符
function Separator.create_standard(config)
    return Separator.new({
        type = SEPARATOR_TYPE.VERTICAL,
        height = config and config.height or 3,
    })
end

-- 工厂方法：创建粗分隔符
function Separator.create_heavy(config)
    return Separator.new({
        type = SEPARATOR_TYPE.VERTICAL,
        height = config and config.height or 3,
        style = {
            vertical = "┃",
            horizontal = "═",
            space = " ",
        },
    })
end

-- 工厂方法：创建点分隔符
function Separator.create_dotted(config)
    return Separator.new({
        type = SEPARATOR_TYPE.VERTICAL,
        height = config and config.height or 3,
        style = {
            vertical = "┊",
            horizontal = "┄",
            space = " ",
        },
    })
end

-- 工厂方法：创建间隔
function Separator.create_space(width)
    return Separator.new({
        type = SEPARATOR_TYPE.SPACE,
        width = width or 2,
    })
end

Separator.TYPE = SEPARATOR_TYPE

return Separator

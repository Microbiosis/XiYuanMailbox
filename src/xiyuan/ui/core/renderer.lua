--[[
    GUI Rendering Abstraction Layer - 渲染抽象层
    Author: Microbiosis
    Version: 1.0.0
]]
local _M = {}
local Style = require("xiyuan.ui.core.style")
_M.RendererType = {
    TUI = "tui",
    WEB = "web",
    CANVAS = "canvas",
}
-- RenderContext
local RenderContext = {}
RenderContext.__index = RenderContext
function RenderContext.new(renderer, screen)
    return setmetatable({
        renderer = renderer,
        screen = screen,
        clip_x = 0,
        clip_y = 0,
        clip_width = screen.width,
        clip_height = screen.height,
        transform = {
            translate_x = 0,
            translate_y = 0,
            scale_x = 1,
            scale_y = 1,
        },
        dirty_rects = {},
    }, RenderContext)
end
function RenderContext:set_clip(x, y, width, height)
    self.clip_x = x
    self.clip_y = y
    self.clip_width = width
    self.clip_height = height
end
function RenderContext:reset_clip()
    self.clip_x = 0
    self.clip_y = 0
    self.clip_width = self.screen.width
    self.clip_height = self.screen.height
end
function RenderContext:is_point_in_clip(x, y)
    return x >= self.clip_x and x < self.clip_x + self.clip_width
        and y >= self.clip_y and y < self.clip_y + self.clip_height
end
function RenderContext:translate(dx, dy)
    self.transform.translate_x = self.transform.translate_x + dx
    self.transform.translate_y = self.transform.translate_y + dy
end
function RenderContext:scale(sx, sy)
    self.transform.scale_x = self.transform.scale_x * sx
    self.transform.scale_y = self.transform.scale_y * sy
end
function RenderContext:save()
    return {
        clip_x = self.clip_x,
        clip_y = self.clip_y,
        clip_width = self.clip_width,
        clip_height = self.clip_height,
        transform = {
            translate_x = self.transform.translate_x,
            translate_y = self.transform.translate_y,
            scale_x = self.transform.scale_x,
            scale_y = self.transform.scale_y,
        },
    }
end
function RenderContext:restore(state)
    self.clip_x = state.clip_x
    self.clip_y = state.clip_y
    self.clip_width = state.clip_width
    self.clip_height = state.clip_height
    self.transform.translate_x = state.transform.translate_x
    self.transform.translate_y = state.transform.translate_y
    self.transform.scale_x = state.transform.scale_x
    self.transform.scale_y = state.transform.scale_y
end
-- Renderer
local Renderer = {}
Renderer.__index = Renderer
function _M.new(screen, options)
    local renderer = setmetatable({}, Renderer)
    renderer.screen = screen
    renderer.options = options or {}
    renderer.context = RenderContext.new(renderer, screen)
    renderer.theme = nil
    renderer.default_font = { family = "monospace", size = 14 }
    return renderer
end
function Renderer:set_theme(theme)
    self.theme = theme
end
Renderer.clear = function()
    -- 子类实现
end
function Renderer:draw_background(widget, style)
    local bg_color = style.background_color or Style.color(255, 255, 255)
    if bg_color.a > 0 then
        self:fill_rect(widget.x, widget.y, widget.width, widget.height, bg_color)
    end
end
function Renderer:draw_border(widget, style)
    local border_width = style.border_width or 0
    local border_color = style.border_color or Style.color(0, 0, 0)
    if border_width > 0 and border_color.a > 0 then
        local x, y = widget.x, widget.y
        local w, h = widget.width, widget.height
        self:fill_rect(x, y, w, border_width, border_color)
        self:fill_rect(x, y + h - border_width, w, border_width, border_color)
        self:fill_rect(x, y, border_width, h, border_color)
        self:fill_rect(x + w - border_width, y, border_width, h, border_color)
    end
end
Renderer.fill_rect = function(_, _, _, _, _, _)
    -- 子类实现
end
Renderer.draw_text = function(_, _, _, _, _)
    -- 子类实现
end
Renderer.draw_image = function(_, _, _, _, _, _, _, _, _, _)
    -- 子类实现
end
Renderer.get_text_size = function(_, text, font)
    return #text * (font and font.size or 14), font and font.size or 14
end
function Renderer:render(root)
    self:render_widget(root)
end
function Renderer:render_widget(widget)
    if not widget.flags.visible then
        return
    end
    local abs_x, abs_y = widget:get_absolute_pos()
    local state = self.context:save()
    self.context:translate(abs_x, abs_y)
    if widget.render then
        widget:render(self)
    end
    for _, child in ipairs(widget.children) do
        self:render_widget(child)
    end
    self.context:restore(state)
end
function Renderer:draw_shadow(x, y, width, _, shadow)
    if not shadow or shadow.blur == 0 then return end
    local color = shadow.color or Style.color(0, 0, 0, 64)
    local offset_x = shadow.offset_x or 0
    local offset_y = shadow.offset_y or 2
    local blur = shadow.blur or 4
    local shadow_color = Style.color(color.r, color.g, color.b, (color.a // 2))
    self:fill_rect(x + offset_x, y + offset_y, width, blur, shadow_color)
end
function Renderer:fill_rounded_rect(x, y, width, height, _, color)
    self:fill_rect(x, y, width, height, color)
end
Renderer.present = function()
    -- 子类实现
end
function Renderer:refresh(_)
    self:present()
end
return _M

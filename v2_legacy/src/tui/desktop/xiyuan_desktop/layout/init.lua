--[[
  xiyuan_desktop/layout/init.lua - Desktop 布局模块

  提供各种布局组件
]]

local Layout = {
    BoxLayout = require("src.tui.desktop.xiyuan_desktop.layout.box"),
    HBox = require("src.tui.desktop.xiyuan_desktop.layout.hbox"),
    VBox = require("src.tui.desktop.xiyuan_desktop.layout.vbox"),
    GridLayout = require("src.tui.desktop.xiyuan_desktop.layout.grid"),
    ScrollView = require("src.tui.desktop.xiyuan_desktop.layout.scroll_view"),
}

-- 便捷工厂函数
function Layout.box(config)
    return Layout.BoxLayout.new(config)
end

function Layout.hbox(config)
    return Layout.HBox.new(config)
end

function Layout.vbox(config)
    return Layout.VBox.new(config)
end

function Layout.grid(config)
    return Layout.GridLayout.new(config)
end

function Layout.scroll_view(config)
    return Layout.ScrollView.new(config)
end

-- 创建堆叠布局
function Layout.stack(config)
    local stack = {
        children = {},
        get_preferred_size = function(self)
            local width = 0
            local height = 0
            for _, child in ipairs(self.children) do
                if child.get_preferred_size then
                    local size = child:get_preferred_size()
                    width = math.max(width, size.width)
                    height = math.max(height, size.height)
                end
            end
            return { width = width, height = height }
        end,
        add = function(self, child)
            table.insert(self.children, child)
            return self
        end,
        layout = function(self, container_width, container_height)
            local layouts = {}
            for _, child in ipairs(self.children) do
                layouts[child] = {
                    x = 0,
                    y = 0,
                    width = container_width,
                    height = container_height,
                }
            end
            return layouts
        end,
    }
    return stack
end

-- 创建边框布局
function Layout.border(config)
    local border = {
        top = config.top,
        bottom = config.bottom,
        left = config.left,
        right = config.right,
        center = config.center,
        children = {},

        get_preferred_size = function(self)
            local width = 0
            local height = 0

            if self.center then
                local size = self.center.get_preferred_size and self.center:get_preferred_size() or
                    { width = self.center.width or 100, height = self.center.height or 100 }
                width = math.max(width, size.width)
                height = math.max(height, size.height)
            end

            return { width = width, height = height }
        end,

        add = function(self, position, child)
            self[position] = child
            return self
        end,

        layout = function(self, container_width, container_height)
            local layouts = {}
            local top_h = 30
            local bottom_h = 30
            local left_w = 200
            local right_w = 200

            -- 中心区域
            if self.center then
                layouts[self.center] = {
                    x = left_w,
                    y = top_h,
                    width = container_width - left_w - right_w,
                    height = container_height - top_h - bottom_h,
                }
            end

            -- 顶部
            if self.top then
                layouts[self.top] = {
                    x = 0,
                    y = 0,
                    width = container_width,
                    height = top_h,
                }
            end

            -- 底部
            if self.bottom then
                layouts[self.bottom] = {
                    x = 0,
                    y = container_height - bottom_h,
                    width = container_width,
                    height = bottom_h,
                }
            end

            -- 左侧
            if self.left then
                layouts[self.left] = {
                    x = 0,
                    y = top_h,
                    width = left_w,
                    height = container_height - top_h - bottom_h,
                }
            end

            -- 右侧
            if self.right then
                layouts[self.right] = {
                    x = container_width - right_w,
                    y = top_h,
                    width = right_w,
                    height = container_height - top_h - bottom_h,
                }
            end

            return layouts
        end,
    }

    return border
end

return Layout

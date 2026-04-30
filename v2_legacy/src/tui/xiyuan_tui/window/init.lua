--[[
  xiyuan_tui/window/init.lua - TUI 窗口系统

  汐源邮箱 TUI 窗口管理模块
  提供窗口创建、布局、焦点管理等功能
]]

local xiyuan_tui_window = {
    version = "2.0.0",
}

-- 窗口管理器
local WindowManager = {}
WindowManager.__index = WindowManager

-- 创建窗口管理器
function xiyuan_tui_window.new_manager()
    local self = setmetatable({}, WindowManager)
    self.windows = {}
    self.active_window = nil
    self.next_id = 1
    return self
end

-- 创建窗口
function WindowManager:create_window(config)
    local window = {
        id = self.next_id,
        title = config.title or "Window",
        x = config.x or 0,
        y = config.y or 0,
        width = config.width or 80,
        height = config.height or 24,
        visible = true,
        focused = false,
        modal = config.modal or false,
        parent = config.parent,
        children = {},
        content = nil,
        on_close = config.on_close,
        on_resize = config.on_resize,
        on_keypress = config.on_keypress,
        style = config.style or "default",
    }

    self.next_id = self.next_id + 1
    table.insert(self.windows, window)

    if window.modal then
        self:_bring_to_front(window)
    end

    return window
end

-- 关闭窗口
function WindowManager:close_window(window_id)
    for i, win in ipairs(self.windows) do
        if win.id == window_id then
            if win.on_close then
                win.on_close(win)
            end

            -- 从父窗口移除
            if win.parent then
                for j, child in ipairs(win.parent.children) do
                    if child.id == win.id then
                        table.remove(win.parent.children, j)
                        break
                    end
                end
            end

            table.remove(self.windows, i)

            -- 如果关闭的是活动窗口，激活上一个
            if self.active_window and self.active_window.id == window_id then
                self.active_window = self.windows[#self.windows]
                if self.active_window then
                    self.active_window.focused = true
                end
            end

            return true
        end
    end
    return false
end

-- 获取窗口
function WindowManager:get_window(window_id)
    for _, win in ipairs(self.windows) do
        if win.id == window_id then
            return win
        end
    end
    return nil
end

-- 设置活动窗口
function WindowManager:set_active(window_id)
    local win = self:get_window(window_id)
    if win and win.visible then
        -- 取消之前的活动窗口焦点
        if self.active_window then
            self.active_window.focused = false
        end

        self.active_window = win
        win.focused = true
        self:_bring_to_front(win)
    end
end

-- 隐藏/显示窗口
function WindowManager:show_window(window_id, visible)
    local win = self:get_window(window_id)
    if win then
        win.visible = visible
        if visible and not self.active_window then
            self:set_active(window_id)
        end
    end
end

-- 移动窗口
function WindowManager:move_window(window_id, x, y)
    local win = self:get_window(window_id)
    if win then
        win.x = x
        win.y = y
    end
end

-- 调整窗口大小
function WindowManager:resize_window(window_id, width, height)
    local win = self:get_window(window_id)
    if win then
        win.width = width
        win.height = height
        if win.on_resize then
            win.on_resize(win, width, height)
        end
    end
end

-- 渲染所有窗口
function WindowManager:render(screen)
    for _, win in ipairs(self.windows) do
        if win.visible then
            self:_render_window(screen, win)
        end
    end
end

-- 内部：渲染单个窗口
function WindowManager:_render_window(screen, win)
    local x, y = win.x, win.y
    local w, h = win.width, win.height

    -- 窗口边框
    screen:set(x, y, "┌" .. string.rep("─", w - 2) .. "┐")
    for i = 1, h - 2 do
        screen:set(x, y + i, "│" .. string.rep(" ", w - 2) .. "│")
    end
    screen:set(x, y + h - 1, "└" .. string.rep("─", w - 2) .. "┘")

    -- 标题
    local title = " " .. win.title .. " "
    if #title > w - 2 then
        title = title:sub(1, w - 4) .. ".. "
    end
    screen:set(x + 1, y, title)

    -- 活动窗口高亮
    if win.focused then
        screen:set(x, y, "▣")
        screen:set(x + w - 1, y, "▣")
    end

    -- 渲染内容
    if win.content then
        win.content:render(screen, x + 1, y + 2, w - 2, h - 3)
    end
end

-- 内部：置顶窗口
function WindowManager:_bring_to_front(window)
    for i, win in ipairs(self.windows) do
        if win.id == window.id then
            table.remove(self.windows, i)
            table.insert(self.windows, window)
            break
        end
    end
end

-- 键盘事件处理
function WindowManager:handle_keypress(key)
    if self.active_window and self.active_window.visible then
        -- 检查窗口特定处理
        if self.active_window.on_keypress then
            local handled = self.active_window.on_keypress(key, self.active_window)
            if handled then
                return true
            end
        end

        -- 默认快捷键
        if key == "Esc" then
            if self.active_window.modal then
                self:close_window(self.active_window.id)
                return true
            end
        end
    end
    return false
end

-- 获取所有窗口
function WindowManager:get_all_windows()
    return self.windows
end

-- 获取窗口数量
function WindowManager:count()
    return #self.windows
end

xiyuan_tui_window.WindowManager = WindowManager

return xiyuan_tui_window

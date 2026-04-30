--[[
  xiyuan_tui/tui.lua - TUI 主控模块

  TUI 核心管理器，负责初始化和主循环
]]

local TUI = {}
TUI.__index = TUI

-- 状态
local TUI_STATE = {
    STOPPED = "stopped",
    RUNNING = "running",
    PAUSED = "paused",
}

-- 创建 TUI 实例
function TUI.new(config)
    local self = setmetatable({}, TUI)

    config = config or {}

    -- 核心组件
    self.screen = require("src.tui.xiyuan_tui.screen").current
    self.input = require("src.tui.xiyuan_tui.input").new({
        mode = "raw",
        echo = false,
    })
    self.theme_manager = require("src.tui.xiyuan_tui.themes").create_manager()
    self.widget = require("src.tui.xiyuan_tui.widget")
    self.layout = require("src.tui.xiyuan_tui.layout")

    -- 状态
    self.state = TUI_STATE.STOPPED
    self.root_widget = nil
    self.focused_widget = nil
    self.modal_stack = {}

    -- 事件回调
    self.on_init = config.on_init
    self.on_shutdown = config.on_shutdown
    self.on_keypress = config.on_keypress
    self.on_click = config.on_click
    self.on_resize = config.on_resize

    -- 渲染回调
    self.needs_render = true

    return self
end

-- 初始化
function TUI:init()
    if self.state ~= TUI_STATE.STOPPED then
        return
    end

    -- 设置主题
    self.theme_manager:set_theme("proton")

    -- 初始化终端
    self:_init_terminal()

    -- 启用鼠标
    self.input:enable_mouse()

    -- 调用初始化回调
    if self.on_init then
        self.on_init(self)
    end

    self.state = TUI_STATE.RUNNING
end

-- 初始化终端
function TUI:_init_terminal()
    -- 设置原始模式
    self.input:set_raw_mode(true)

    -- 隐藏光标
    io.write("\x1b[?25l")

    -- 清屏
    io.write("\x1b[2J")
    io.write("\x1b[H")

    -- 确保输出
    io.stdout:flush()
end

-- 恢复终端
function TUI:_restore_terminal()
    -- 显示光标
    io.write("\x1b[?25h")

    -- 重置颜色
    io.write("\x1b[0m")

    -- 移动到终端底部
    local size = self.input:get_terminal_size()
    io.write(string.format("\x1b[%d;1H", size.rows))

    -- 禁用鼠标
    self.input:disable_mouse()

    -- 退出原始模式
    self.input:set_raw_mode(false)
end

-- 设置根组件
function TUI:set_root(widget)
    self.root_widget = widget
    self.needs_render = true
end

-- 获取根组件
function TUI:get_root()
    return self.root_widget
end

-- 设置焦点
function TUI:set_focus(widget)
    local old = self.focused_widget

    if old == widget then
        return
    end

    if old and old.on_blur then
        old:on_blur()
    end

    self.focused_widget = widget

    if widget and widget.on_focus then
        widget:on_focus()
    end

    self.needs_render = true
end

-- 获取焦点
function TUI:get_focus()
    return self.focused_widget
end

-- 运行主循环
function TUI:run()
    self:init()

    while self.state == TUI_STATE.RUNNING do
        self:_process_events()
        self:_update()
        self:_render()
    end

    self:_shutdown()
end

-- 处理事件
function TUI:_process_events()
    -- 读取按键（非阻塞）
    local key = self.input:get_key(true)

    if not key then
        return
    end

    -- 处理特殊键
    if key == "ctrl_c" then
        self:stop()
        return
    elseif key == "ctrl_z" then
        self:pause()
        return
    elseif key == "resize" then
        self:_handle_resize()
        return
    end

    -- 鼠标事件
    if key.mouse then
        self:_handle_mouse(key)
        return
    end

    -- 键盘事件
    self:_handle_keypress(key)
end

-- 处理键盘
function TUI:_handle_keypress(key)
    -- 模态组件优先处理
    if #self.modal_stack > 0 then
        local modal = self.modal_stack[#self.modal_stack]
        if modal.handle_keypress then
            if modal:handle_keypress(key) then
                self.needs_render = true
                return
            end
        end
    end

    -- 焦点组件处理
    if self.focused_widget and self.focused_widget.handle_keypress then
        if self.focused_widget:handle_keypress(key) then
            self.needs_render = true
            return
        end
    end

    -- 根组件处理
    if self.root_widget and self.root_widget.handle_keypress then
        if self.root_widget:handle_keypress(key) then
            self.needs_render = true
            return
        end
    end

    -- 回调处理
    if self.on_keypress then
        self.on_keypress(self, key)
        self.needs_render = true
    end
end

-- 处理鼠标
function TUI:_handle_mouse(event)
    local x, y = event.x, event.y

    -- 查找点击的组件
    local target = self:_find_widget_at(x, y)

    if target then
        if event.type == "press" then
            self:set_focus(target)
            if target.handle_click then
                target:handle_click(x, y, event.button)
            end
        elseif event.type == "drag" and target.handle_drag then
            target:handle_drag(x, y, event.button)
        elseif event.type == "release" and target.handle_release then
            target:handle_release(x, y, event.button)
        end
    end

    if self.on_click then
        self.on_click(self, x, y, event.button)
    end

    self.needs_render = true
end

-- 处理窗口大小改变
function TUI:_handle_resize()
    local size = self.input:get_terminal_size()

    if self.screen then
        self.screen:resize(size.columns, size.rows)
    end

    if self.on_resize then
        self.on_resize(self, size.columns, size.rows)
    end

    self.needs_render = true
end

-- 查找指定位置的组件
function TUI:_find_widget_at(x, y)
    return self:_search_widget(self.root_widget, x, y)
end

function TUI:_search_widget(widget, x, y)
    if not widget or not widget.visible then
        return nil
    end

    -- 检查是否在组件范围内
    local w = widget.width or 0
    local h = widget.height or 0

    if x < widget.x or x >= widget.x + w or y < widget.y or y >= widget.y + h then
        return nil
    end

    -- 检查子组件
    if widget.children then
        for _, child in ipairs(widget.children) do
            local found = self:_search_widget(child, x, y)
            if found then
                return found
            end
        end
    end

    return widget
end

-- 更新
function TUI:_update()
    -- 更新根组件
    if self.root_widget and self.root_widget.update then
        self.root_widget:update()
    end

    -- 动画更新
    self:_update_animations()
end

-- 更新动画
function TUI:_update_animations()
    -- 预留动画系统接口
end

-- 渲染
function TUI:_render()
    if not self.needs_render then
        return
    end

    -- 清屏
    io.write("\x1b[2J")
    io.write("\x1b[H")

    -- 渲染根组件
    if self.root_widget and self.root_widget.render then
        self.root_widget:render(self.screen)
    end

    -- 渲染模态组件
    for _, modal in ipairs(self.modal_stack) do
        if modal.render then
            modal:render(self.screen)
        end
    end

    -- 刷新显示
    io.stdout:flush()

    self.needs_render = false
end

-- 标记需要渲染
function TUI:mark_dirty()
    self.needs_render = true
end

-- 停止
function TUI:stop()
    self.state = TUI_STATE.STOPPED
end

-- 暂停
function TUI:pause()
    self.state = TUI_STATE.PAUSED
end

-- 恢复
function TUI:resume()
    if self.state == TUI_STATE.PAUSED then
        self.state = TUI_STATE.RUNNING
    end
end

-- 关闭
function TUI:_shutdown()
    self:_restore_terminal()

    if self.on_shutdown then
        self.on_shutdown(self)
    end

    self.state = TUI_STATE.STOPPED
end

-- 推入模态
function TUI:push_modal(widget)
    table.insert(self.modal_stack, widget)
    self.needs_render = true
end

-- 弹出模态
function TUI:pop_modal()
    if #self.modal_stack > 0 then
        table.remove(self.modal_stack)
        self.needs_render = true
    end
end

TUI.STATE = TUI_STATE

return TUI

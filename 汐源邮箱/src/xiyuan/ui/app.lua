--[[
    GUI Application Entry - GUI 应用入口
    Author: Microbiosis
    Version: 1.1.0
]]
local _M = {}
local version = require("xiyuan.version")
local Event = require("xiyuan.ui.core.event")
local Style = require("xiyuan.ui.core.style")
local TUI = require("xiyuan.ui.platform.tui")
local Window = require("xiyuan.ui.widgets.window")
local Panel = require("xiyuan.ui.widgets.panel")
local Button = require("xiyuan.ui.widgets.button")
local Label = require("xiyuan.ui.widgets.label")
local Mailbox = require("xiyuan.ui.widgets.mailbox")
local InboxScreen = require("xiyuan.ui.screens.inbox")
local ComposeScreen = require("xiyuan.ui.screens.compose")
local SettingsScreen = require("xiyuan.ui.screens.settings")
_M.ScreenType = {
    INBOX = "inbox",
    COMPOSE = "compose",
    SETTINGS = "settings",
}
--============================================
-- 应用类
--============================================
local App = {}
App.__index = App
_M.App = App
--[[
    创建GUI应用
    @param options table 配置选项
    @return App
]]
function _M.new(options)
    local app = setmetatable({}, App)

    -- 应用配置
    app.options = options or {}
    app.screenWidth = app.options.width or 120
    app.screenHeight = app.options.height or 40
    app.themeName = app.options.theme or "dark"
    app.title = app.options.title or (version.NAME_CN .. " " .. version.VERSION)

    -- 状态
    app.running = false
    app.paused = false
    app.currentScreen = _M.ScreenType.INBOX
    app.theme = nil

    -- 屏幕
    app.window = nil
    app.screen = nil
    app.screens = {}

    -- 渲染器
    app.renderer = nil
    app.screenBuffer = nil

    -- 时间管理
    app.lastTime = 0
    app.deltaTime = 0
    app.fps = 0
    app.frameCount = 0
    app.fpsUpdateTime = 0

    -- 邮箱数据
    app.mails = {}
    app.drafts = {}
    app.accounts = {}
    app.currentAccount = nil

    -- 输入状态
    app.inputState = {
        mouseX = 0,
        mouseY = 0,
        mouseButtons = {},
        keys = {},
    }

    -- 焦点组件
    app.focusedWidget = nil
    app.hoveredWidget = nil

    -- 脏标记
    app.needsRender = true

    return app
end
--============================================
-- 生命周期
--============================================
--[[
    初始化应用
]]
function App:init()
    print("正在初始化应用...")

    -- 创建主题
    if self.themeName == "dark" then
        self.theme = Style.darkTheme()
    else
        self.theme = Style.lightTheme()
    end

    -- 应用计算样式
    self:_computeStyles()

    -- 创建主窗口
    self.window = Window.new({
        title = self.title,
        width = self.screenWidth,
        height = self.screenHeight,
        showTitleBar = true,
        showBorder = true,
    })

    -- 初始化 TUI
    self.screenBuffer, self.renderer = TUI.init(self.screenWidth, self.screenHeight)

    -- 创建屏幕
    self:_createScreens()

    -- 创建主面板
    self:_createMainPanel()

    -- 初始化事件处理
    self:_initEventHandling()

    -- 初始化输入
    self:_initInput()

    -- 加载模拟数据
    self:_loadMockData()

    -- 显示收件箱
    self:showScreen(_M.ScreenType.INBOX)

    print("应用初始化完成")
end
--[[
    计算样式
]]
function App:_computeStyles()
    -- 为所有组件计算样式
    local function computeWidgetStyles(widget)
        local computed = Style.computeStyle(widget, self.theme.stylesheet)
        widget.properties = computed

        for _, child in ipairs(widget.children or {}) do
            computeWidgetStyles(child)
        end
    end

    if self.window then
        computeWidgetStyles(self.window)
    end
end
--[[
    创建屏幕
]]
function App:_createScreens()
    -- 收件箱
    self.screens.inbox = InboxScreen.new({
        width = self.screenWidth - 2,
        height = self.screenHeight - 4,
        theme = self.theme,
        account = {
            email = "user@example.com",
            name = "用户",
        },
    })

    -- 写邮件
    self.screens.compose = ComposeScreen.new({
        width = self.screenWidth - 2,
        height = self.screenHeight - 4,
        theme = self.theme,
    })

    -- 设置
    self.screens.settings = SettingsScreen.new({
        width = self.screenWidth - 20,
        height = self.screenHeight - 4,
        theme = self.theme,
    })

    -- 绑定回调
    self.screens.compose.onSend = function(mail)
        self:sendMail(mail)
    end

    self.screens.compose.onSaveDraft = function(draft)
        self:saveDraft(draft)
    end

    self.screens.inbox.onMailSelected = function(_, mail)
        self:previewMail(mail)
    end
end
--[[
    创建主面板
]]
function App:_createMainPanel()
    self.mainPanel = Panel.new({
        width = self.screenWidth - 2,
        height = self.screenHeight - 4,
        showBorder = false,
    })

    -- 工具栏
    self:_createToolbar()

    -- 侧边栏
    self:_createSidebar()

    -- 内容区
    self:_createContentArea()
end
--[[
    创建工具栏
]]
function App:_createToolbar()
    self.toolbar = Panel.new({
        width = self.mainPanel.width,
        height = 3,
        showBorder = false,
    })

    self.btnCompose = Button.new({
        text = "✏️ 写邮件",
        width = 12,
        height = 1,
    })
    self.btnCompose.onClick = function()
        self:showScreen(_M.ScreenType.COMPOSE)
    end

    self.btnRefresh = Button.new({
        text = "🔄 刷新",
        width = 10,
        height = 1,
    })
    self.btnRefresh.onClick = function()
        self:refreshMailList()
    end

    self.btnSettings = Button.new({
        text = "⚙️ 设置",
        width = 10,
        height = 1,
    })
    self.btnSettings.onClick = function()
        self:showScreen(_M.ScreenType.SETTINGS)
    end

    -- 添加到工具栏
    self.toolbar:add_child(self.btnCompose)
    self.toolbar:add_child(self.btnRefresh)
    self.toolbar:add_child(self.btnSettings)

    -- 标题
    self.titleLabel = Label.new({
        text = self.title,
        width = 30,
        height = 1,
    })
    self.titleLabel:setAlign("center")

    -- 添加到主面板
    self.mainPanel:add_child(self.toolbar)
end
--[[
    创建侧边栏
]]
function App:_createSidebar()
    self.sidebar = Mailbox.newMailboxSidebar({
        width = 20,
        height = self.mainPanel.height - self.toolbar.height - 3,
    })

    self.sidebar.onFolderSelected = function(folderId)
        self:onFolderSelected(folderId)
    end

    self.mainPanel:add_child(self.sidebar)
end
--[[
    创建内容区
]]
function App:_createContentArea()
    local contentX = self.sidebar.width + 1
    local contentWidth = self.mainPanel.width - self.sidebar.width - 1

    -- 邮件列表
    self.mailList = Mailbox.newMailList({
        width = contentWidth,
        height = ((self.mainPanel.height - self.toolbar.height - 3) * 0.6),
        columns = {
            { title = "状态", data = "statusIcon", width = 2 },
            { title = "星", data = "starIcon", width = 1 },
            { title = "发件人", data = "from", width = 18 },
            { title = "主题", data = "subject", width = 40 },
            { title = "日期", data = "date", width = 12 },
            { title = "大小", data = "size", width = 8 },
        },
    })

    self.mailList.onItemClick = function(index, mail)
        self:onMailSelected(index, mail)
    end

    self.mailList.onItemActivate = function(index, mail)
        self:onMailDoubleClick(index, mail)
    end

    self.mailList.x = contentX
    self.mailList.y = self.toolbar.height + 1

    -- 邮件预览
    self.mailPreview = Mailbox.newMailPreview({
        width = contentWidth,
        height = (self.mainPanel.height - self.toolbar.height - 3) * 0.4 - 1,
    })

    self.mailPreview.x = contentX
    self.mailPreview.y = self.mailList.y + self.mailList.height + 1

    self.mainPanel:add_child(self.mailList)
    self.mainPanel:add_child(self.mailPreview)
end
--============================================
-- 事件处理
--============================================
--[[
    初始化事件处理
]]
function App:_initEventHandling()
    -- 键盘事件
    Event.on(self, Event.EventType.KEY_PRESS, function(event)
        self:handleKeyPress(event)
    end)

    Event.on(self, Event.EventType.KEY_RELEASE, function(event)
        self:handleKeyRelease(event)
    end)

    -- 鼠标事件
    Event.on(self, Event.EventType.MOVE, function(event)
        self:handleMouseMove(event)
    end)

    Event.on(self, Event.EventType.CLICK, function(event)
        self:handleClick(event)
    end)

    Event.on(self, Event.EventType.SCROLL, function(event)
        self:handleScroll(event)
    end)
end
--[[
    初始化输入
    设置终端为原始模式（跨平台兼容）
]]
function App._initInput()
    -- 跨平台终端控制已在 TUI.init() 中处理
    -- 此函数保留用于未来扩展
end
--[[
    处理键盘按下
    @param event table 事件
]]
function App:handleKeyPress(event)
    -- 更新按键状态
    self.inputState.keys[event.key] = true

    -- 全局快捷键
    if event.modifiers.ctrl then
        if event.key == "n" or event.key == "N" then
            self:showScreen(_M.ScreenType.COMPOSE)
        elseif event.key == "r" or event.key == "R" then
            self:refreshMailList()
        elseif event.key == "q" or event.key == "Q" then
            self:quit()
        end
    end

    -- Tab 切换焦点
    if event.key == "tab" then
        self:focusNextWidget()
    end

    -- Escape 返回
    if event.key == "escape" then
        if self.currentScreen == _M.ScreenType.COMPOSE then
            self:showScreen(_M.ScreenType.INBOX)
        end
    end

    -- 分发到焦点组件
    if self.focusedWidget and self.focusedWidget.handleKeyEvent then
        self.focusedWidget:handleKeyEvent(event)
    end

    self.needsRender = true
end
--[[
    处理键盘释放
    @param event table 事件
]]
function App:handleKeyRelease(event)
    self.inputState.keys[event.key] = false
end
--[[
    处理鼠标移动
    @param event table 事件
]]
function App:handleMouseMove(event)
    local _, _ = self.inputState.mouseX, self.inputState.mouseY
    self.inputState.mouseX = event.pos.x
    self.inputState.mouseY = event.pos.y

    -- 检测悬停
    local widget = self:getWidgetAtPosition(event.pos.x, event.pos.y)
    if widget ~= self.hoveredWidget then
        if self.hoveredWidget then
            self.hoveredWidget:emit("leave", event)
        end
        if widget then
            widget:emit("enter", event)
        end
        self.hoveredWidget = widget
    end

    -- 分发鼠标移动事件
    if widget then
        Event.dispatch(widget, Event.EventType.MOVE, {
            pos = event.pos
        })
    end

    self.needsRender = true
end
--[[
    处理点击
    @param event table 事件
]]
function App:handleClick(event)
    local widget = self:getWidgetAtPosition(event.pos.x, event.pos.y)

    if widget then
        -- 设置焦点
        if self.focusedWidget ~= widget then
            if self.focusedWidget then
                self.focusedWidget:blur()
            end
            self.focusedWidget = widget
            widget:focus()
        end

        -- 分发点击事件
        Event.dispatch(widget, Event.EventType.CLICK, {
            pos = event.pos,
            button = event.button
        })
    else
        -- 失去焦点
        if self.focusedWidget then
            self.focusedWidget:blur()
            self.focusedWidget = nil
        end
    end

    self.needsRender = true
end
--[[
    处理滚动
    @param event table 事件
]]
function App:handleScroll(event)
    local widget = self:getWidgetAtPosition(event.pos.x, event.pos.y)

    if widget then
        Event.dispatch(widget, Event.EventType.SCROLL, {
            pos = event.pos,
            deltaY = event.deltaY
        })
    end

    self.needsRender = true
end
--[[
    获取指定位置的组件
    @param x number X坐标
    @param y number Y坐标
    @return Widget|nil
]]
function App:getWidgetAtPosition(x, y)
    -- 从子组件开始递归查找
    return self:_findWidgetAt(self.mainPanel, x, y)
end
function App:_findWidgetAt(widget, x, y)
    if not widget or not widget.flags.visible then return nil end

    -- 检查是否在边界内
    if x < widget.x or x >= widget.x + widget.width or
       y < widget.y or y >= widget.y + widget.height then
        return nil
    end

    -- 从后往前检查子组件（后添加的在上层）
    if widget.children then
        for i = #widget.children, 1, -1 do
            local child = widget.children[i]
            local found = self:_findWidgetAt(child, x, y)
            if found then return found end
        end
    end

    return widget
end
--[[
    焦点切换到下一个组件
]]
function App:focusNextWidget()
    local widgets = self:_collectFocusableWidgets()

    if #widgets == 0 then return end

    local currentIndex = 1
    for i, w in ipairs(widgets) do
        if w == self.focusedWidget then
            currentIndex = i
            break
        end
    end

    local nextIndex = (currentIndex % #widgets) + 1

    if self.focusedWidget then
        self.focusedWidget:blur()
    end

    self.focusedWidget = widgets[nextIndex]
    self.focusedWidget:focus()
end
function App:_collectFocusableWidgets(widget, result)
    result = result or {}
    widget = widget or self.mainPanel

    if widget.flags and widget.flags.visible and widget.flags.enabled then
    -- [REFACTOR: deep nesting detected, depth=4]
        -- 检查是否可以获取焦点
        if widget.focus then
            table.insert(result, widget)
        end

        -- 递归子组件
        if widget.children then
            for _, child in ipairs(widget.children) do
                self:_collectFocusableWidgets(child, result)
            end
        end
    end

    return result
end
--============================================
-- 主循环
--============================================
--[[
    运行应用
]]
function App:run()
    self:init()

    self.running = true
    self.lastTime = os.clock()

    print("应用运行中...")
    print("按 Ctrl+Q 退出")

    while self.running do
        -- 计算时间
        local currentTime = os.clock()
        self.deltaTime = currentTime - self.lastTime
        self.lastTime = currentTime

        -- 更新 FPS
        self.frameCount = self.frameCount + 1
        if currentTime - self.fpsUpdateTime >= 1.0 then
            self.fps = self.frameCount
            self.frameCount = 0
            self.fpsUpdateTime = currentTime
        end

        -- 处理事件
        self:processEvents()

        -- 更新
        self:update(self.deltaTime)

        -- 渲染
        if self.needsRender then
            self:render()
        end

        -- 交换缓冲
        self:present()
    end

    self:shutdown()
end
--[[
    处理事件
]]
function App:processEvents()
    -- 读取输入
    local input = io.stdin:read(1)

    while input do
    -- [REFACTOR: deep nesting detected, depth=5]
        -- 处理输入字符
        if input == "\027" then  -- ESC
        -- [REFACTOR: deep nesting detected, depth=4]
            -- 可能是一个转义序列
            local next1 = io.stdin:read(1)
            if next1 == "[" then
                local next2 = io.stdin:read(1)
                if next2 then
                    local key = self:_decodeEscapeSequence(next1 .. next2)
                    if key then
                        Event.dispatch(self, Event.EventType.KEY_PRESS, {
                            key = key,
                            modifiers = {}
                        })
                    end
                end
            end
        elseif input == "\n" or input == "\r" then
            Event.dispatch(self, Event.EventType.KEY_PRESS, {
                key = "return",
                modifiers = {}
            })
        elseif input == "\t" then
            Event.dispatch(self, Event.EventType.KEY_PRESS, {
                key = "tab",
                modifiers = {}
            })
        elseif input == "\027" then
            -- ESC 键
            Event.dispatch(self, Event.EventType.KEY_PRESS, {
                key = "escape",
                modifiers = {}
            })
        else
            -- 普通字符
            local byte = string.byte(input)
            if byte >= 32 then  -- 可显示字符
                Event.dispatch(self, Event.EventType.INPUT, {
                    char = input
                })
            end
        end

        input = io.stdin:read(1)
    end
end
--[[
    解码转义序列
    @param seq string 序列
    @return string 按键名
]]
function App._decodeEscapeSequence(seq)
    local keys = {
        ["[A"] = "up",
        ["[B"] = "down",
        ["[C"] = "right",
        ["[D"] = "left",
        ["[H"] = "home",
        ["[F"] = "end",
        ["[5~"] = "pageup",
        ["[6~"] = "pagedown",
    }

    return keys[seq]
end
function App:update(_)
    self.needsRender = true
end
--[[
    渲染应用
]]
function App:render()
    -- 清屏
    TUI.clearScreen(self.screenBuffer, self.theme.variables["--bg-color"] or Style.color(30, 30, 30))

    -- 设置默认颜色
    self.renderer:setDefaultColor(
        self.theme.variables["--fg-color"] or Style.color(255, 255, 255),
        self.theme.variables["--bg-color"] or Style.color(30, 30, 30)
    )

    -- 渲染主面板
    self.mainPanel.x = 1
    self.mainPanel.y = 1
    self.mainPanel:render(self.renderer, self.theme)

    -- 渲染邮件列表
    self.mailList:render(self.renderer, self.theme)

    -- 渲染预览面板
    self.mailPreview:render(self.renderer, self.theme)

    -- 渲染侧边栏
    self.sidebar:render(self.renderer, self.theme)

    -- 渲染工具栏按钮
    self:_renderToolbar()

    -- 渲染焦点指示
    if self.focusedWidget then
        self:_renderFocusIndicator()
    end

    -- 渲染状态栏
    self:_renderStatusBar()
end
--[[
    渲染工具栏
]]
function App:_renderToolbar()
    local x, y = 1, 1

    -- 标题
    self.renderer:center(x, y, self.screenWidth - 2, self.title, Style.color(255, 255, 255))

    -- 按钮
    local btnX = x + 2
    self.btnCompose.x = btnX
    self.btnCompose.y = y + 1
    self.btnCompose:render(self.renderer, self.theme)

    btnX = btnX + self.btnCompose.width + 1
    self.btnRefresh.x = btnX
    self.btnRefresh.y = y + 1
    self.btnRefresh:render(self.renderer, self.theme)

    btnX = btnX + self.btnRefresh.width + 1
    self.btnSettings.x = btnX
    self.btnSettings.y = y + 1
    self.btnSettings:render(self.renderer, self.theme)
end
--[[
    渲染焦点指示
]]
function App:_renderFocusIndicator()
    local widget = self.focusedWidget
    if widget and widget.x and widget.y then
        -- 在焦点组件周围绘制焦点框
        local style = self.theme.variables["--focus-color"] or Style.color(66, 133, 244)
        TUI.drawBorder(self.screenBuffer, widget.x, widget.y, widget.width, widget.height, "single", style)
    end
end
--[[
    渲染状态栏
]]
function App:_renderStatusBar()
    local y = self.screenHeight

    -- 背景
    self.renderer:fill(1, y, self.screenWidth, 1, " ", Style.color(20, 20, 20))

    -- 邮件计数
    local statusText = string.format("邮件: %d | 未读: %d | FPS: %d",
        self.mailList.totalCount, self.mailList.unreadCount, self.fps)

    self.renderer:text(2, y, statusText, Style.color(180, 180, 180))

    -- 当前时间
    local timeText = os.date("%Y-%m-%d %H:%M")
    self.renderer:text(self.screenWidth - #timeText - 1, y, timeText, Style.color(180, 180, 180))
end
--[[
    呈现渲染结果
]]
function App:present()
    TUI.present(self.screenBuffer)
end
--[[
    关闭应用
]]
function App.shutdown()
    print("\n正在关闭应用...")
    TUI.shutdown()

    -- 终端恢复已在 TUI.shutdown() 中处理（跨平台兼容）
    -- 跨平台终端控制模块: src/xiyuan/ui/core/terminal.lua

    print("应用已关闭")
end
--============================================
-- 屏幕管理
--============================================
--[[
    显示屏幕
    @param screenType string 屏幕类型
]]
function App:showScreen(screenType)
    self.currentScreen = screenType

    -- 隐藏所有屏幕
    for _, screen in pairs(self.screens) do
        screen.flags.visible = false
    end

    -- 显示指定屏幕
    if self.screens[screenType] then
        self.screens[screenType].flags.visible = true
    end

    self.needsRender = true
end
--============================================
-- 邮件操作
--============================================
--[[
    加载模拟数据
]]
function App:_loadMockData()
    local mockMails = {
        {
            id = "1",
            from = "system@example.com",
            fromName = "系统通知",
            to = "user@example.com",
            subject = "欢迎使用汐源Lua邮箱",
            preview = "感谢您使用汐源Lua邮箱！这是一个功能强大的邮件客户端...",
            date = "2025-01-15",
            time = "10:30",
            size = "5.2 KB",
            sizeBytes = 5324,
            unread = true,
            starred = false,
            attachment = false,
        },
        {
            id = "2",
            from = "newsletter@example.com",
            fromName = "技术周报",
            to = "user@example.com",
            subject = "【技术周报】2025年第3期",
            preview = "本期主要内容：Lua 5.4新特性解析、GUI框架性能优化...",
            date = "2025-01-14",
            time = "09:00",
            size = "128.5 KB",
            sizeBytes = 131584,
            unread = true,
            starred = true,
            attachment = true,
        },
        {
            id = "3",
            from = "colleague@example.com",
            fromName = "张三",
            to = "user@example.com",
            subject = "项目进度汇报",
            preview = "本周完成了以下工作：1. GUI框架重构 2. 邮件列表虚拟滚动...",
            date = "2025-01-13",
            time = "16:45",
            size = "12.3 KB",
            sizeBytes = 12595,
            unread = false,
            starred = false,
            attachment = false,
        },
    }

    self.mailList:setMails(mockMails)

    -- 更新侧边栏计数
    self.sidebar:setFolderCount("inbox", self.mailList.totalCount)
    self.sidebar:setFolderCount("starred", 1)
end
--[[
    刷新邮件列表
]]
function App:refreshMailList()
    print("正在刷新邮件...")
    -- 模拟刷新
    self:_loadMockData()
    print("邮件刷新完成")
end
--[[
    预览邮件
    @param mail table 邮件
]]
function App:previewMail(mail)
    self.mailPreview:setMail(mail)
end
--[[
    邮件选中
    @param index number 索引
    @param mail table 邮件
]]
function App:onMailSelected(index, mail)
    self.mailPreview:setMail(mail)

    -- 标记为已读
    self.mailList:markAsRead(index)
end
--[[
    邮件双击
    @param index number 索引
    @param mail table 邮件
]]
function App.onMailDoubleClick(_, _, mail)
    -- 可以打开邮件详情视图
    print("打开邮件:", mail.subject)
end
--[[
    文件夹选中
    @param folderId string 文件夹ID
]]
function App:onFolderSelected(folderId)
    self.mailList:setFilter(folderId)
end
--[[
    发送邮件
    @param mail table 邮件数据
]]
function App:sendMail(mail)
    print("发送邮件:", mail.subject)
    -- 实际发送逻辑
    self:showScreen(_M.ScreenType.INBOX)
end
--[[
    保存草稿
    @param draft table 草稿数据
]]
function App:saveDraft(draft)
    print("保存草稿:", draft.subject)
    table.insert(self.drafts, draft)
end
--[[
    退出应用
]]
function App:quit()
    self.running = false
end
--============================================
-- 导出
--============================================
return _M

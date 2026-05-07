--[[
XiYuanGUIApp — 原生 GUI 应用（IUP）
Proton Mail 灵感 · 深色侧边栏 · 三栏布局 · 自适应断点
]]

local XiYuanGUIApp = {}
XiYuanGUIApp.__index = XiYuanGUIApp

------------------------------------------------------------------------------
-- 平台检测
------------------------------------------------------------------------------

local function detect_platform()
    if package.config:sub(1, 1) == "\\" then return "windows" end
    local f = io.popen("uname -s 2>/dev/null", "r")
    if f then
        local s = f:read("*a"):lower()
        f:close()
        if s:find("darwin") then return "macos"
        elseif s:find("linux") then return "linux"
        end
    end
    return "unknown"
end

------------------------------------------------------------------------------
-- IUP 加载（优雅降级到 TUI）
------------------------------------------------------------------------------

local function load_iup()
    local ok, iup = pcall(require, "iuplua")
    if not ok then return nil, "iuplua not installed" end
    return iup
end

------------------------------------------------------------------------------
-- 设计令牌（内联轻量版，避免循环依赖）
------------------------------------------------------------------------------

local function load_tokens()
    local ok, t = pcall(require, "xiyan.ui.tokens")
    if ok then return t end
    -- 回退到硬编码的基本令牌
    return {
        color = {
            sidebar = { bg = "28 27 36", fg = "217 217 227", selected = "42 41 51", separator = "45 44 55" },
            content = { bg = "245 245 247", card = "255 255 255", text = "28 28 30", secondary = "142 142 147" },
            purple = { primary = "109 74 255", hover = "139 111 255" },
        },
        size = {
            sidebar_width = 240, mail_row_height = 56, compose_btn_height = 44,
            searchbox_height = 36, toolbar_height = 48,
        },
        space = { sm = 8, md = 12, lg = 16 },
        breakpoint = { desktop = 960, tablet = 720 },
    }
end

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------

function XiYuanGUIApp.new(options)
    local self = setmetatable({}, XiYuanGUIApp)
    self._options = options or {}
    self._title = self._options.title or "XiYuan Mailbox"
    self._width = self._options.width or 1200
    self._height = self._options.height or 800
    self._running = false
    self._iup_available = false
    self._backend = nil

    -- 状态
    self._current_folder = "inbox"
    self._current_mail = nil
    self._layout_mode = "three_column"  -- three_column | two_column | single_column
    self._sidebar_visible = true
    self._reading_pane_visible = true
    self._right_panel_visible = true

    -- 数据引用（由外部设置）
    self._folders = {}
    self._emails = {}
    self._accounts = {}

    self._tokens = load_tokens()
    return self
end

------------------------------------------------------------------------------
-- 初始化
------------------------------------------------------------------------------

function XiYuanGUIApp:init(options)
    options = options or {}
    if options.app then self._app = options.app end

    local iup, err = load_iup()
    if not iup then
        -- 回退到 TUI
        return self:_init_tui_fallback(err)
    end

    self._iup = iup
    self._iup_available = true
    self._platform = detect_platform()
    self._backend = "iup"

    -- 加载主题
    local ok, Theme = pcall(require, "xiyan.ui.theme.XiYuanTheme")
    if ok then
        self._theme = Theme.new()
    end

    return true
end

function XiYuanGUIApp:_init_tui_fallback(err)
    self._backend = "tui"
    local ok, TUIApp = pcall(require, "xiyan.ui.XiYuanTUIApp")
    if ok then
        self._tui = TUIApp.new()
        return self._tui:init({ app = self._app })
    end
    return false, "TUI fallback failed: " .. tostring(err)
end

------------------------------------------------------------------------------
-- 构建主窗口
------------------------------------------------------------------------------

function XiYuanGUIApp:build()
    if not self._iup_available then return false, "IUP not available" end

    local iup = self._iup
    local T = self._tokens

    -- === 侧边栏 ===
    self._sidebar = self:_build_sidebar(iup, T)

    -- === 邮件列表栏 ===
    self._mail_list_panel = self:_build_mail_list(iup, T)

    -- === 阅读面板 ===
    self._reading_pane = self:_build_reading_pane(iup, T)

    -- === 右侧面板（日历/联系人） ===
    self._right_panel = self:_build_right_panel(iup, T)

    -- === 主布局：三栏 ===
    -- 侧边栏 | 分隔线 | 邮件列表 | 分隔线 | 阅读面板 | 分隔线 | 右侧面板
    local sep1 = iup.label{ title = "", bgcolor = T.color.sidebar.separator, size = "1x*", expand = "VERTICAL" }
    local sep2 = iup.label{ title = "", bgcolor = T.color.content.separator, size = "1x*", expand = "VERTICAL" }
    local sep3 = iup.label{ title = "", bgcolor = T.color.content.separator, size = "1x*", expand = "VERTICAL" }

    local main_hbox = iup.hbox{
        self._sidebar,
        sep1,
        self._mail_list_panel,
        sep2,
        self._reading_pane,
        sep3,
        self._right_panel,
        gap = 0,
        margin = "0x0",
        alignment = "ALEFT",
    }

    -- 主对话框
    self._dialog = iup.dialog{
        main_hbox,
        title = self._title,
        size = string.format("%dx%d", self._width, self._height),
        bgcolor = T.color.content.bg,
        resize = "YES",
        maxbox = "YES",
        minbox = "YES",
    }

    -- 窗口大小变化 -> 自适应布局
    self._dialog:set_callback("resize_cb", function(_, w, h)
        self._width = w
        self._height = h
        self:_adapt_layout(w)
        return iup.DEFAULT
    end)

    -- 关闭
    self._dialog:set_callback("close_cb", function()
        self:stop()
        return iup.CLOSE
    end)

    return true
end

------------------------------------------------------------------------------
-- 侧边栏构建
------------------------------------------------------------------------------

function XiYuanGUIApp:_build_sidebar(iup, T)
    local SB = T.color.sidebar
    local SW = T.size.sidebar_width

    -- 账户信息
    local account_label = iup.label{
        title = "xiyuan@mail.com",
        fgcolor = SB.fg,
        bgcolor = SB.bg,
        font = string.format("%s, %s %d", "sans-serif", "Bold", 12),
        expand = "HORIZONTAL",
        padding = string.format("%dx%d", T.space.lg, T.space.lg),
    }

    -- 撰写按钮
    local compose_btn = iup.button{
        title = "  ✏  撰写新邮件",
        fgcolor = "255 255 255",
        bgcolor = T.color.purple.primary,
        font = string.format("%s, %s %d", "sans-serif", "Bold", 12),
        size = string.format("*x%d", T.size.compose_btn_height),
        expand = "HORIZONTAL",
        padding = string.format("%dx%d", T.space.md, T.space.sm),
    }
    compose_btn:set_callback("action", function()
        self:open_composer()
    end)

    -- 文件夹列表
    self._folder_tree = iup.list{
        dropdown = "NO",
        visiblelines = "12",
        expand = "YES",
        bgcolor = SB.bg,
        fgcolor = SB.fg,
        font = string.format("%s, %d", "sans-serif", 12),
        spacing = T.space.sm,
    }
    self._folder_tree:set_callback("action", function(_, text, item, state)
        if state == 1 then
            self._current_folder = text
            self:_on_folder_changed(text)
        end
    end)

    -- 底部分隔线和设置
    local bottom_sep = iup.label{
        title = "",
        bgcolor = SB.separator,
        size = "*x1",
        expand = "HORIZONTAL",
    }

    local settings_btn = iup.button{
        title = "  设置",
        fgcolor = SB.icon,
        bgcolor = SB.bg,
        font = string.format("%s, %d", "sans-serif", 11),
        expand = "HORIZONTAL",
        padding = string.format("%dx%d", T.space.md, T.space.sm),
        alignment = "ALEFT",
    }
    settings_btn:set_callback("action", function()
        self:open_settings()
    end)

    return iup.vbox{
        account_label,
        compose_btn,
        self._folder_tree,
        iup.fill{},
        bottom_sep,
        settings_btn,
        gap = T.space.sm,
        margin = string.format("%dx%d", T.space.sm, T.space.sm),
        bgcolor = SB.bg,
        size = string.format("%dx*", SW),
        expand = "VERTICAL",
    }
end

------------------------------------------------------------------------------
-- 邮件列表构建
------------------------------------------------------------------------------

function XiYuanGUIApp:_build_mail_list(iup, T)
    local C = T.color.content

    -- 搜索框
    local search_box = iup.text{
        value = "",
        font = string.format("%s, %d", "sans-serif", 12),
        size = string.format("*x%d", T.size.searchbox_height),
        expand = "HORIZONTAL",
        bgcolor = "235 235 237",
        fgcolor = C.text,
        padding = string.format("%dx%d", T.space.md, T.space.sm),
        tip = "搜索邮件... (Ctrl+K)",
        nc = 50,
    }
    search_box:set_callback("action", function(_, _, val)
        self:_on_search(val)
    end)

    -- 工具栏
    local toolbar = iup.hbox{
        iup.button{ title = "↻", size = "32x32", tip = "刷新" },
        iup.button{ title = "≡", size = "32x32", tip = "筛选" },
        iup.fill{},
        iup.button{ title = "▼", size = "32x32", tip = "排序" },
        gap = T.space.sm,
        alignment = "ACENTER",
    }

    -- 邮件列表
    self._email_list = iup.list{
        dropdown = "NO",
        visiblelines = "15",
        expand = "YES",
        bgcolor = C.bg,
        fgcolor = C.text,
        font = string.format("%s, %d", "sans-serif", 12),
        spacing = T.space.sm,
    }
    self._email_list:set_callback("action", function(_, text, item, state)
        if state == 1 then
            self:_on_mail_selected(item)
        end
    end)

    return iup.vbox{
        search_box,
        toolbar,
        iup.label{ title = "", bgcolor = C.separator, size = "*x1", expand = "HORIZONTAL" },
        self._email_list,
        gap = T.space.sm,
        margin = string.format("%dx%d", T.space.md, T.space.sm),
        bgcolor = C.bg,
        size = "360x*",
        expand = "VERTICAL",
    }
end

------------------------------------------------------------------------------
-- 阅读面板构建
------------------------------------------------------------------------------

function XiYuanGUIApp:_build_reading_pane(iup, T)
    local C = T.color.content

    -- 邮件头信息
    self._mail_subject = iup.label{
        title = "",
        fgcolor = C.text,
        font = string.format("%s, %s %d", "sans-serif", "Bold", 16),
        expand = "HORIZONTAL",
        padding = string.format("%dx%d", T.space.lg, T.space.md),
        alignment = "ALEFT",
    }

    -- 发件人头像 + 信息
    local from_header = iup.hbox{
        iup.label{ title = "●", fgcolor = T.color.purple.primary, font = "sans-serif, Bold 16", size = "40x40" },
        iup.vbox{
            iup.label{ title = "发件人姓名", fgcolor = C.text, font = "sans-serif, Bold 13", alignment = "ALEFT" },
            iup.label{ title = "发件人邮箱", fgcolor = C.secondary, font = "sans-serif, 11", alignment = "ALEFT" },
            gap = 2,
        },
        iup.fill{},
        iup.label{ title = "2026-05-06 14:30", fgcolor = C.secondary, font = "sans-serif, 11" },
        gap = T.space.md,
        margin = string.format("%dx%d", T.space.lg, T.space.sm),
    }

    -- 操作工具栏
    local actions = iup.hbox{
        iup.button{ title = "回复",   size = "60x30", bgcolor = T.color.purple.primary, fgcolor = "255 255 255" },
        iup.button{ title = "转发",   size = "60x30" },
        iup.button{ title = "删除",   size = "60x30" },
        iup.button{ title = "归档",   size = "60x30" },
        iup.fill{},
        iup.button{ title = "☆",     size = "30x30", tip = "星标" },
        iup.button{ title = "⋯",     size = "30x30", tip = "更多" },
        gap = T.space.sm,
        margin = string.format("%dx%d", T.space.lg, T.space.sm),
    }

    -- 分隔线
    local sep = iup.label{
        title = "",
        bgcolor = C.separator,
        size = "*x1",
        expand = "HORIZONTAL",
    }

    -- 邮件正文（文本控件，可滚动）
    self._mail_body = iup.text{
        multiline = "YES",
        readonly = "YES",
        expand = "YES",
        font = string.format("%s, %d", "sans-serif", 13),
        bgcolor = C.card,
        fgcolor = C.text,
        padding = string.format("%dx%d", T.space.lg, T.space.lg),
        value = "",
    }

    return iup.vbox{
        self._mail_subject,
        from_header,
        actions,
        sep,
        self._mail_body,
        gap = T.space.sm,
        margin = "0x0",
        bgcolor = C.card,
        expand = "YES",
    }
end

------------------------------------------------------------------------------
-- 右侧面板（日历/联系人快速访问）
------------------------------------------------------------------------------

function XiYuanGUIApp:_build_right_panel(iup, T)
    local SB = T.color.sidebar

    local calendar_btn = iup.button{
        title = "📅",
        size = "40x40",
        bgcolor = SB.bg,
        fgcolor = SB.fg,
        tip = "日历",
    }
    local contacts_btn = iup.button{
        title = "👤",
        size = "40x40",
        bgcolor = SB.bg,
        fgcolor = SB.fg,
        tip = "通讯录",
    }

    return iup.vbox{
        calendar_btn,
        contacts_btn,
        iup.fill{},
        gap = T.space.sm,
        margin = string.format("%dx%d", T.space.sm, T.space.sm),
        bgcolor = SB.bg,
        size = "48x*",
        expand = "VERTICAL",
    }
end

------------------------------------------------------------------------------
-- 自适应布局
------------------------------------------------------------------------------

function XiYuanGUIApp:_adapt_layout(width)
    local bp = self._tokens.breakpoint

    if width >= bp.desktop then
        -- 完整三栏：侧边栏 + 列表 + 阅读 + 右侧面板
        self:_set_mode("three_column")
    elseif width >= bp.tablet then
        -- 两栏：侧边栏 + 列表/阅读（收起右侧面板和阅读面板切换）
        self:_set_mode("two_column")
    else
        -- 单栏：仅列表或阅读
        self:_set_mode("single_column")
    end
end

function XiYuanGUIApp:_set_mode(mode)
    if self._layout_mode == mode then return end
    self._layout_mode = mode

    local side_visible = (mode ~= "single_column")
    local read_visible = (mode == "three_column")
    local right_visible = (mode == "three_column")

    if self._sidebar then
        self._sidebar.visible = side_visible and "YES" or "NO"
    end
    if self._reading_pane then
        self._reading_pane.visible = read_visible and "YES" or "NO"
    end
    if self._right_panel then
        self._right_panel.visible = right_visible and "YES" or "NO"
    end

    -- 邮件列表宽度适配
    if self._mail_list_panel then
        if mode == "single_column" then
            self._mail_list_panel.size = "*x*"
        elseif mode == "two_column" then
            self._mail_list_panel.size = "*x*"
        else
            self._mail_list_panel.size = "360x*"
        end
    end
end

------------------------------------------------------------------------------
-- 运行
------------------------------------------------------------------------------

function XiYuanGUIApp:run()
    if self._backend == "tui" and self._tui then
        return self._tui:run()
    end

    if not self._dialog then
        self:build()
    end

    self._running = true
    self:_populate_folders()
    self:_adapt_layout(self._width)
    self._dialog:showxy(iup.CENTER, iup.CENTER)
    self._iup.MainLoop()
    return true
end

function XiYuanGUIApp:stop()
    self._running = false
    if self._dialog then
        self._dialog:hide()
        self._iup.Close()
    end
    if self._tui then
        self._tui:stop()
    end
end

function XiYuanGUIApp:show_main_window()
    if self._dialog then
        self._dialog:show()
    end
end

------------------------------------------------------------------------------
-- 数据填充
------------------------------------------------------------------------------

function XiYuanGUIApp:_populate_folders()
    if not self._folder_tree then return end
    local items = self._folders or {
        "收件箱 (125)",
        "已发送",
        "草稿 (3)",
        "归档",
        "垃圾邮件",
        "",
        "工作",
        "个人",
        "旅行",
    }
    for i, item in ipairs(items) do
        self._folder_tree["appenditem"] = function()
            return tostring(item)
        end
    end
end

function XiYuanGUIApp:set_folders(folders)
    self._folders = folders
    self:_populate_folders()
end

function XiYuanGUIApp:set_emails(emails)
    self._emails = emails
    if not self._email_list then return end
    self._email_list["removeitem"] = "ALL"
    for _, mail in ipairs(emails) do
        local text = string.format("  %s    %s — %s",
            mail.unread and "●" or " ",
            mail.from or "",
            mail.subject or "")
        self._email_list["appenditem"] = function() return text end
    end
end

------------------------------------------------------------------------------
-- 操作
------------------------------------------------------------------------------

function XiYuanGUIApp:_on_folder_changed(folder)
    -- 触发文件夹切换
end

function XiYuanGUIApp:_on_mail_selected(index)
    local mail = self._emails[index]
    if not mail then return end
    self._current_mail = mail
    self:_show_mail_content(mail)
end

function XiYuanGUIApp:_show_mail_content(mail)
    if self._mail_subject then
        self._mail_subject.title = mail.subject or "(无主题)"
    end
    if self._mail_body then
        self._mail_body.value = mail.body or ""
    end
end

function XiYuanGUIApp:_on_search(query)
    -- 触发搜索
end

function XiYuanGUIApp:open_composer()
    -- 切换到撰写视图
end

function XiYuanGUIApp:open_settings()
    -- 切换到设置视图
end

------------------------------------------------------------------------------
-- 主题
------------------------------------------------------------------------------

function XiYuanGUIApp:apply_theme(theme_config)
    -- theme_config 是 XiYuanTheme 返回的主题数据
    self:_apply_colors(theme_config)
end

function XiYuanGUIApp:_apply_colors(t)
    if not self._iup_available then return end
    -- 遍历控件应用颜色...
end

------------------------------------------------------------------------------
-- 属性
------------------------------------------------------------------------------

function XiYuanGUIApp:get_backend()
    return self._backend or "tui"
end

function XiYuanGUIApp:is_tui_fallback()
    return self._backend == "tui"
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanGUIApp

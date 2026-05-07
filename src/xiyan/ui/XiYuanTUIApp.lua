--[[
XiYuanTUIApp.lua - XiYuan Mailbox 终端 UI 应用

汐源邮箱 - 潮汐之源，连接无限

基于 XiYuanTUI 框架的终端用户界面应用。
]]

local setmetatable = setmetatable

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

--- XiYuanTUIApp TUI 应用类
-- @type XiYuanTUIApp
local XiYuanTUIApp = {}
XiYuanTUIApp.__index = XiYuanTUIApp

------------------------------------------------------------------------------
-- XiYuanTUIApp 方法
------------------------------------------------------------------------------

--- 创建 TUI 应用实例
-- @tparam table options 配置选项
-- @treturn XiYuanTUIApp 应用实例
function XiYuanTUIApp.new(options)
    local self = setmetatable({}, XiYuanTUIApp)
    self._options = options or {}
    self._app = nil       -- XiYuanApp 引用
    self._running = false
    self._screen = nil    -- XiYuanTUI 实例
    self._current_view = "mailbox"
    return self
end

--- 初始化 TUI 应用
-- @treturn boolean 成功返回 true
function XiYuanTUIApp:init(options)
    options = options or {}
    self._app = options.app

    -- 加载 XiYuanTUI 核心
    local ok, TUI = pcall(require, "xiyan.ui.XiYuanTUI")
    if not ok then
        return false, "TUI 框架加载失败: " .. tostring(TUI)
    end

    self._screen = TUI.new()
    self._screen:init(self._app)

    -- 加载并初始化侧边栏/邮件列表组件
    local gui_ok, GUI = pcall(require, "xiyan.ui.gui.XiYuanGUI")
    if gui_ok and GUI.new then
        self._gui = GUI.new()
    end

    return true
end

--- 运行 TUI 主循环
-- @treturn boolean 成功返回 true
function XiYuanTUIApp:run()
    if self._running then
        return false, "TUI 已在运行"
    end

    self._running = true

    if self._screen then
        self._screen:clear()
        self._screen:render_view(self._current_view)

        -- 进入主循环
        self._screen:run()
    end
    return true
end

--- 停止 TUI 应用
function XiYuanTUIApp:stop()
    self._running = false
    if self._screen then
        self._screen:stop()
    end
end

--- 切换视图
-- @tparam string view_name 视图名称
function XiYuanTUIApp:switch_view(view_name)
    self._current_view = view_name
    if self._screen then
        self._screen:switch_view(view_name)
    end
end

--- 切换视图（带参数）
-- @tparam string view_name 视图名称
-- @tparam table params 视图参数
function XiYuanTUIApp:switch_view_with_params(view_name, params)
    self._current_view = view_name
    self._view_params = params
    if self._screen then
        self._screen:switch_view(view_name, params)
    end
end

--- 打开邮件阅读视图
-- @tparam table mail 邮件数据
function XiYuanTUIApp:open_mail(mail)
    self:switch_view_with_params("mail_view", { mail = mail })
end

--- 打开撰写视图
-- @tparam string mode "compose" / "reply" / "forward"
-- @tparam table options 初始数据
function XiYuanTUIApp:open_composer(mode, options)
    options = options or {}
    options.mode = mode or "compose"
    self:switch_view_with_params("compose", options)
end

--- 打开设置
function XiYuanTUIApp:open_settings()
    self:switch_view("settings")
end

--- 打开搜索
-- @tparam string query 搜索关键词
function XiYuanTUIApp:open_search(query)
    self:switch_view_with_params("search", { query = query or "" })
end

--- 打开通讯录
function XiYuanTUIApp:open_contacts()
    self:switch_view("contacts")
end

--- 打开规则管理
function XiYuanTUIApp:open_rules()
    self:switch_view("rules")
end

--- 渲染当前视图
function XiYuanTUIApp:render()
    if self._screen then
        self._screen:render_view(self._current_view)
    end
end

--- 获取 TUI 屏幕实例
-- @treturn XiYuanTUI TUI 实例
function XiYuanTUIApp:get_screen()
    return self._screen
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanTUIApp

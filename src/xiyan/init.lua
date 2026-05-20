--[[
XiYuanInit.lua - XiYuan Mailbox Main Entry

V3.4.0 "Coral"
The resilience of coral, connecting infinitely

@author XiYuan Team
@version 3.4.0
]]

--
-- XiYuanInit.lua
--
-- The MIT License (MIT)
--
-- Copyright (c) 2024-2026 XiYuan Mailbox Project
--

------------------------------------------------------------------------------
-- io.popen 安全包装（部分平台编译时未启用 popen 支持）
------------------------------------------------------------------------------

-- io.popen 在某些平台编译时未启用，提供一个安全回退
if io.popen then
    local _original_popen = io.popen
    io.popen = function(cmd, mode)
        local ok, result = pcall(_original_popen, cmd, mode)
        if ok and result then
            return result
        end
        return nil
    end
end

-- table.create polyfill（部分 Lua 5.4 构建未包含此函数）
if not table.create then
    table.create = function(narr, nrec)
        local t = {}
        if narr and narr > 0 then
            for i = 1, narr do
                t[i] = nrec or 0
            end
        end
        return t
    end
end

--- XiYuan Mailbox Main Entry Module
-- @module xiyan.init
-- @release 3.4.0 "Coral"
-- @description XiYuan Mailbox main entry, manages application lifecycle

local setmetatable = setmetatable
local pairs = pairs
local type = type
local pcall = pcall
local error = error
local ipairs = ipairs

--[[
-- XiYuanApp - 应用主类
--
-- @type XiYuanApp
]]

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- App metadata
local APP_NAME = "XiYuan Mailbox"
local APP_VERSION = "3.4.0"
local APP_CODE = "Coral"

-- 运行时标识：Rust 宿主机 + Lua 5.5 逻辑层
local APP_RUNTIME = "Rust"

--- 运行模式
local MODE = {
    GUI = "gui",           -- 原生桌面界面
    TUI = "tui",           -- 终端界面
    CLI = "cli",            -- 命令行模式
}

------------------------------------------------------------------------------
-- 错误定义
------------------------------------------------------------------------------

--- 错误码表
local ERRORS = {
    E_INIT_FAILED     = "初始化失败",
    E_MODULE_NOT_FOUND = "模块未找到",
    E_INVALID_MODE    = "无效的运行模式",
    E_CONFIG_ERROR    = "配置错误",
    E_PLATFORM_ERROR  = "平台相关错误",
}

------------------------------------------------------------------------------
-- 模块加载器
------------------------------------------------------------------------------

--- 加载核心模块
-- @local
-- @tparam string name 模块名称
-- @treturn[1] table 模块实例
-- @treturn[2] nil 加载失败
-- @treturn[2] string 错误信息
local function load_core_module(name)
    local ok, result = pcall(require, "xiyan.core." .. name)
    if ok then
        return result
    else
        return nil, result
    end
end

--- 加载协议模块
-- @local
-- @tparam string name 模块名称
-- @treturn[1] table 模块实例
-- @treturn[2] nil 加载失败
-- @treturn[2] string 错误信息
local function load_protocol_module(name)
    local ok, result = pcall(require, "xiyan.protocol." .. name)
    if ok then
        return result
    else
        return nil, result
    end
end

--- 加载服务模块
-- @local
-- @tparam string name 模块名称
-- @treturn[1] table 模块实例
-- @treturn[2] nil 加载失败
-- @treturn[2] string 错误信息
local function load_service_module(name)
    local ok, result = pcall(require, "xiyan.service." .. name)
    if ok then
        return result
    else
        return nil, result
    end
end

------------------------------------------------------------------------------
-- XiYuanApp 类定义
------------------------------------------------------------------------------

--- XiYuanApp 类
-- @type XiYuanApp
local XiYuanApp = {}
XiYuanApp.__index = XiYuanApp

--- 创建一个新的应用实例
-- @function new
-- @treturn XiYuanApp 应用实例
function XiYuanApp.new(options)
    local self = setmetatable({}, XiYuanApp)

    -- 基础属性
    self._name = APP_NAME
    self._version = APP_VERSION
    self._codename = APP_CODE
    self._running = false
    self._mode = MODE.TUI
    self._debug = false
    self._verbose = false

    -- GC 实例（由主入口注入，Lua 5.5 增量 GC 策略）
    self._gc = options and options.gc

    -- 核心模块
    self._modules = {}
    self._config = nil
    self._log = nil
    self._event_bus = nil

    -- 子系统
    self._protocols = {}
    self._services = {}
    self._ui = nil

    return self
end

--- 初始化应用
-- @function init
-- @tparam[opt] table options 初始化选项
-- @treturn boolean 成功返回 true
-- @treturn[opt] string 失败返回错误信息
function XiYuanApp:init(options)
    options = options or {}

    -- 设置运行模式
    self._mode = options.mode or MODE.TUI
    self._debug = options.debug or false
    self._verbose = options.verbose or false

    -- 初始化日志系统
    local log_module, err = load_core_module("XiYuanLog")
    if not log_module then
        return false, "加载日志模块失败: " .. tostring(err)
    end

    local log_level = self._debug and log_module.LEVEL.DEBUG or log_module.LEVEL.INFO
    self._log = log_module.new({
        level = log_level,
        file = "logs/xiyuan.log",
    })

    self._log:info("=" .. string.rep("=", 50))
    self._log:info(string.format("%s V%s (%s)", APP_NAME, APP_VERSION, APP_CODE))
    self._log:info("汐源邮箱 - 潮汐之源，连接无限")
    self._log:info("=" .. string.rep("=", 50))

    -- 初始化配置系统
    local config_module, err = load_core_module("XiYuanConfig")
    if not config_module then
        self._log:fatal("加载配置模块失败: " .. tostring(err))
        return false, "加载配置模块失败: " .. tostring(err)
    end

    self._config = config_module.new()
    local config_path = options.config_file or "config/default.toml"
    self._config:load(config_path)
    self._log:info("配置系统已初始化")

    -- 初始化事件总线
    local event_module, err = load_core_module("XiYuanEventBus")
    if not event_module then
        self._log:fatal("加载事件模块失败: " .. tostring(err))
        return false, "加载事件模块失败: " .. tostring(err)
    end

    self._event_bus = event_module.new()
    self._log:info("事件总线已初始化")

    -- 初始化工具模块
    local utils_module, err = load_core_module("XiYuanUtils")
    if not utils_module then
        self._log:fatal("加载工具模块失败: " .. tostring(err))
        return false, "加载工具模块失败: " .. tostring(err)
    end
    self._modules.utils = utils_module
    self._log:info("工具模块已加载")

    -- 初始化错误处理模块
    local error_module, err = load_core_module("XiYuanError")
    if not error_module then
        self._log:fatal("加载错误模块失败: " .. tostring(err))
        return false, "加载错误模块失败: " .. tostring(err)
    end
    self._modules.error = error_module
    self._log:info("错误处理模块已加载")

    -- 加载协议模块
    self._log:info("正在加载协议模块...")

    local imap_module = load_protocol_module("XiYuanIMAP")
    if imap_module then
        self._protocols.imap = imap_module
        self._log:info("IMAP 协议模块已加载")
    else
        self._log:warn("IMAP 协议模块加载失败")
    end

    local smtp_module = load_protocol_module("XiYuanSMTP")
    if smtp_module then
        self._protocols.smtp = smtp_module
        self._log:info("SMTP 协议模块已加载")
    else
        self._log:warn("SMTP 协议模块加载失败")
    end

    -- 加载服务模块
    self._log:info("正在加载服务模块...")

    local account_service = load_service_module("XiYuanAccount")
    if account_service then
        self._services.account = account_service
        self._log:info("账户服务已加载")
    else
        self._log:warn("账户服务加载失败")
    end

    local mail_service = load_service_module("XiYuanMail")
    if mail_service then
        self._services.mail = mail_service
        self._log:info("邮件服务已加载")
    else
        self._log:warn("邮件服务加载失败")
    end

    -- 初始化活跃账户（从配置读取，序列化为 JSON 存入 Rust 全局 → 所有 VM 可见）
    if account_service then
        local account_config = self._config:get("account")
        local acct = nil
        local ok = false

        if account_config and account_config.email then
            ok, acct = pcall(account_service.new, account_config)
            if ok and acct then
                self._services.active_account = acct
                self._log:info(string.format("活跃账户: %s (%s)",
                    account_config.email, account_config.provider or "unknown"))
            end
        else
            ok, acct = pcall(account_service.new, {
                name = "未配置",
                email = "",
                provider = "none",
            })
            if ok and acct then
                self._log:info("活跃账户: 待配置（ext_mail.lua 已就绪）")
            end
        end

        -- 将账户状态同步到 Rust 全局 (V3.5.0: 解决 VM 状态分裂)
        if ok and acct then
            local json_ok, json_str = pcall(function()
                return require("ext.bindings.json"):stringify({
                    email = acct.email or "",
                    provider = acct.provider or "",
                    name = acct.name or "",
                })
            end)
            if json_ok and json_str and ext and ext.set_active_account then
                ext.set_active_account(json_str)
                _G._XIYUAN_ACTIVE_ACCOUNT = json_str  -- 当前 VM 也设置
            end
        end
    end

    -- 模块加载阶段结束，触发 GC 清理临时对象
    if self._gc then
        self._gc:collect()
        self._log:info(string.format("GC 初始化完成: %.1f MB", self._gc:memory_mb()))
    end

    self._log:info("应用初始化完成")
    return true
end

--- 启动应用
-- @function run
-- @treturn boolean 成功返回 true
-- @treturn[opt] string 失败返回错误信息
function XiYuanApp:run()
    if self._running then
        return false, "应用已在运行"
    end

    self._log:info("正在启动应用...")

    -- 启动前做一次增量 GC 步进，确保干净的内存起点
    if self._gc then self._gc:idle_step() end

    -- 发送启动事件
    self._event_bus:emit("app:before_start", self)

    -- 根据模式启动界面
    local mode_name = {
        [MODE.GUI] = "GUI 界面",
        [MODE.TUI] = "TUI 界面",
        [MODE.CLI] = "CLI 模式",
    }

    self._log:info("启动模式: " .. (mode_name[self._mode] or "未知"))
    self._running = true

    -- 启动对应 UI
    if self._mode == MODE.GUI then
        local ok, gui = pcall(require, "xiyan.ui.XiYuanGUIApp")
        if not ok then
            self._log:fatal("GUI 模块加载失败: " .. tostring(gui))
            self._running = false
            return false, "GUI 模块加载失败: " .. tostring(gui)
        end
        self._ui = gui.new()
        self._ui:init({ app = self })
        self._ui:run()
    elseif self._mode == MODE.TUI then
        local ok, tui = pcall(require, "xiyan.ui.XiYuanTUIApp")
        if not ok then
            self._log:fatal("TUI 模块加载失败: " .. tostring(tui))
            self._running = false
            return false, "TUI 模块加载失败: " .. tostring(tui)
        end
        self._ui = tui.new()
        self._ui:init({ app = self })
        self._ui:run()
    elseif self._mode == MODE.CLI then
        local ok, cli_mod = pcall(require, "xiyan.ui.cli.XiYuanCLI")
        if not ok then
            self._log:fatal("CLI 模块加载失败: " .. tostring(cli_mod))
            self._running = false
            return false, "CLI 模块加载失败: " .. tostring(cli_mod)
        end
        self._ui = cli_mod.new({
            program_name = "XiYuan CLI",
            version = APP_VERSION,
            include_builtins = true,
            app = self,
        })
        self._ui:init()
    end

    -- 发送启动完成事件
    self._event_bus:emit("app:started", self)

    self._log:info("应用已启动")
    return true
end

--- 停止应用
-- @function stop
-- @treturn boolean 成功返回 true
function XiYuanApp:stop()
    if not self._running then
        return false
    end

    self._log:info("正在停止应用...")

    -- 发送停止事件
    self._event_bus:emit("app:before_stop", self)

    -- 清理资源
    self._running = false

    -- 停止前执行一次完整 GC 收集
    if self._gc then
        self._gc:collect()
        self._log:info(string.format("GC 最终收集完成: %.1f MB", self._gc:memory_mb()))
    end

    -- 发送停止完成事件
    self._event_bus:emit("app:stopped", self)

    self._log:info("应用已停止")
    return true
end

--- 获取应用信息
-- @function info
-- @treturn table 应用信息
function XiYuanApp:info()
    return {
        name = self._name,
        version = self._version,
        codename = self._codename,
        mode = self._mode,
        running = self._running,
    }
end

--- 获取日志实例
-- @function get_log
-- @treturn table 日志实例
function XiYuanApp:get_log()
    return self._log
end

--- 获取配置实例
-- @function get_config
-- @treturn table 配置实例
function XiYuanApp:get_config()
    return self._config
end

--- 获取事件总线
-- @function get_event_bus
-- @treturn table 事件总线
function XiYuanApp:get_event_bus()
    return self._event_bus
end

--- 获取 GC 实例（Lua 5.5 增量 GC 策略）
-- @function get_gc
-- @treturn XiYuanGC GC 管理实例
function XiYuanApp:get_gc()
    return self._gc
end

--- 获取服务
-- @function get_service
-- @tparam string name 服务名称
-- @treturn[1] table 服务实例
-- @treturn[2] nil 服务不存在
function XiYuanApp:get_service(name)
    return self._services[name]
end

--- 获取协议
-- @function get_protocol
-- @tparam string name 协议名称
-- @treturn[1] table 协议实例
-- @treturn[2] nil 协议不存在
function XiYuanApp:get_protocol(name)
    return self._protocols[name]
end

------------------------------------------------------------------------------
-- 全局入口点
------------------------------------------------------------------------------

--- 主入口点
-- @function main
-- @tparam[opt] table args 命令行参数
local function main(args)
    -- 解析命令行参数
    local options = {
        mode = MODE.TUI,
    }

    for i, arg in ipairs(args or {}) do
        if arg == "--gui" then
            options.mode = MODE.GUI
        elseif arg == "--tui" then
            options.mode = MODE.TUI
        elseif arg == "--cli" then
            options.mode = MODE.CLI
        elseif arg == "--debug" then
            options.debug = true
        elseif arg == "--verbose" then
            options.verbose = true
        elseif arg == "--version" or arg == "-v" then
            print(string.format("%s V%s (%s)", APP_NAME, APP_VERSION, APP_CODE))
            return 0
        elseif arg:match("^%-%-config=") then
            options.config_file = arg:match("^%-%-config=(.+)")
        elseif arg == "--help" or arg == "-h" then
            print("用法: xiyan [选项]")
            print("选项:")
            print("  --gui           启动 GUI 界面")
            print("  --tui           启动 TUI 界面 (默认)")
            print("  --cli           启动 CLI 模式")
            print("  --debug         启用调试模式")
            print("  --verbose       启用详细输出")
            print("  --config=<file> 指定配置文件")
            print("  --version, -v   显示版本信息")
            print("  --help, -h      显示帮助信息")
            return 0
        end
    end

    -- 创建并初始化应用
    local app = XiYuanApp.new()

    local ok, err = app:init(options)
    if not ok then
        print("错误: " .. tostring(err))
        return 1
    end

    -- 启动应用
    ok, err = app:run()
    if not ok then
        print("错误: " .. tostring(err))
        return 1
    end

    return 0
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

--- XiYuanApp 类
-- @table XiYuanApp
local M = {
    -- 常量
    MODE = MODE,
    APP_NAME = APP_NAME,
    APP_VERSION = APP_VERSION,
    APP_CODE = APP_CODE,
    ERRORS = ERRORS,

    -- 函数
    new = XiYuanApp.new,
    main = main,

    -- 创建应用
    create_app = XiYuanApp.new,
}

return M

--[[
  xiyuan/init.lua - 汐源核心模块入口

  主入口文件，统一导出所有核心模块
]]

-- 设置模块搜索路径
-- 支持 src.xxx.yyy 格式（如 src.xiyuan.xiyuan_config）
-- 也支持裸名称格式（如 xiyuan_config.loader、xiyuan.xiyuan_utils）
local function setup_path()
    -- 始终基于当前工作目录（运行 lua src/init.lua 时 CWD 是项目根）
    local root = "./"
    -- src 本身 → 解析 src.xxx.yyy 和 xiyuan.xxx.yyy 等前缀
    package.path = package.path
        .. ";" .. root .. "?.lua"
        .. ";" .. root .. "?/init.lua"
        .. ";" .. root .. "src/?.lua"
        .. ";" .. root .. "src/?/init.lua"
    -- 各子目录 → 解析裸名称如 xiyuan_config.loader、xiyuan_tui.color
    local dirs = {
        "src/xiyuan",
        "src/protocol", "src/protocol/connection",
        "src/service",
        "src/storage",
        "src/tui", "src/tui/xiyuan_tui",
        "src/tui/desktop", "src/tui/desktop/xiyuan_desktop",
        "src/ui",
    }
    for _, d in ipairs(dirs) do
        package.path = package.path
            .. ";" .. root .. d .. "/?.lua"
            .. ";" .. root .. d .. "/?/init.lua"
    end
end
setup_path()

local Xiyuan = {}

-- 版本信息
Xiyuan.VERSION = "2.0.0"
Xiyuan.BUILD = "alpha"
Xiyuan.API_VERSION = 2

-- 核心模块
Xiyuan.Config = require("src.xiyuan.xiyuan_config")
Xiyuan.Logger = require("src.xiyuan.xiyuan_logger")
Xiyuan.Event = require("src.xiyuan.xiyuan_event")
Xiyuan.Cache = require("src.xiyuan.xiyuan_cache")

-- 工具模块
Xiyuan.Utils = require("src.xiyuan.xiyuan_utils")
Xiyuan.Validator = require("src.xiyuan.xiyuan_validator")

-- 存储模块
Xiyuan.Storage = require("src.storage")

-- 协议模块
Xiyuan.SMTP = require("src.protocol.xiyuan_smtp")
Xiyuan.POP3 = require("src.protocol.xiyuan_pop3")
Xiyuan.IMAP = require("src.protocol.xiyuan_imap")
local sieve_ok, sieve_mod = pcall(require, "src.protocol.xiyuan_sieve")
Xiyuan.Sieve = sieve_ok and sieve_mod or nil

-- 业务服务模块
Xiyuan.Account = require("src.service.xiyuan_account")
Xiyuan.Mailbox = require("src.service.xiyuan_mailbox")
local message_ok, message_mod = pcall(require, "src.service.xiyuan_message")
Xiyuan.Message = message_ok and message_mod or nil
Xiyuan.Contact = require("src.service.xiyuan_contact")
Xiyuan.Search = require("src.service.xiyuan_search")
Xiyuan.Signature = require("src.service.xiyuan_signature")
Xiyuan.Attachment = require("src.service.xiyuan_attachment")
Xiyuan.Archive = require("src.service.xiyuan_mailbox.archive")

-- UI 模块
Xiyuan.Markdown = require("src.ui.xiyuan_markdown")
Xiyuan.TUI = require("src.tui.xiyuan_tui.tui")
Xiyuan.Desktop = require("src.tui.desktop.xiyuan_desktop.application")

-- 创建汐源应用实例
function Xiyuan.new(config)
    config = config or {}

    local app = {
        config = config,
        running = false,
        modules = {},
    }

    -- 初始化配置（load 返回数据表，模块自身提供 get/set 方法）
    local cfg_data = Xiyuan.Config.load(config.config_file)
    app.cfg = cfg_data or {}

    -- 初始化日志
    app.logger = Xiyuan.Logger.new({
        level = config.debug and "debug" or "info",
        file = Xiyuan.Config:get("log.file"),
    })

    -- 初始化存储
    app.storage = Xiyuan.Storage.create_manager({
        data_dir = Xiyuan.Config:get("storage.data_dir") or "./data",
    })

    -- 初始化事件总线
    app.events = Xiyuan.Event.new()

    -- 注册核心事件处理器
    if app.events and app.logger then
        app.events:on("error", function(err)
            app.logger:error("Application error: " .. tostring(err))
        end)
    end

    return app
end

-- 启动汐源
function Xiyuan.start(config)
    config = config or {}
    local app = Xiyuan.new(config)

    -- 启动日志
    if app.logger then
        app.logger:info("Starting XiYuan Mailbox v" .. Xiyuan.VERSION)
    end
    if app.events then
        app.events:emit("start", app)
    end

    -- 根据 UI 类型启动
    local ui_type = config.ui or Xiyuan.Config:get("ui.type") or "headless"

    if ui_type == "gui" then
        if Xiyuan.Desktop then
            app.ui = Xiyuan.Desktop.new({
                name = "XiYuan Mailbox",
                version = Xiyuan.VERSION,
            })
            if app.ui then
                app.ui:run()
            end
        end
    elseif ui_type == "tui" then
        if Xiyuan.TUI then
            app.ui = Xiyuan.TUI.new({
                on_init = function(tui)
                    if app.logger then app.logger:info("TUI initialized") end
                end,
                on_shutdown = function(tui)
                    if app.logger then app.logger:info("TUI shutdown") end
                end,
            })
            if app.ui then
                pcall(function() app.ui:run() end)
            end
        end
    else
        -- headless 模式：打印状态后直接退出
        print("========================================")
        print(string.format("  XiYuan Mailbox v%s", Xiyuan.VERSION))
        print("  Build: " .. Xiyuan.BUILD)
        print("  API Version: " .. Xiyuan.API_VERSION)
        print("========================================")
        print()
        print("核心模块 / Core Modules:")
        print("  Config     : " .. (Xiyuan.Config and "OK" or "FAIL"))
        print("  Logger     : " .. (Xiyuan.Logger and "OK" or "FAIL"))
        print("  Event      : " .. (Xiyuan.Event and "OK" or "FAIL"))
        print("  Storage    : " .. (Xiyuan.Storage and "OK" or "FAIL"))
        print()
        print("协议模块 / Protocol Modules:")
        print("  IMAP       : " .. (Xiyuan.IMAP and "OK" or "FAIL"))
        print("  SMTP       : " .. (Xiyuan.SMTP and "OK" or "FAIL"))
        print("  POP3       : " .. (Xiyuan.POP3 and "OK" or "FAIL"))
        print()
        print("业务模块 / Service Modules:")
        print("  Account    : " .. (Xiyuan.Account and "OK" or "FAIL"))
        print("  Mailbox    : " .. (Xiyuan.Mailbox and "OK" or "FAIL"))
        print("  Contact    : " .. (Xiyuan.Contact and "OK" or "FAIL"))
        print("  Search     : " .. (Xiyuan.Search and "OK" or "FAIL"))
        print()
        print("UI 模块 / UI Modules:")
        print("  TUI        : " .. (Xiyuan.TUI and "OK" or "FAIL"))
        print("  Desktop    : " .. (Xiyuan.Desktop and "OK" or "FAIL"))
        print("  Markdown   : " .. (Xiyuan.Markdown and "OK" or "FAIL"))
        print()
        print(string.format("共加载 %d 个核心模块", app.modules and #app.modules or 0))
        print("========================================")
        print("汐源邮箱启动成功！")
    end

    -- 清理
    if app.events then app.events:emit("stop", app) end
    if app.logger then app.logger:info("XiYuan Mailbox stopped") end

    return app
end

-- 导出工具函数
function Xiyuan.escape(str)
    return Xiyuan.Utils.escape_string(str)
end

function Xiyuan.unescape(str)
    return Xiyuan.Utils.unescape_string(str)
end

function Xiyuan.validate_email(email)
    return Xiyuan.Validator.validate_email(email)
end

function Xiyuan.format_date(time)
    return Xiyuan.Utils.format_date(time)
end

-- 如果直接运行此文件（而非 require），自动启动
if ... == nil then
    Xiyuan.start({})
end

return Xiyuan

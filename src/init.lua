--[[
  xiyuan/init.lua - 汐源核心模块入口

  主入口文件，统一导出所有核心模块
]]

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
Xiyuan.Storage = require("src.storage.xiyuan_storage")

-- 协议模块
Xiyuan.SMTP = require("src.protocol.xiyuan_smtp")
Xiyuan.POP3 = require("src.protocol.xiyuan_pop3")
Xiyuan.IMAP = require("src.protocol.xiyuan_imap")
Xiyuan.Sieve = require("src.protocol.xiyuan_sieve")

-- 业务服务模块
Xiyuan.Account = require("src.service.xiyuan_account")
Xiyuan.Mailbox = require("src.service.xiyuan_mailbox")
Xiyuan.Message = require("src.service.xiyuan_message")
Xiyuan.Contact = require("src.service.xiyuan_contact")
Xiyuan.Search = require("src.service.xiyuan_search")
Xiyuan.Signature = require("src.service.xiyuan_signature")
Xiyuan.Attachment = require("src.service.xiyuan_attachment")
Xiyuan.Archive = require("src.service.xiyuan_mailbox.archive")

-- UI 模块
Xiyuan.Markdown = require("src.ui.xiyuan_markdown")
Xiyuan.TUI = require("src.tui.xiyuan_tui.tui")
Xiyuan.Desktop = require("src.desktop.xiyuan_desktop.application")

-- 创建汐源应用实例
function Xiyuan.new(config)
    config = config or {}

    local app = {
        config = config,
        running = false,
        modules = {},
    }

    -- 初始化配置
    app.config = Xiyuan.Config.load(config.config_file)

    -- 初始化日志
    app.logger = Xiyuan.Logger.new({
        level = config.debug and "debug" or "info",
        file = app.config:get("log.file"),
    })

    -- 初始化存储
    app.storage = Xiyuan.Storage.new({
        data_dir = app.config:get("storage.data_dir") or "~/.xiyuan/data",
    })

    -- 初始化事件总线
    app.events = Xiyuan.Event.new()

    -- 注册核心事件处理器
    app.events:on("error", function(err)
        app.logger:error("Application error: " .. tostring(err))
    end)

    return app
end

-- 启动汐源
function Xiyuan.start(config)
    local app = Xiyuan.new(config)

    -- 启动日志
    app.logger:info("Starting XiYuan Mailbox v" .. Xiyuan.VERSION)
    app.events:emit("start", app)

    -- 根据 UI 类型启动
    local ui_type = config.ui or app.config:get("ui.type") or "tui"

    if ui_type == "gui" then
        app.ui = Xiyuan.Desktop.new({
            name = "XiYuan Mailbox",
            version = Xiyuan.VERSION,
        })
    else
        app.ui = Xiyuan.TUI.new({
            on_init = function(tui)
                app.logger:info("TUI initialized")
            end,
            on_shutdown = function(tui)
                app.logger:info("TUI shutdown")
            end,
        })
    end

    -- 运行 UI
    app.ui:run()

    -- 清理
    app.events:emit("stop", app)
    app.logger:info("XiYuan Mailbox stopped")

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

return Xiyuan

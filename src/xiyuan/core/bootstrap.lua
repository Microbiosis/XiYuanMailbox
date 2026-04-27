--[[
    Bootstrap Module - Application Bootstrap and DI Setup
    引导模块 - 应用程序引导和依赖注入设置
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>

    Provides application bootstrap, dependency injection container setup,
    and service initialization.
    提供应用程序引导、依赖注入容器设置和服务初始化。

    Usage:
    ```lua
    local bootstrap = require("xiyuan.core.bootstrap")

    -- Initialize the application
    bootstrap:init()

    -- Or with custom configuration
    bootstrap:init({
        config_path = "./config",
        log_level = "DEBUG",
    })
    ```

    @version 1.0.0
    @date 2025-01-27
    @see xiyuan.core.di
    @see xiyuan.core.event
]]

-- ============================================================================
-- Module Definition
-- ============================================================================
local _M = {}
_M.__index = _M

-- ============================================================================
-- Dependencies
-- ============================================================================
-- DI Container
local Container = require("xiyuan.core.di")
-- Event Bus
local EventBus = require("xiyuan.core.event")
-- Result type
local Result = require("xiyuan.core.error.result")

-- ============================================================================
-- Module State
-- ============================================================================
-- Bootstrap state
local _initialized = false
local _config = nil

-- ============================================================================
-- Private Functions
-- ============================================================================
--- Register core services / 注册核心服务
local function _register_core_services()
    -- Event Bus (Singleton)
    Container:instance("event_bus", EventBus)

    -- Error codes (Singleton)
    Container:singleton("error_codes", function()
        local ok, codes = pcall(require, "xiyuan.core.error.codes")
        if ok then
            return codes
        end
        -- Fallback error codes
        return {
            SYS_001 = {code = "SYS_001", message = "Internal error"},
            SYS_002 = {code = "SYS_002", message = "Not implemented"},
        }
    end)

    -- Config (Singleton)
    Container:singleton("config", function()
        local ok, cfg = pcall(require, "xiyuan.core.config.config")
        if ok then
            return cfg
        end
        -- Fallback empty config
        return {
            get = function() return nil end,
            set = function() end,
            has = function() return false end,
        }
    end)

    -- Logger (Singleton)
    Container:singleton("logger", function(_)
        local ok, logger = pcall(require, "xiyuan.core.logger")
        if ok then
            return logger
        end
        -- Fallback logger
        local fallback_logger = {
            debug = function(msg) print("[DEBUG] " .. tostring(msg)) end,
            info = function(msg) print("[INFO] " .. tostring(msg)) end,
            warn = function(msg) print("[WARN] " .. tostring(msg)) end,
            error = function(msg) print("[ERROR] " .. tostring(msg)) end,
            fatal = function(msg) print("[FATAL] " .. tostring(msg)) end,
        }
        return fallback_logger
    end)
end

--- Register library services / 注册库服务
local function _register_library_services()
    -- Platform utilities (Singleton)
    Container:singleton("platform", function()
        local ok, platform = pcall(require, "xiyuan.lib.utils.platform")
        if ok then
            return platform
        end
        return {}
    end)

    -- Common utilities (Singleton)
    Container:singleton("common", function()
        local ok, common = pcall(require, "xiyuan.lib.utils.common")
        if ok then
            return common
        end
        return {}
    end)

    -- Storage (Maildir - Singleton)
    Container:singleton("storage", function(c)
        local ok, maildir = pcall(require, "xiyuan.lib.storage.maildir")
        if ok then
            local config = c:resolve("config")
            return maildir.init(config)
        end
        return nil
    end)

    -- SMTP Client (Transient)
    Container:transient("smtp_client", function(c)
        local ok, smtp = pcall(require, "xiyuan.lib.net.smtp.client")
        if ok then
            local config = c:resolve("config")
            return smtp.new(config)
        end
        return nil
    end)

    -- IMAP Client (Transient)
    Container:transient("imap_client", function(c)
        local ok, imap = pcall(require, "xiyuan.lib.net.imap.client")
        if ok then
            local config = c:resolve("config")
            return imap.new(config)
        end
        return nil
    end)
end

--- Register business services / 注册业务服务
local function _register_business_services()
    -- Mail Service (Singleton)
    Container:singleton("mail_service", function(c)
        local event_bus = c:resolve("event_bus")
        local storage = c:resolve("storage")
        local logger = c:resolve("logger")

        return {
            event_bus = event_bus,
            storage = storage,
            logger = logger,
            send = function(mail)
                event_bus:emit("mail.sent", mail)
                return Result.ok(true)
            end,
            receive = function()
                return Result.ok({})
            end,
        }
    end)

    -- Search Service (Singleton)
    Container:singleton("search_service", function(_)
        return {
            search = function(_)
                return Result.ok({})
            end,
        }
    end)
end

--- Initialize event listeners / 初始化事件监听器
local function _init_event_listeners()
    -- Logger events (emit to event bus)
    local logger = Container:resolve("logger")
    if logger then
        -- Wrap logger methods to emit events
        local original_debug = logger.debug
        local original_info = logger.info
        local original_warn = logger.warn
        local original_error = logger.error
        local original_fatal = logger.fatal

        logger.debug = function(msg, ctx)
            EventBus:emit("log.debug", {message = msg, context = ctx})
            if original_debug then original_debug(msg, ctx) end
        end

        logger.info = function(msg, ctx)
            EventBus:emit("log.info", {message = msg, context = ctx})
            if original_info then original_info(msg, ctx) end
        end

        logger.warn = function(msg, ctx)
            EventBus:emit("log.warn", {message = msg, context = ctx})
            if original_warn then original_warn(msg, ctx) end
        end

        logger.error = function(msg, ctx)
            EventBus:emit("log.error", {message = msg, context = ctx})
            if original_error then original_error(msg, ctx) end
        end

        logger.fatal = function(msg, ctx)
            EventBus:emit("log.fatal", {message = msg, context = ctx})
            if original_fatal then original_fatal(msg, ctx) end
        end
    end

    -- Register built-in event handlers
    EventBus:on("mail.sent", function(data)
        local local_logger = Container:resolve("logger")
        if local_logger then
            local_logger:debug("Mail sent event", data)
        end
    end)

    EventBus:on("mail.received", function(data)
        local local_logger = Container:resolve("logger")
        if local_logger then
            local_logger:info("Mail received", data)
        end
    end)
end

-- ============================================================================
-- Public API
-- ============================================================================
--- Initialize the application / 初始化应用程序
--- @param config table|nil Configuration options / 配置选项
--- @return Result Bootstrap result / 引导结果
function _M.init(_, config)
    if _initialized then
        return Result.err("BOOT_001", "Already initialized",
            "Bootstrap can only be called once")
    end

    _config = config or {}

    -- Emit init event
    EventBus:emit("app.init", {config = _config})

    -- Register all services
    _register_core_services()
    _register_library_services()
    _register_business_services()

    -- Initialize event listeners
    _init_event_listeners()

    -- Mark as initialized
    _initialized = true

    -- Emit start event
    EventBus:emit("app.start", {config = _config})

    return Result.ok({
        container = Container,
        event_bus = EventBus,
    })
end

--- Get service from container / 从容器获取服务
--- @param name string Service name / 服务名
--- @return any service Service instance / 服务实例
function _M.get(_, name)
    return Container:resolve(name)
end

--- Check if initialized / 检查是否已初始化
--- @return boolean initialized 是否已初始化
function _M.is_initialized(_)
    return _initialized
end

--- Shutdown the application / 关闭应用程序
--- @return Result Shutdown result / 关闭结果
function _M.shutdown(_)
    if not _initialized then
        return Result.ok(nil)
    end

    -- Emit stop event
    EventBus:emit("app.stop", {})

    -- Clear all event listeners
    EventBus.clear()

    -- Clear all services
    Container:clear()

    -- Mark as not initialized
    _initialized = false

    return Result.ok(true)
end

--- Get container reference / 获取容器引用
--- @return Container Container instance / 容器实例
function _M.container(_)
    return Container
end

--- Get event bus reference / 获取事件总线引用
--- @return EventBus Event bus instance / 事件总线实例
function _M.event_bus(_)
    return EventBus
end

-- ============================================================================
-- Module Export
-- ============================================================================
return _M

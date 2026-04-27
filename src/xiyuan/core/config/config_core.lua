--[[
    Configuration Core Module
    配置核心模块

    Core configuration management functions
    核心配置管理功能
]]
local _M = {}
-- 默认配置
_M.default_config = {
    -- IMAP 配置
    imap_host = "imap.example.com",
    imap_port = 993,
    imap_ssl = true,
    imap_timeout = 30,

    -- SMTP 配置
    smtp_host = "smtp.example.com",
    smtp_port = 465,
    smtp_ssl = true,
    smtp_timeout = 30,

    -- POP3 配置
    pop3_host = "pop3.example.com",
    pop3_port = 995,
    pop3_ssl = true,
    pop3_timeout = 30,

    -- 认证信息 (从 secrets 模块加载)
    username = "",
    password = nil,
    oauth2_token = nil,

    -- 存储配置 (XDG兼容)
    storage_path = nil,
    storage_format = "maildir",

    -- 日志配置 (XDG兼容)
    log_level = "INFO",
    log_path = nil,

    -- 调试模式
    debug = false,

    -- 编码设置
    charset = "UTF-8",

    -- 代理设置
    proxy_host = "",
    proxy_port = 0,
    proxy_type = "_http",

    -- 连接池
    pool_size = 5,
    pool_timeout = 60,

    -- 安全设置
    verify_ssl = true,
    allow_insecure = false
}
-- 当前配置
local current_config = {}
-- 依赖模块
local secrets = nil
local path = nil
-- 依赖设置
local function ensure_dependencies()
    if not secrets then
        secrets = require("xiyuan.lib.utils.secrets")
        path = require("xiyuan.core.config.config_path")
    end
end
-- ============================================================================
-- Initialization / 初始化
-- ============================================================================
--[[
    初始化配置模块
    @param config table 用户配置
]]
function _M.init(config)
    ensure_dependencies()

    current_config = {}

    -- 合并默认配置和用户配置
    for k, v in pairs(_M.default_config) do
        current_config[k] = v
    end

    if config then
        for k, v in pairs(config) do
            current_config[k] = v
        end
    end

    -- 解析并设置存储路径 (XDG兼容)
    current_config.storage_path = path.resolve(current_config.storage_path, "storage")

    -- 解析并设置日志路径 (XDG兼容)
    current_config.log_path = path.resolve(current_config.log_path, "log")

    -- Load sensitive values from secrets module / 从密钥模块加载敏感值
    if current_config.password == nil then
        current_config.password = secrets.get("xiyuan.smtp_password") or ""
    end
    if current_config.oauth2_token == nil then
        current_config.oauth2_token = secrets.get("xiyuan.oauth2_token") or ""
    end
end
-- ============================================================================
-- Configuration Access / 配置访问
-- ============================================================================
--[[
    获取配置项
    @param key string 配置键
    @return any 配置值
]]
function _M.get(key)
    return current_config[key]
end
--[[
    设置配置项
    @param key string 配置键
    @param value any 配置值
]]
function _M.set(key, value)
    current_config[key] = value
end
--[[
    获取所有配置
    @return table 配置表
]]
function _M.get_all()
    return current_config
end
--[[
    重置为默认配置
]]
function _M.reset()
    current_config = {}
    for k, v in pairs(_M.default_config) do
        current_config[k] = v
    end
end
--[[
    获取默认配置
    @return table 默认配置表
]]
function _M.get_default()
    return _M.default_config
end
return _M

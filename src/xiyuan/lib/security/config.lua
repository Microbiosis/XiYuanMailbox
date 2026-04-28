--[[
    XiYuan Mail - Secure Config Manager
    汐源邮箱 - 安全配置管理器

    Provides secure configuration storage and loading.
    提供安全的配置存储和加载功能。

    Features:
    - Encrypted configuration storage / 加密配置存储
    - Environment variable support / 环境变量支持
    - Secret key management / 密钥管理
    - Configuration validation / 配置验证
    - Secure defaults / 安全默认值

    Author: Microbiosis
    Version: 1.0
]]
local _M = {}

-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================
local password = require("xiyuan.lib.security.password")
local platform = require("xiyuan.platform")

-- ============================================================================
-- Configuration Schema / 配置架构
-- ============================================================================

-- Default secure configuration / 默认安全配置
_M.DEFAULT_CONFIG = {
    -- Application settings / 应用设置
    app = {
        name = "XiYuan Mailbox / 汐源邮箱",
        version = "1.0",
        data_dir = "",
        config_dir = "",
    },

    -- Security settings / 安全设置
    security = {
        -- Password policy / 密码策略
        min_password_length = 8,
        require_mfa = false,
        session_timeout = 3600,         -- 1 hour / 1 小时
        max_login_attempts = 5,
        lockout_duration = 300,        -- 5 minutes / 5 分钟

        -- Encryption / 加密
        encryption_algorithm = "AES-256-GCM",
        key_derivation = "PBKDF2",
        kdf_iterations = 100000,
    },

    -- Account settings / 账户设置
    account = {
        email = "",
        display_name = "",
        imap_host = "",
        imap_port = 993,
        smtp_host = "",
        smtp_port = 465,
        use_ssl = true,
        use_starttls = false,
    },

    -- UI settings / UI 设置
    ui = {
        theme = "dark",
        language = "zh_CN",
        font_size = 14,
        compact_mode = false,
    },

    -- Notification settings / 通知设置
    notifications = {
        enabled = true,
        sound = true,
        desktop = false,
        new_mail = true,
    },
}

-- ============================================================================
-- Environment Variable Mapping / 环境变量映射
-- ============================================================================

_M.ENV_VARS = {
    -- Security / 安全
    XIYUAN_MASTER_KEY = "master_key",
    XIYUAN_SESSION_TOKEN = "session_token",

    -- Account / 账户
    XIYUAN_EMAIL = "account.email",
    XIYUAN_IMAP_HOST = "account.imap_host",
    XIYUAN_SMTP_HOST = "account.smtp_host",

    -- Paths / 路径
    XIYUAN_DATA_DIR = "app.data_dir",
    XIYUAN_CONFIG_DIR = "app.config_dir",

    -- Debug / 调试
    XIYUAN_DEBUG = "debug",
}

-- ============================================================================
-- Secure Config Loader / 安全配置加载器
-- ============================================================================

--- Load configuration / 加载配置
--- @param config_path string|nil Config file path / 配置文件路径
--- @param master_key string|nil Master encryption key / 主加密密钥
--- @return table Configuration / 配置
--- @return string|nil Error message / 错误消息
function _M.load(config_path, master_key)
    local config = {}

    -- Start with defaults / 从默认值开始
    config = _M.deep_copy(_M.DEFAULT_CONFIG)

    -- Override with environment variables / 使用环境变量覆盖
    _M.load_env(config)

    -- Override with config file / 使用配置文件覆盖
    if config_path and platform.exists(config_path) then
        local file_config, err = _M.load_file(config_path, master_key)
        if file_config then
            config = _M.merge_config(config, file_config)
        else
            return config, err
        end
    end

    -- Validate configuration / 验证配置
    local valid, err = _M.validate(config)
    if not valid then
        return config, err
    end

    return config, nil
end

--- Load from environment variables / 从环境变量加载
--- @param config table Config table to fill / 要填充的配置表
function _M.load_env(config)
    for env_var, path in pairs(_M.ENV_VARS) do
        local value = os.getenv(env_var)
        if value then
            _M.set_path(config, path, value)
        end
    end
end

--- Load from file / 从文件加载
--- @param path string File path / 文件路径
--- @param master_key string|nil Master key / 主密钥
--- @return table|nil Config / 配置
--- @return string|nil Error / 错误
function _M.load_file(path, master_key)
    local file = io.open(path, "r")
    if not file then
        return nil, "Cannot open config file / 无法打开配置文件"
    end

    local content = file:read("*a")
    file:close()

    -- Try to parse as plain YAML/JSON / 尝试解析为纯 YAML/JSON
    local ok, result = pcall(function()
        -- Simple YAML/JSON parser / 简单 YAML/JSON 解析器
        return _M.parse_config(content)
    end)

    if not ok then
        return nil, "Failed to parse config file / 解析配置文件失败"
    end

    return result, nil
end

--- Parse configuration content / 解析配置内容
--- @param content string Config content / 配置内容
--- @return table Parsed config / 解析后的配置
function _M.parse_config(content)
    -- For demo, return empty table / 演示用，返回空表
    -- In production, use proper YAML/JSON parser / 生产环境使用真正的解析器
    return {}
end

-- ============================================================================
-- Secure Config Storage / 安全配置存储
-- ============================================================================

--- Save configuration securely / 安全保存配置
--- @param config table Configuration / 配置
--- @param config_path string Config file path / 配置文件路径
--- @param master_key string Master encryption key / 主加密密钥
--- @return boolean Success / 成功
--- @return string|nil Error / 错误
function _M.save(config, config_path, master_key)
    -- Serialize config / 序列化配置
    local content = _M.serialize(config)

    -- Encrypt if master key provided / 如果提供主密钥则加密
    if master_key and #master_key > 0 then
        content = password.encrypt_data(content, master_key)
        -- Add header to indicate encrypted / 添加头部表示已加密
        content = "XIYUAN_ENC_V1$" .. content
    end

    -- Ensure directory exists / 确保目录存在
    local dir = config_path:match("^(.+)/") or "."
    if not platform.exists(dir) then
        platform.mkdir(dir)
    end

    -- Write to file / 写入文件
    local file = io.open(config_path, "w")
    if not file then
        return false, "Cannot write to config file / 无法写入配置文件"
    end

    file:write(content)
    file:close()

    -- Set restrictive permissions / 设置限制性权限
    _M.set_permissions(config_path)

    return true, nil
end

--- Serialize config to string / 将配置序列化为字符串
--- @param config table Configuration / 配置
--- @return string Serialized content / 序列化内容
function _M.serialize(config)
    -- Simple serialization for demo / 简单序列化（演示用）
    -- In production, use proper YAML/JSON serializer / 生产环境使用真正的序列化器
    local lines = {"# XiYuan Mailbox Configuration / 汐源邮箱配置"}

    local function serialize_value(v, indent)
        indent = indent or ""
        if type(v) == "table" then
            local parts = {}
            for k, val in pairs(v) do
                if type(val) == "table" then
                    table.insert(parts, indent .. k .. ":")
                    local sub = serialize_value(val, indent .. "  ")
                    for _, line in ipairs(sub) do
                        table.insert(parts, line)
                    end
                else
                    table.insert(parts, indent .. k .. ": " .. tostring(val))
                end
            end
            return parts
        else
            return {tostring(v)}
        end
    end

    for k, v in pairs(config) do
        if type(v) == "table" then
            table.insert(lines, k .. ":")
            local sub = serialize_value(v, "  ")
            for _, line in ipairs(sub) do
                table.insert(lines, "  " .. line)
            end
        else
            table.insert(lines, k .. ": " .. tostring(v))
        end
    end

    return table.concat(lines, "\n")
end

--- Set file permissions / 设置文件权限
--- @param path string File path / 文件路径
function _M.set_permissions(path)
    if platform.is_linux() or platform.is_bsd() then
        os.execute("chmod 600 '" .. path .. "' 2>/dev/null")
    elseif platform.is_windows() then
        -- Windows ACL would be set here / Windows ACL 在此设置
    end
end

-- ============================================================================
-- Configuration Validation / 配置验证
-- ============================================================================

--- Validate configuration / 验证配置
--- @param config table Configuration / 配置
--- @return boolean Is valid / 是否有效
--- @return string|nil Error message / 错误消息
function _M.validate(config)
    -- Validate email format / 验证邮箱格式
    if config.account and config.account.email then
        local email = config.account.email
        if email and email ~= "" then
            if not email:match("[^@]+@[^@]+") then
                return false, "Invalid email format / 无效的邮箱格式"
            end
        end
    end

    -- Validate port numbers / 验证端口号
    if config.account then
        if config.account.imap_port and (config.account.imap_port < 1 or config.account.imap_port > 65535) then
            return false, "Invalid IMAP port / 无效的 IMAP 端口"
        end
        if config.account.smtp_port and (config.account.smtp_port < 1 or config.account.smtp_port > 65535) then
            return false, "Invalid SMTP port / 无效的 SMTP 端口"
        end
    end

    -- Validate security settings / 验证安全设置
    if config.security then
        if config.security.min_password_length and config.security.min_password_length < 6 then
            return false, "Password minimum length too short / 密码最小长度太短"
        end
    end

    return true, nil
end

-- ============================================================================
-- Utility Functions / 工具函数
-- ============================================================================

--- Deep copy table / 深拷贝表
--- @param obj table Object to copy / 要拷贝的对象
--- @return table Copied object / 拷贝的对象
function _M.deep_copy(obj)
    if type(obj) ~= "table" then
        return obj
    end

    local copy = {}
    for k, v in pairs(obj) do
        copy[k] = _M.deep_copy(v)
    end

    return copy
end

--- Merge configurations / 合并配置
--- @param base table Base config / 基础配置
--- @param override table Override config / 覆盖配置
--- @return table Merged config / 合并后的配置
function _M.merge_config(base, override)
    local result = _M.deep_copy(base)

    for k, v in pairs(override) do
        if type(v) == "table" and type(result[k]) == "table" then
            result[k] = _M.merge_config(result[k], v)
        else
            result[k] = v
        end
    end

    return result
end

--- Set value by path / 按路径设置值
--- @param config table Config table / 配置表
--- @param path string Dot-separated path / 点分隔路径
--- @param value any Value to set / 要设置的值
function _M.set_path(config, path, value)
    local parts = {}
    for part in path:gmatch("[^.]+") do
        table.insert(parts, part)
    end

    local current = config
    for i = 1, #parts - 1 do
        if not current[parts[i]] then
            current[parts[i]] = {}
        end
        current = current[parts[i]]
    end

    current[parts[#parts]] = value
end

--- Get value by path / 按路径获取值
--- @param config table Config table / 配置表
--- @param path string Dot-separated path / 点分隔路径
--- @return any Value / 值
function _M.get_path(config, path)
    local parts = {}
    for part in path:gmatch("[^.]+") do
        table.insert(parts, part)
    end

    local current = config
    for _, part in ipairs(parts) do
        if type(current) ~= "table" then
            return nil
        end
        current = current[part]
    end

    return current
end

return _M

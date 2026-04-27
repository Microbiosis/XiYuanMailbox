--[[
    Logger Config Module
    配置管理
]]
local _M = {}

-- ============================================================================
-- Default Configuration / 默认配置
-- ============================================================================
_M.default_config = {
    level = 2,           -- INFO
    console = true,      -- Enable console output
    file = nil,          -- Log file path (nil = no file output)
    max_size = 10485760, -- 10MB
    max_files = 5,
    json_format = false,
    syslog = nil,
    delayed_alert = nil
}

-- ============================================================================
-- Load Configuration / 加载配置
-- ============================================================================
function _M.load(config_path)
    local config = {}
    for k, v in pairs(_M.default_config) do
        config[k] = v
    end
    if config_path then
        local ok, result = pcall(dofile, config_path)
        if ok and result then
            for k, v in pairs(result) do
                config[k] = v
            end
        end
    end
    return config
end

-- ============================================================================
-- Merge Configuration / 合并配置
-- ============================================================================
function _M.merge(base, override)
    local result = {}
    for k, v in pairs(base or {}) do result[k] = v end
    for k, v in pairs(override or {}) do result[k] = v end
    return result
end

-- ============================================================================
-- Validate Configuration / 验证配置
-- ============================================================================
function _M.validate(config)
    if not config then return false, "Config is nil" end
    if config.level and (config.level < 1 or config.level > 5) then
        return false, "Invalid log level"
    end
    return true
end

return _M

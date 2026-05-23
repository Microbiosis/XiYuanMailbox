--[[
XiYuanConfig.lua - XiYuan Mailbox 配置管理模块（薄封装层）

V3.5.2: 委托给 Rust ext.config.* 实现，消除纯 Lua TOML 解析器。
Rust 侧使用全局单例 ConfigManager，所有实例共享同一份配置状态。
]]

local setmetatable = setmetatable
local type = type
local pairs = pairs
local ipairs = ipairs
local tostring = tostring

local XiYuanConfig = {}
XiYuanConfig.__index = XiYuanConfig

--- 创建配置实例（委托给 Rust ext.config）
function XiYuanConfig.new()
    return setmetatable({}, XiYuanConfig)
end

--- 加载配置文件
function XiYuanConfig:load(path)
    return ext.config.load(path or "config/default.toml")
end

--- 保存配置文件
function XiYuanConfig:save(path)
    return ext.config.save(path or "config/default.toml")
end

--- 获取配置值
function XiYuanConfig:get(key, default)
    return ext.config.get(key, default)
end

--- 设置配置值
function XiYuanConfig:set(key, value)
    ext.config.set(key, value)
    return self
end

--- 检查配置键是否存在
function XiYuanConfig:has(key)
    return ext.config.has(key)
end

--- 删除配置项
function XiYuanConfig:delete(key)
    return ext.config.delete(key)
end

--- 获取所有配置
function XiYuanConfig:all()
    return ext.config.all()
end

--- 重置为默认值
function XiYuanConfig:reset()
    ext.config.reset()
    return self
end

--- 检查是否已修改
function XiYuanConfig:is_dirty()
    return ext.config.is_dirty()
end

--- 获取配置文件路径
function XiYuanConfig:get_path()
    return ext.config.get_path()
end

--- 批量设置配置
function XiYuanConfig:set_many(items)
    for _, item in ipairs(items) do
        ext.config.set(item[1], item[2])
    end
end

--- 批量获取配置
function XiYuanConfig:get_many(keys)
    local result = {}
    for _, key in ipairs(keys) do
        result[key] = ext.config.get(key)
    end
    return result
end

--- 合并配置（将 override 表合并到当前配置）
function XiYuanConfig:merge(override)
    local override_config = override._config or override
    local function merge_into(prefix, tbl)
        for k, v in pairs(tbl) do
            local full_key = prefix == "" and k or (prefix .. "." .. k)
            if type(v) == "table" then
                merge_into(full_key, v)
            else
                ext.config.set(full_key, v)
            end
        end
    end
    merge_into("", override_config)
end

--- 转换为字符串
function XiYuanConfig:to_string()
    local all = ext.config.all()
    local function serialize(obj, indent)
        indent = indent or ""
        if type(obj) ~= "table" then
            return string.format("%q", tostring(obj))
        end
        local lines = {}
        for k, v in pairs(obj) do
            if type(k) == "string" then
                if type(v) == "table" then
                    table.insert(lines, indent .. k .. " = {")
                    table.insert(lines, serialize(v, indent .. "  "))
                    table.insert(lines, indent .. "}")
                else
                    table.insert(lines, indent .. k .. " = " .. string.format("%q", tostring(v)))
                end
            end
        end
        return "{" .. table.concat(lines, ", ") .. "}"
    end
    return serialize(all)
end

return XiYuanConfig

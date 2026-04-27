--[[
    Config Interface - 配置访问接口
    Author: Microbiosis
    Version: 1.0.0
]]
local _M = {}
_M.__index = IConfig
_M.get = function(_, _, _)
    error("IConfig:get must be implemented")
end
_M.set = function(_, _, _)
    error("IConfig:set must be implemented")
end
_M.has = function(_, _)
    error("IConfig:has must be implemented")
end
_M.load = function(_, _)
    error("IConfig:load must be implemented")
end
_M.save = function(_, _)
    error("IConfig:save must be implemented")
end
_M.get_all = function(_)
    error("IConfig:get_all must be implemented")
end
_M.delete = function(_, _)
    error("IConfig:delete must be implemented")
end
function IConfig:get_path(path, default)
    local parts = {}
    for part in string.gmatch(path, "[^.]+") do
        table.insert(parts, part)
    end
    local current = self:get_all()
    for _, part in ipairs(parts) do
        if type(current) ~= "table" then
            return default
        end
        current = current[part]
        if current == nil then
            return default
        end
    end
    return current
end
function IConfig:set_path(path, value)
    local parts = {}
    for part in string.gmatch(path, "[^.]+") do
        table.insert(parts, part)
    end
    local current = self:get_all()
    for i = 1, #parts - 1 do
        local part = parts[i]
        if type(current[part]) ~= "table" then
            current[part] = {}
        end
        current = current[part]
    end
    current[parts[#parts]] = value
    self:set(path, value)
end
return _M

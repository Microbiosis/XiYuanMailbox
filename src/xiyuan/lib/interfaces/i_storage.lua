--[[
    Storage Interface - 存储抽象接口
    Author: Microbiosis
    Version: 1.0.0
]]
local _M = {}
_M.__index = IStorage
_M.read = function(_, _)
    error("IStorage:read must be implemented")
end
_M.write = function(_, _, _)
    error("IStorage:write must be implemented")
end
_M.delete = function(_, _)
    error("IStorage:delete must be implemented")
end
_M.exists = function(_, _)
    error("IStorage:exists must be implemented")
end
_M.keys = function(_, _)
    error("IStorage:keys must be implemented")
end
_M.clear = function(_)
    error("IStorage:clear must be implemented")
end
_M.size = function(_)
    error("IStorage:size must be implemented")
end
function IStorage:batch_read(keys)
    local results = {}
    for _, key in ipairs(keys) do
        local data = self:read(key)
        if data then
            results[key] = data
        end
    end
    return results
end
function IStorage:batch_write(items)
    for key, data in pairs(items) do
        self:write(key, data)
    end
    return true
end
function IStorage:batch_delete(keys)
    for _, key in ipairs(keys) do
        self:delete(key)
    end
    return true
end
return _M

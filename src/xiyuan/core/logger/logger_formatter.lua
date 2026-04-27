--[[
    Logger Formatter Module
    消息格式化（JSON、模板）
]]
local _M = {}

-- ============================================================================
-- JSON Value Extraction / JSON值提取
-- ============================================================================
function _M.json_value(data, visited)
    if data == nil then return nil end
    visited = visited or {}
    if visited[data] then return nil end
    visited[data] = true
    local t = type(data)
    if t == "string" or t == "number" or t == "boolean" then
        return data
    elseif t == "table" then
        local result = {}
        for k, v in pairs(data) do
            local key = type(k) == "string" and k or tostring(k)
            local val = _M.json_value(v, visited)
            if val ~= nil then
                result[key] = val
            end
        end
        return next(result) and result or nil
    end
    return nil
end

-- ============================================================================
-- Message Formatting / 消息格式化
-- ============================================================================
local function format_message(message, data)
    if data == nil then return tostring(message) end
    if type(data) == "table" then
        local parts = {tostring(message)}
        for k, v in pairs(data) do
            local key = type(k) == "string" and k or tostring(k)
            table.insert(parts, key .. "=" .. tostring(v))
        end
        return table.concat(parts, " ")
    end
    return tostring(message) .. " " .. tostring(data)
end
_M.format_message = format_message

return _M

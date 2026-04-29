--[[
    通用工具函数
    提供基础工具函数，消除重复代码

    规范:
    - 返回: ok, result 格式 (错误返回 nil, "error message")
]]

local _M = {}

--------------------------------------------------------------------------------
-- Deep Copy / 深拷贝
--------------------------------------------------------------------------------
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

--------------------------------------------------------------------------------
-- Generate ID / 生成唯一ID
--------------------------------------------------------------------------------
function _M.generate_id(prefix)
    local timestamp = os.time()
    local random = math.random(1000, 9999)
    local pid = 0
    local ok, result = pcall(function()
        local f = io.popen("echo $PPID")
        if f then
            local pid_str = f:read("*a"):match("%d+")
            f:close()
            return tonumber(pid_str) or 0
        end
        return 0
    end)
    if ok then pid = result end
    local id = string.format("%s%d_%04d_%d", prefix or "", timestamp, random, pid)
    return id
end

--------------------------------------------------------------------------------
-- Format Timestamp / 格式化时间戳
--------------------------------------------------------------------------------
function _M.format_timestamp(ts, format)
    ts = ts or os.time()
    format = format or "%Y-%m-%d %H:%M:%S"
    return os.date(format, ts)
end

--------------------------------------------------------------------------------
-- Format Size / 格式化文件大小
--------------------------------------------------------------------------------
function _M.format_size(bytes)
    if not bytes or bytes < 0 then
        return "0 B"
    end
    local units = {"B", "KB", "MB", "GB", "TB"}
    local i = 1
    while bytes >= 1024 and i < #units do
        bytes = bytes / 1024
        i = i + 1
    end
    return string.format("%.1f %s", bytes, units[i])
end

--------------------------------------------------------------------------------
-- Extract Domain / 提取域名
--------------------------------------------------------------------------------
function _M.extract_domain(email_or_url)
    if not email_or_url then return nil end
    local domain = email_or_url:match("@(.+)")
    if not domain then
        domain = email_or_url:match("https?://([^/]+)")
    end
    if not domain then
        domain = email_or_url:match("([^@]+@.+)")
    end
    return domain
end

--------------------------------------------------------------------------------
-- Normalize Email / 规范化邮箱
--------------------------------------------------------------------------------
function _M.normalize_email(email)
    if not email then return nil end
    email = email:lower():gsub("%s+", "")
    local local_part, domain = email:match("^(.+)@(.+)$")
    if not local_part or not domain then
        return nil
    end
    local_part = local_part:gsub("%+.*$", "")
    return local_part .. "@" .. domain
end

--------------------------------------------------------------------------------
-- Safe Call / 安全调用
--------------------------------------------------------------------------------
function _M.safe_call(fn, ...)
    local ok, result = pcall(fn, ...)
    if ok then
        return true, result
    else
        return false, result
    end
end

--------------------------------------------------------------------------------
-- Merge Tables / 合并表
--------------------------------------------------------------------------------
function _M.merge_tables(t1, t2)
    local result = _M.deep_copy(t1)
    for k, v in pairs(t2) do
        if type(v) == "table" and type(result[k]) == "table" then
            result[k] = _M.merge_tables(result[k], v)
        else
            result[k] = v
        end
    end
    return result
end

--------------------------------------------------------------------------------
-- Table to String / 表转字符串
--------------------------------------------------------------------------------
function _M.table_to_string(t, indent)
    if type(t) ~= "table" then
        return tostring(t)
    end
    indent = indent or 0
    local parts = {}
    local padding = string.rep("  ", indent)
    table.insert(parts, "{\n")
    for k, v in pairs(t) do
        table.insert(parts, padding .. "  " .. tostring(k) .. " = ")
        if type(v) == "table" then
            table.insert(parts, _M.table_to_string(v, indent + 1))
        else
            table.insert(parts, tostring(v))
        end
        table.insert(parts, ",\n")
    end
    table.insert(parts, padding .. "}")
    return table.concat(parts)
end

return _M

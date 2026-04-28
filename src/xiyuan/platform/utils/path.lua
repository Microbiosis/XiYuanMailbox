--[[
    xiyuan.platform.utils.path
    跨平台路径处理工具
]]
local _M = {}
local runtime = require("xiyuan.platform.runtime")
--- 标准化路径分隔符
function _M.normalize(path)
    if not path then return nil end

    local sep = runtime.path_sep()

    -- 替换反斜杠/正斜杠为系统分隔符
    path = path:gsub("[\\/]", sep)

    -- 移除连续的分隔符（保留UNC路径的起始分隔符）
    if sep == "/" then
        path = path:gsub("//+", "/")
    else
        path = path:gsub("\\\\+", "\\")
        -- 但要保留 \\ 开头（UNC路径）
        path = path:gsub("\\\\", "\\", 1)
    end

    return path
end
--- 获取目录部分
function _M.dirname(path)
    if not path then return nil end

    -- 标准化分隔符
    path = _M.normalize(path)
    local sep = runtime.path_sep()

    -- 移除末尾的分隔符
    path = path:gsub("[%s]+$", "")

    -- 查找最后一个分隔符
    local last_sep = path:match(".*" .. sep)
    if last_sep then
        return last_sep:sub(1, -2) or sep
    end

    -- 没有分隔符，返回 "."
    return "."
end
--- 获取文件名部分
function _M.basename(path, ext)
    if not path then return nil end

    path = _M.normalize(path)
    local sep = runtime.path_sep()

    -- 移除末尾分隔符
    path = path:gsub("[%s]+$", "")

    -- 查找最后一个分隔符后的内容
    local name = path:match("[^" .. sep .. "]+$")
    if not name then
        name = path
    end

    -- 移除扩展名
    if ext then
        local ext_pattern = "%." .. ext .. "$"
        name = name:gsub(ext_pattern, "")
    end

    return name
end
--- 获取文件扩展名
function _M.extname(path)
    if not path then return nil end

    local name = _M.basename(path)
    return name:match("%.[^.]+$")
end
--- 连接路径
function _M.join(...)
    local parts = {...}
    if #parts == 0 then return "" end

    local sep = runtime.path_sep()
    local result = {}

    for i, part in ipairs(parts) do
        -- luacheck: ignore 542
        if not part or part == "" then
            -- skip empty / 跳过空部分，不添加到结果
        elseif i == 1 then
            table.insert(result, _M.normalize(part))
        else
            local p = _M.normalize(part)
            -- 移除开头分隔符
            p = p:gsub("^[\\/]+", "")
            table.insert(result, p)
        end
    end

    local joined = table.concat(result, sep)
    return _M.normalize(joined)
end
--- 展开用户目录 (~)
function _M.expand_user(path)
    if not path then return nil end

    if path:sub(1, 1) == "~" then
        local home = os.getenv("HOME") or os.getenv("USERPROFILE") or ""
        if home ~= "" then
            path = home .. path:sub(2)
        end
    end

    return _M.normalize(path)
end
--- 获取绝对路径
function _M.abs(path, base)
    if not path then return nil end

    path = _M.expand_user(path)

    -- 检查是否已经是绝对路径
    if runtime.is_windows() then
        if path:match("^[A-Za-z]:") then
            return path
        end
    else
        if path:sub(1, 1) == "/" then
            return path
        end
    end

    -- 相对路径，拼接base
    base = base or "."
    return _M.join(base, path)
end
--- 列表转路径 (Unix风格)
function _M.list_to_posix(path_list)
    return table.concat(path_list, "/")
end
--- 路径转列表 (Unix风格)
function _M.posix_to_list(path)
    if not path then return {} end

    local parts = {}
    for part in path:gmatch("[^/]+") do
        table.insert(parts, part)
    end
    return parts
end
--- 检查是否为绝对路径
function _M.is_absolute(path)
    if not path then return false end
    local sep = package.config:sub(1, 1)
    if sep == "\\" then
        -- Windows: A:\, C:\, \\server\share
        return path:match("^[A-Za-z]:\\") ~= nil or path:match("^\\\\") ~= nil
    else
        -- Unix: /path
        return path:sub(1, 1) == "/"
    end
end
return _M

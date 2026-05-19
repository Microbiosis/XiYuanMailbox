-- paths/manipulation.lua — 路径规范化、分割、连接、解析
-- XiYuan Mailbox 路径模块 — 子模块

return function(xp)

xp.PATH_LIST_SEP = xp.is_windows() and ";" or ":"
xp.NEWLINE = xp.is_windows() and "\r\n" or "\n"

-- ═══════════ 路径分隔符操作 ═══════════

function xp.normalize_sep(path, sep)
    if path == nil then return "" end
    sep = sep or xp.SEP
    if sep == "/" then return (string.gsub(path, "\\", "/"))
    else return (string.gsub(path, "/", "\\")) end
end

function xp.to_forward_slash(path)
    return xp.normalize_sep(path, "/")
end

function xp.to_back_slash(path)
    return xp.normalize_sep(path, "\\")
end

-- ═══════════ 基础路径操作 ═══════════

function xp.normalize(path)
    if path == nil then return "" end
    path = xp.to_forward_slash(path)
    local drive = path:match("^([A-Za-z]:)")
    if drive then path = path:sub(2) end
    path = path:gsub("//+", "/")
    if path ~= "/" then path = path:gsub("/+$", "") end
    return (drive or "") .. path
end

function xp.dirname(path)
    if path == nil or path == "" then return "." end
    path = xp.normalize(path)
    if path:match("^[A-Za-z]:/?$") then return path end
    local dir = path:match("^(.+)/")
    return dir or "."
end

function xp.basename(path, ext)
    if path == nil or path == "" then return "" end
    path = xp.normalize(path)
    local name = path:match("([^/]+)$") or path
    if ext then
        ext = "." .. ext:gsub("^%.", "")
        if name:lower():sub(-#ext) == ext:lower() then name = name:sub(1, -#ext - 1) end
    end
    return name
end

function xp.extname(path)
    if path == nil or path == "" then return "" end
    local name = xp.basename(path)
    return name:match("%.[^.]+$") or ""
end

function xp.join(...)
    local parts = { ... }
    local result = {}
    for _, part in ipairs(parts) do
        if part and part ~= "" then
            result[#result + 1] = xp.normalize(part)
        end
    end
    return table.concat(result, "/")
end

-- ═══════════ 路径判断 ═══════════

function xp.is_absolute(path)
    if path == nil then return false end
    return path:match("^/") ~= nil or path:match("^[A-Za-z]:[/\\]") ~= nil
end

function xp.is_relative(path)
    return not xp.is_absolute(path)
end

function xp.relative(from, to)
    if from == nil or to == nil then return "" end
    from = xp.normalize(xp.absolute(from))
    to = xp.normalize(xp.absolute(to))
    local from_parts = xp.split(from)
    local to_parts = xp.split(to)
    local common = 0
    for i = 1, math.min(#from_parts, #to_parts) do
        if from_parts[i] == to_parts[i] then common = i else break end
    end
    local ups = {}
    for i = common + 1, #from_parts do ups[#ups + 1] = ".." end
    for i = common + 1, #to_parts do ups[#ups + 1] = to_parts[i] end
    return table.concat(ups, "/")
end

-- ═══════════ 路径展开 ═══════════

function xp.absolute(path, base)
    if path == nil then return "" end
    if xp.is_absolute(path) then return xp.normalize(path) end
    base = base or xp.cwd()
    return xp.normalize(xp.join(base, path))
end

function xp.expand_user(path)
    if path == nil then return "" end
    if path:match("^~") then
        local home = xp.home()
        return xp.join(home, path:sub(2))
    end
    return path
end

function xp.expand_env(path, env)
    if path == nil then return "" end
    env = env or os.getenv
    return path:gsub("%$([%w_]+)", function(key)
        return (env(key) or ""):gsub("\\", "/")
    end):gsub("%${([%w_]+)}", function(key)
        return (env(key) or ""):gsub("\\", "/")
    end)
end

function xp.expand(path, base)
    if path == nil then return "" end
    path = xp.expand_user(path)
    path = xp.expand_env(path)
    return xp.absolute(path, base)
end

-- ═══════════ 路径分割 ═══════════

function xp.split(path)
    if path == nil or path == "" then return {} end
    path = xp.normalize(path)
    if path == "/" then return { "" } end
    local drive = path:match("^[A-Za-z]:")
    if drive then path = path:sub(3) end
    local parts = {}
    for part in path:gmatch("[^/]+") do
        parts[#parts + 1] = part
    end
    if drive and #parts > 0 then parts[1] = drive .. "\\" .. parts[1] end
    return parts
end

function xp.depth(path)
    return #xp.split(path)
end

function xp.parent(path, level)
    level = level or 1
    local parts = xp.split(path)
    for _ = 1, level do table.remove(parts) end
    if #parts == 0 then return xp.is_absolute(path) and "/" or "." end
    return table.concat(parts, "/")
end

function xp.root(path)
    local parts = xp.split(path)
    if #parts == 0 then return "" end
    if xp.is_absolute(path) then return "/" end
    return parts[1]
end

function xp.child(path, ...)
    return xp.join(path, ...)
end

end

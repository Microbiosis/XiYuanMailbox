--[[
    跨平台路径工具模块 / Cross-Platform Path Utilities

    提供跨平台的文件路径操作
    Cross-platform file path operations

    @module xiyuan.platform.path
    @version 1.0
]]

local _M = {}

--------------------------------------------------------------------------------
-- 常量
--------------------------------------------------------------------------------

local PATH_SEP = package.config and package.config:sub(1,1) or "/"
local ALT_SEP = PATH_SEP == "/" and "\\" or "/"

--------------------------------------------------------------------------------
-- 路径分隔符
--------------------------------------------------------------------------------

--[[
    获取路径分隔符
    @return string "/" 或 "\\"
]]
function _M.sep()
    return PATH_SEP
end

--[[
    获取替代分隔符
    @return string "/" 或 "\\"
]]
function _M.alt_sep()
    return ALT_SEP
end

--[[
    检查路径分隔符是否为 Windows 风格
    @return boolean
]]
function _M.is_windows()
    return PATH_SEP == "\\"
end

--------------------------------------------------------------------------------
-- 路径构建
--------------------------------------------------------------------------------

--[[
    连接路径组件
    join("a", "b", "c") -> "a/b/c" 或 "a\\b\\c"

    @param ... string 路径组件
    @return string 连接后的路径
]]
function _M.join(...)
    local args = {...}
    if #args == 0 then
        return ""
    end

    local result = tostring(args[1]) or ""

    for i = 2, #args do
        local part = tostring(args[i]) or ""

        -- 跳过空部分
        if part == "" then
            goto continue
        end

        -- 移除结果末尾的分隔符
        result = result:gsub("[/\\]+$", "")

        -- 移除当前部分开头的分隔符（除非是绝对路径）
        if not part:match("^[/\\]") then
            result = result .. PATH_SEP
        end

        result = result .. part

        ::continue::
    end

    -- 规范化
    return result:gsub("[\\/]+", PATH_SEP)
end

--[[
    规范化路径
    转换分隔符，解析 . 和 ..

    @param filepath string 路径
    @return string 规范化后的路径
]]
function _M.normalize(filepath)
    if not filepath or filepath == "" then
        return "."
    end

    -- 统一分隔符
    local normalized = filepath:gsub("\\", "/")

    -- 解析 . 和 ..
    local parts = {}
    local is_absolute = normalized:match("^/") ~= nil
    local drive = normalized:match("^([A-Za-z]:)")

    for part in normalized:gmatch("[^/]+") do
        if part == "." then
            -- 跳过
        elseif part == ".." then
            if #parts > 0 and parts[#parts] ~= ".." then
                table.remove(parts)
            elseif not is_absolute then
                table.insert(parts, "..")
            end
        else
            table.insert(parts, part)
        end
    end

    local result
    if drive then
        result = drive .. "/" .. table.concat(parts, "/")
    elseif is_absolute then
        result = "/" .. table.concat(parts, "/")
    else
        result = table.concat(parts, "/")
        if result == "" then
            result = "."
        end
    end

    -- 转换回平台分隔符
    if PATH_SEP == "\\" then
        result = result:gsub("/", "\\")
        if drive then
            result = result:gsub("^([A-Za-z]):", "%1\\")
        end
    end

    return result
end

--------------------------------------------------------------------------------
-- 路径解析
--------------------------------------------------------------------------------

--[[
    获取文件名
    basename("/path/to/file.txt") -> "file.txt"
    basename("/path/to/file.tar.gz", ".gz") -> "file.tar"

    @param filepath string 文件路径
    @param ext string|nil 可选：要移除的扩展名
    @return string 文件名
]]
function _M.basename(filepath, ext)
    if not filepath or filepath == "" then
        return ""
    end

    -- 获取最后一部分
    local name = filepath:gsub("[\\/]+$", ""):match("[^/\\]+$") or ""

    -- 仅在明确指定 ext 时移除扩展名
    if ext ~= nil then
        if ext == true then
            -- ext == true 时移除扩展名
            name = name:gsub("%.[^.]+$", "")
        elseif type(ext) == "string" then
            -- 指定扩展名
            local ext_pattern = ext:gsub("%", "%%")
            name = name:gsub(ext_pattern .. "$", "")
        end
    end

    return name
end

--[[
    获取扩展名
    extname("/path/to/file.txt") -> ".txt"
    extname("/path/to/file.tar.gz") -> ".gz"

    @param filepath string 文件路径
    @return string 扩展名（含点）
]]
function _M.extname(filepath)
    if not filepath or filepath == "" then
        return ""
    end

    local name = filepath:match("[^/\\]+$") or ""
    local ext = name:match("%.[^.]+$")

    return ext or ""
end

--[[
    获取目录名
    dirname("/path/to/file.txt") -> "/path/to"
    dirname("/path/to/") -> "/path"

    @param filepath string 文件路径
    @return string 目录名
]]
function _M.dirname(filepath)
    if not filepath or filepath == "" then
        return "."
    end

    -- 移除末尾分隔符
    filepath = filepath:gsub("[\\/]+$", "")

    -- 查找最后分隔符
    local dir = filepath:match("^(.+)[/\\][^/\\]+$")

    if not dir then
        -- 没有目录部分
        if filepath:match("^[A-Za-z]:$") then
            return filepath .. "\\"  -- Windows 驱动器根
        end
        return "."
    end

    -- Windows 驱动器处理
    if filepath:match("^[A-Za-z]:") and not dir:match("^[A-Za-z]:") then
        dir = filepath:sub(1, 2) .. "\\" .. dir:sub(3)
    end

    -- 移除末尾分隔符
    dir = dir:gsub("[\\/]+$", "")

    if dir == "" then
        return "."
    end

    return dir
end

--[[
    检查是否为绝对路径
    is_absolute("/path/to/file") -> true (Unix)
    is_absolute("C:\\path\\to\\file") -> true (Windows)
    is_absolute("path/to/file") -> false

    @param filepath string 文件路径
    @return boolean 是否绝对路径
]]
function _M.is_absolute(filepath)
    if not filepath or filepath == "" then
        return false
    end

    -- Unix 绝对路径
    if filepath:sub(1, 1) == "/" then
        return true
    end

    -- Windows 绝对路径 (C:\, D:\, etc.)
    if filepath:match("^[A-Za-z]:[/\\]") then
        return true
    end

    return false
end

--[[
    检查是否为相对路径
    @param filepath string 文件路径
    @return boolean 是否相对路径
]]
function _M.is_relative(filepath)
    return not _M.is_absolute(filepath)
end

--[[
    转换为绝对路径
    @param filepath string 相对路径
    @param base string|nil 基准目录，默认当前目录
    @return string 绝对路径
]]
function _M.absolute(filepath, base)
    if _M.is_absolute(filepath) then
        return _M.normalize(filepath)
    end

    base = base or "."
    return _M.normalize(_M.join(base, filepath))
end

--[[
    转换为相对路径
    @param filepath string 目标路径
    @param base string|nil 基准目录，默认当前目录
    @return string 相对路径
]]
function _M.relative(filepath, base)
    base = base or "."

    -- 规范化
    filepath = _M.normalize(filepath)
    base = _M.normalize(base)

    -- 分割路径
    local function split(p)
        local parts = {}
        for part in p:gmatch("[^/\\]+") do
            table.insert(parts, part)
        end
        return parts
    end

    local f_parts = split(filepath)
    local b_parts = split(base)

    -- 移除共同前缀
    local i = 1
    while i <= #f_parts and i <= #b_parts and f_parts[i] == b_parts[i] do
        i = i + 1
    end

    -- 构建相对路径
    local rel = {}
    for j = i, #b_parts do
        table.insert(rel, "..")
    end
    for j = i, #f_parts do
        table.insert(rel, f_parts[j])
    end

    if #rel == 0 then
        return "."
    end

    return table.concat(rel, PATH_SEP)
end

--------------------------------------------------------------------------------
-- 路径匹配
--------------------------------------------------------------------------------

--[[
    模式匹配（Glob）
    @param filepath string 文件路径
    @param pattern string 文件模式 (e.g., "*.txt", "test/*.lua")
    @return boolean 是否匹配
]]
function _M.match(filepath, pattern)
    -- 转换为 Lua 模式
    local lua_pattern = pattern
        :gsub("%.", "%%.")
        :gsub("%*", ".*")
        :gsub("%?", ".")

    return filepath:match(lua_pattern) ~= nil
end

--[[
    分割路径和文件名
    @param filepath string 文件路径
    @return string 目录
    @return string 文件名
]]
function _M.split(filepath)
    return _M.dirname(filepath), _M.basename(filepath)
end

--[[
    分割扩展名
    @param filepath string 文件路径
    @return string 路径部分
    @return string 扩展名（含点）
]]
function _M.splitext(filepath)
    local name = filepath:match("[^/\\]+$") or ""
    local ext = name:match("(%..+)$") or ""
    local base = filepath:sub(1, -(#ext + 1))
    return base, ext
end

--------------------------------------------------------------------------------
-- 便捷函数
--------------------------------------------------------------------------------

--[[
    添加扩展名（如果不存在）
    @param filepath string 文件路径
    @param ext string 扩展名（不含点）
    @return string 添加扩展名后的路径
]]
function _M.add_ext(filepath, ext)
    if not ext:match("^%.") then
        ext = "." .. ext
    end
    if not filepath:match("%.[^/\\]+$") then
        return filepath .. ext
    end
    return filepath
end

--[[
    替换扩展名
    @param filepath string 文件路径
    @param new_ext string 新扩展名（不含点）
    @return string 替换后的路径
]]
function _M.replace_ext(filepath, new_ext)
    local base = _M.splitext(filepath)
    return _M.add_ext(base, new_ext)
end

--[[
    获取不带扩展名的文件名
    @param filepath string 文件路径
    @return string 文件名（不含扩展名）
]]
function _M.stem(filepath)
    local name = filepath:match("[^/\\]+$") or ""
    return name:gsub("%.[^.]+$", "")
end

--[[
    获取路径组件数量
    @param filepath string 文件路径
    @return number 组件数量
]]
function _M.parts(filepath)
    local count = 0
    for _ in filepath:gmatch("[^/\\]+") do
        count = count + 1
    end
    return count
end

--------------------------------------------------------------------------------
-- 模块导出
--------------------------------------------------------------------------------

return _M

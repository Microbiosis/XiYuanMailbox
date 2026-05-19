--[[
XiYuanPaths.lua - XiYuan Mailbox 路径处理模块

汐源邮箱 - 潮汐之源，连接无限

本模块提供完整的跨平台路径处理功能，包括：
- 路径规范化与操作
- 目录遍历
- 文件系统查询
- 用户目录展开
- 临时文件处理
]]

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

--- XiYuanPaths 路径处理类
-- @type XiYuanPaths
local XiYuanPaths = {}
XiYuanPaths.__index = XiYuanPaths

------------------------------------------------------------------------------
-- 依赖模块
------------------------------------------------------------------------------

-- 跨平台 stderr 静默重定向 (消除硬编码 2>/dev/null)
-- Source: AGENTS.md §2.1 — 禁止 Unix 重定向在 Windows 命令上
local function rd_null()
    if package.config:sub(1,1) == "\\" then return ">NUL 2>&1" end
    return ">/dev/null 2>&1"
end

local type = type
local pairs = pairs
local ipairs = ipairs
local tostring = tostring
local pcall = pcall
local table = table
local string = string
local io = io
local os = os
local math = math

------------------------------------------------------------------------------
-- 平台检测
------------------------------------------------------------------------------ @en Get OS

--- 获取当前操作系统 @en Get OS
-- @function get_os @en Get OS
-- @treturn string windows|macos|linux|unix|unknown @en Get OS
function XiYuanPaths.get_os()
    -- 尝试 uname（Unix-like 环境），pcall 保护因平台不支持 popen
    local handle
    if io.popen then
        local ok, h = pcall(io.popen, "uname -s " .. rd_null())
        if ok and h then handle = h end
    end
    if handle then
        local platform = handle:read("*l")
        handle:close()
        if platform then
            platform = string.lower(platform)
            if platform == "darwin" then
                return "macos"
            elseif platform == "windows" or platform == "mingw" or platform == "msys" then
                return "windows"
            elseif platform == "linux" then
                return "linux"
            elseif platform == "freebsd" then
                return "unix"
            end
            return "unix"
        end
    end
    -- 回退：环境变量检测（零外部命令依赖）
    if os.getenv("WINDIR") or os.getenv("SYSTEMROOT") then
        return "windows"
    end
    local home = os.getenv("HOME") or ""
    if home:match("^/Users/") then
        return "macos"
    end
    return "linux"
end

-- 缓存 OS 检测结果（避免重复 io.popen）
local _cached_os = nil

--- 检查是否为 Windows @en Is Windows
-- @function is_windows @en Is Windows
-- @treturn boolean 是否为 Windows @en Is Windows
function XiYuanPaths.is_windows()
    if not _cached_os then _cached_os = XiYuanPaths.get_os() end
    return _cached_os == "windows"
end

--- 检查是否为 macOS @en Is macOS
-- @function is_macos @en Is macOS
-- @treturn boolean 是否为 macOS @en Is macOS
function XiYuanPaths.is_macos()
    if not _cached_os then _cached_os = XiYuanPaths.get_os() end
    return _cached_os == "macos"
end

--- 检查是否为 Linux @en Is Linux
-- @function is_linux @en Is Linux
-- @treturn boolean 是否为 Linux @en Is Linux
function XiYuanPaths.is_linux()
    if not _cached_os then _cached_os = XiYuanPaths.get_os() end
    return _cached_os == "linux"
end

--- 检查是否为 Unix 系统 @en Is Unix
-- @function is_unix @en Is Unix
-- @treturn boolean 是否为 Unix 系统 @en Is Unix
function XiYuanPaths.is_unix()
    if not _cached_os then _cached_os = XiYuanPaths.get_os() end
    return _cached_os == "linux" or _cached_os == "macos" or _cached_os == "unix"
end

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- 路径分隔符
XiYuanPaths.SEP = package.config:sub(1, 1)

--- Windows 分隔符
XiYuanPaths.SEP_WINDOWS = "\\"

--- Unix 分隔符
XiYuanPaths.SEP_UNIX = "/"

--- 路径列表分隔符 (Windows 使用分号，Unix 使用冒号)
XiYuanPaths.PATH_LIST_SEP = XiYuanPaths.is_windows() and ";" or ":"

--- 换行符
XiYuanPaths.NEWLINE = XiYuanPaths.is_windows() and "\r\n" or "\n"

------------------------------------------------------------------------------
-- 路径分隔符操作
------------------------------------------------------------------------------

--- 规范化路径分隔符
-- @function normalize_sep
-- @tparam string path 路径
-- @tparam[opt] string sep 目标分隔符
-- @treturn string 规范化后的路径
function XiYuanPaths.normalize_sep(path, sep)
    if path == nil then
        return ""
    end

    sep = sep or XiYuanPaths.SEP

    if sep == "/" then
        return (string.gsub(path, "\\", "/"))
    else
        return (string.gsub(path, "/", "\\"))
    end
end

--- 统一为正斜杠
-- @function to_forward_slash
-- @tparam string path 路径
-- @treturn string 统一后的路径
function XiYuanPaths.to_forward_slash(path)
    return XiYuanPaths.normalize_sep(path, "/")
end

--- 统一为反斜杠
-- @function to_back_slash
-- @tparam string path 路径
-- @treturn string 统一后的路径
function XiYuanPaths.to_back_slash(path)
    return XiYuanPaths.normalize_sep(path, "\\")
end

------------------------------------------------------------------------------
-- 基础路径操作
------------------------------------------------------------------------------

--- 规范化路径 @en Normalize path
-- @function normalize @en Normalize path
-- @tparam string path 路径 @en Normalize path
-- @treturn string 规范化后的路径 @en Normalize path
function XiYuanPaths.normalize(path)
    if path == nil then
        return ""
    end

    -- 统一分隔符
    path = XiYuanPaths.to_forward_slash(path)

    -- Windows 驱动器号处理
    local drive = path:match("^([A-Za-z]:)")
    if drive then
        path = path:sub(2)
    end

    -- 移除多余的分隔符
    path = path:gsub("//+", "/")

    -- 移除末尾的分隔符 (保留根路径)
    if path ~= "/" then
        path = path:gsub("/+$", "")
    end

    return (drive or "") .. path
end

--- 获取目录部分 @en Get directory name
-- @function dirname @en Get directory name
-- @tparam string path 路径 @en Get directory name
-- @treturn string 目录部分 @en Get directory name
function XiYuanPaths.dirname(path)
    if path == nil or path == "" then
        return "."
    end

    path = XiYuanPaths.normalize(path)

    -- Windows 驱动器号根目录
    if path:match("^[A-Za-z]:/?$") then
        return path
    end

    local dir = path:match("^(.+)/")
    return dir or "."
end

--- 获取文件名部分 @en Get basename
-- @function basename @en Get basename
-- @tparam string path 路径 @en Get file basename
-- @tparam[opt] string ext 扩展名 (用于去除) @en Get basename
-- @treturn string 文件名部分 @en Get basename
function XiYuanPaths.basename(path, ext)
    if path == nil or path == "" then
        return ""
    end

    path = XiYuanPaths.normalize(path)

    local name = path:match("([^/]+)$") or path

    -- 去除扩展名
    if ext then
        ext = "." .. ext:gsub("^%.", "")
        if name:lower():sub(-#ext) == ext:lower() then
            name = name:sub(1, -#ext - 1)
        end
    end

    return name
end

--- 获取扩展名 @en Get extension name
-- @function extname @en Get extension name
-- @tparam string path 路径 @en Get extension name
-- @treturn string 扩展名 (包含点) @en Get extension name
function XiYuanPaths.extname(path)
    if path == nil or path == "" then
        return ""
    end

    local name = XiYuanPaths.basename(path)
    return name:match("%.[^.]+$") or ""
end

--- 连接路径 @en Join path
-- @function join @en Join path components
-- @tparam string ... 路径部分 @en Join path
-- @treturn string 连接的路径 @en Join path
function XiYuanPaths.join(...)
    local parts = {...}

    -- 过滤空部分
    local filtered = {}
    for _, part in ipairs(parts) do
        if part and part ~= "" then
            table.insert(filtered, tostring(part))
        end
    end

    if #filtered == 0 then
        return "."
    end

    local result = table.concat(filtered, "/")

    -- 规范化结果
    return XiYuanPaths.normalize(result)
end

-- 安全 io.popen 包装
local function safe_popen(cmd)
    local ok, handle = pcall(io.popen, cmd)
    if ok and handle then return handle end
    return nil
end

--- 检查是否为绝对路径
-- @function is_absolute @en Check if path is absolute
-- @tparam string path 路径
-- @treturn boolean 是否为绝对路径
function XiYuanPaths.is_absolute(path)
    if path == nil then
        return false
    end

    -- Unix 绝对路径
    if path:sub(1, 1) == "/" then
        return true
    end

    -- Windows 驱动器号
    if path:match("^[A-Za-z]:") then
        return true
    end

    return false
end

--- 检查是否为相对路径
-- @function is_relative @en Check if path is relative
-- @tparam string path 路径
-- @treturn boolean 是否为相对路径
function XiYuanPaths.is_relative(path)
    return not XiYuanPaths.is_absolute(path)
end

--- 获取相对路径
-- @function relative
-- @tparam string from 起始路径 @en Get relative path
-- @tparam string to 目标路径
-- @treturn string 相对路径
function XiYuanPaths.relative(from, to)
    if from == nil or to == nil then
        return to or ""
    end

    from = XiYuanPaths.normalize(from)
    to = XiYuanPaths.normalize(to)

    -- 分割为目录数组
    local from_parts = XiYuanPaths.split(from)
    local to_parts = XiYuanPaths.split(to)

    -- 找到公共前缀
    local common_length = 0
    local min_length = math.min(#from_parts, #to_parts)

    for i = 1, min_length do
        if from_parts[i] == to_parts[i] then
            common_length = i
        else
            break
        end
    end

    -- 构建相对路径
    local up_count = #from_parts - common_length
    local result_parts = {}

    for i = 1, up_count do
        table.insert(result_parts, "..")
    end

    for i = common_length + 1, #to_parts do
        table.insert(result_parts, to_parts[i])
    end

    if #result_parts == 0 then
        return "."
    end

    return table.concat(result_parts, "/")
end

--- 获取绝对路径
-- @function absolute
-- @tparam string path 路径 @en Convert to absolute path
-- @tparam[opt] string base 基准路径
-- @treturn string 绝对路径
function XiYuanPaths.absolute(path, base)
    if path == nil then
        return ""
    end

    if XiYuanPaths.is_absolute(path) then
        return XiYuanPaths.normalize(path)
    end

    base = base or XiYuanPaths.cwd()
    return XiYuanPaths.normalize(XiYuanPaths.join(base, path))
end

------------------------------------------------------------------------------
-- 路径展开
------------------------------------------------------------------------------

--- 展开用户目录 (~)
-- @function expand_user
-- @tparam string path 路径
-- @treturn string 展开后的路径
function XiYuanPaths.expand_user(path)
    if path == nil then
        return ""
    end

    if path:sub(1, 1) == "~" then
        local home = os.getenv("HOME") or os.getenv("USERPROFILE") or ""
        if home == "" then
            home = os.getenv("USER") or "."
        end

        -- Windows: ~user 格式
        if path:sub(2, 2) == "-" then
            local user = path:match("^~%-([%w_]+)")
            if user then
                local user_home = os.getenv("USERPROFILE") or home
                return XiYuanPaths.join(user_home, path:sub(#user + 3))
            end
        end

        path = XiYuanPaths.join(home, path:sub(2))
    end

    return XiYuanPaths.normalize(path)
end

--- 展开环境变量
-- @function expand_env
-- @tparam string path 路径
-- @tparam[opt] table env 环境变量表
-- @treturn string 展开后的路径
function XiYuanPaths.expand_env(path, env)
    if path == nil then
        return ""
    end

    env = env or os.getenv

    return (string.gsub(path, "%$([%w_]+)", function(var)
        local value = type(env) == "table" and env[var] or env(var)
        return value or ("$" .. var)
    end))
end

--- 完整展开路径 @en Expand path
-- @function expand @en Expand path
-- @tparam string path 路径 @en Expand path
-- @tparam[opt] string base 基准路径 @en Expand path
-- @treturn string 展开后的路径 @en Expand path
function XiYuanPaths.expand(path, base)
    if path == nil then
        return ""
    end

    -- 展开环境变量
    path = XiYuanPaths.expand_env(path)

    -- 展开用户目录
    path = XiYuanPaths.expand_user(path)

    -- 转为绝对路径
    path = XiYuanPaths.absolute(path, base)

    return path
end

------------------------------------------------------------------------------
-- 目录操作
------------------------------------------------------------------------------

--- 分割路径为目录数组 @en Split
-- @function split @en Split path
-- @tparam string path 路径 @en Split
-- @treturn table 目录数组 @en Split
function XiYuanPaths.split(path)
    if path == nil or path == "" then
        return {}
    end

    path = XiYuanPaths.normalize(path)

    local parts = {}
    for part in string.gmatch(path, "[^/]+") do
        table.insert(parts, part)
    end

    return parts
end

--- 获取路径层级深度
-- @function depth
-- @tparam string path 路径
-- @treturn number 深度
function XiYuanPaths.depth(path)
    local parts = XiYuanPaths.split(path)
    return #parts
end

--- 获取祖先目录
-- @function parent
-- @tparam string path 路径 @en Get parent directory path
-- @tparam[opt] number level 上移层级
-- @treturn string 祖先目录
function XiYuanPaths.parent(path, level)
    level = level or 1
    path = XiYuanPaths.normalize(path)

    for i = 1, level do
        path = XiYuanPaths.dirname(path)
        if path == "/" or path:match("^[A-Za-z]:/?$") then
            break
        end
    end

    return path
end

--- 获取路径根
-- @function root
-- @tparam string path 路径
-- @treturn string 根路径
function XiYuanPaths.root(path)
    if path == nil then
        return ""
    end

    -- Unix 根目录
    if path:sub(1, 1) == "/" then
        return "/"
    end

    -- Windows 驱动器号
    local drive = path:match("^([A-Za-z]:)")
    if drive then
        return drive .. "/"
    end

    return "."
end

--- 拼接子路径
-- @function child
-- @tparam string path 父路径
-- @tparam string ... 子路径
-- @treturn string 完整路径
function XiYuanPaths.child(path, ...)
    return XiYuanPaths.join(path, ...)
end

------------------------------------------------------------------------------
-- 文件系统查询
------------------------------------------------------------------------------

--- 检查路径是否存在 @en Check if exists
-- @function exists @en Check if path exists
-- @tparam string path 路径 @en Check if exists
-- @treturn boolean 是否存在 @en Check if exists
function XiYuanPaths.exists(path)
    if path == nil then
        return false
    end

    local file = io.open(path, "r")
    if file then
        file:close()
        return true
    end

    -- 检查目录
    local handle = safe_popen("test -d " .. "'" .. path:gsub("'", "'\\''") .. "' 2>/dev/null && echo yes || echo no")
    if handle then
        local result = handle:read("*l")
        handle:close()
        return result == "yes"
    end

    return false
end

--- 检查是否为文件
-- @function is_file @en Check if path is file
-- @tparam string path 路径
-- @treturn boolean 是否为文件
function XiYuanPaths.is_file(path)
    if path == nil then
        return false
    end

    local file = io.open(path, "r")
    if file then
        file:close()
        return true
    end
    return false
end

--- 检查是否为目录
-- @function is_dir
-- @tparam string path 路径
-- @tparam[opt] boolean strict 严格模式
-- @treturn boolean 是否为目录
function XiYuanPaths.is_dir(path, strict)
    if path == nil then
        return false
    end

    -- 尝试 lfs (LuaFileSystem) 优先
    local ok_lfs, lfs = pcall(require, "lfs")
    if ok_lfs and lfs and lfs.attributes then
        local attr = lfs.attributes(path)
        if attr then
            return attr.mode == "directory"
        end
    end

    -- io.popen 降级（函数存在但调用可能抛 "not supported"）
    if XiYuanPaths.is_windows() then
        local ok, handle = pcall(io.popen,'if exist "' .. path:gsub('"', '""') .. '\\" (echo yes) else (echo no)')
        if ok and handle then
            local result = handle:read("*l")
            handle:close()
            if result == "yes" then return true end
        end
    else
        local ok, handle = pcall(io.popen,"test -d " .. "'" .. path:gsub("'", "'\\''") .. "' 2>/dev/null && echo yes || echo no")
        if ok and handle then
            local result = handle:read("*l")
            handle:close()
            if result == "yes" then return true end
        end
    end

    -- 最终降级：基于路径特征判断（无 popen/lfs 时的启发式）
    if path == "." or path == ".." then return true end
    -- 以路径分隔符结尾 → 目录
    if path:match("[/\\]$") then return true end
    -- 有明显文件扩展名 → 可能是文件
    if path:match("%.[%w]+$") and not path:match("[/\\]%.[/\\]?$") then
        return false
    end
    -- 无扩展名 → 可能是目录
    if not path:match("[/\\]?[^/\\]+%.[^/\\]+$") then
        return true
    end
    return false
end

--- 获取文件大小
-- @function size @en Get file size
-- @tparam string path 文件路径
-- @treturn number 文件大小 (字节)
function XiYuanPaths.size(path)
    if path == nil or not XiYuanPaths.is_file(path) then
        return 0
    end

    if XiYuanPaths.is_windows() then
        local handle = safe_popen('dir /a "' .. path .. '" 2>nul')
        if handle then
            local result = handle:read("*l")
            handle:close()
            local size = result:match("%d+,%d+,%d+,%s+(%d+)")
            if size then
                return tonumber(size) or 0
            end
        end
    elseif XiYuanPaths.is_macos() then
        -- macOS BSD stat: -f %z (GNU stat 的 -c 参数在 macOS 上不存在)
        local handle = safe_popen("stat -f %z " .. "'" .. path:gsub("'", "'\\''") .. "'")
        if handle then
            local result = handle:read("*l")
            handle:close()
            return tonumber(result) or 0
        end
    else
        -- Linux/Android: GNU stat
        local handle = safe_popen("stat -c %s " .. "'" .. path:gsub("'", "'\\''") .. "'")
        if handle then
            local result = handle:read("*l")
            handle:close()
            return tonumber(result) or 0
        end
    end

    return 0
end

--- 获取文件修改时间
-- @function mtime @en Get modification time
-- @tparam string path 文件路径
-- @treturn number 修改时间戳
function XiYuanPaths.mtime(path)
    if path == nil then
        return 0
    end

    if XiYuanPaths.is_windows() then
        local handle = safe_popen('for %I in ("' .. path .. '") do @echo %~tI')
        if handle then
            local datestr = handle:read("*l")
            handle:close()
            if datestr then
                -- 解析 Windows dir 输出格式: "MM/DD/YYYY HH:MM" 或 "YYYY-MM-DD HH:MM"
                local y, m, d, h, min = datestr:match("(%d+)[-/](%d+)[-/](%d+)%s+(%d+):(%d+)")
                if y and m and d then
                    y, m, d, h, min = tonumber(y), tonumber(m), tonumber(d), tonumber(h), tonumber(min)
                    if y < 100 then y = y + 2000 end
                    return os.time({ year = y, month = m, day = d, hour = h or 0, min = min or 0 })
                end
            end
            return os.time()
        end
    elseif XiYuanPaths.is_macos() then
        -- macOS BSD stat: -f %m = mtime (epoch seconds), 替代 GNU stat -c %Y
        local handle = safe_popen("stat -f %m " .. "'" .. path:gsub("'", "'\\''") .. "'")
        if handle then
            local result = handle:read("*l")
            handle:close()
            return tonumber(result) or 0
        end
    else
        -- Linux/Android: GNU stat
        local handle = safe_popen("stat -c %Y " .. "'" .. path:gsub("'", "'\\''") .. "'")
        if handle then
            local result = handle:read("*l")
            handle:close()
            return tonumber(result) or 0
        end
    end

    return 0
end

------------------------------------------------------------------------------
-- 目录遍历
------------------------------------------------------------------------------

--- 列出目录内容
-- @function list
-- @tparam string path 目录路径
-- @tparam[opt] boolean recursive 是否递归 @en List directory contents
-- @tparam[opt] function filter 过滤函数
-- @treturn table 文件列表
function XiYuanPaths.list(path, recursive, filter)
    if path == nil then
        return {}
    end

    path = XiYuanPaths.normalize(path)

    if not XiYuanPaths.is_dir(path) then
        return {}
    end

    local results = {}

    if XiYuanPaths.is_windows() then
        local cmd = recursive and "dir /s /b /a:-d " or "dir /b /a:-d "
        local handle = safe_popen(cmd .. '"' .. path .. '" 2>nul')
        if handle then
            for line in handle:lines() do
                if line and line ~= "" then
                    local entry = XiYuanPaths.normalize(line)
                    if not filter or filter(entry) then
                        table.insert(results, entry)
                    end
                end
            end
            handle:close()
        end
    else
        local cmd = recursive and "find " or "ls -1p "
        local handle = safe_popen(cmd .. "'" .. path:gsub("'", "'\\''") .. "' 2>/dev/null")
        if handle then
            for line in handle:lines() do
                if line and line ~= "" and line ~= path then
                    local entry = XiYuanPaths.normalize(line)
                    if not filter or filter(entry) then
                        table.insert(results, entry)
                    end
                end
            end
            handle:close()
        end
    end

    return results
end

--- 列出所有文件
-- @function files
-- @tparam string path 目录路径
-- @tparam[opt] boolean recursive 是否递归
-- @treturn table 文件列表
function XiYuanPaths.files(path, recursive)
    return XiYuanPaths.list(path, recursive, function(p)
        return XiYuanPaths.is_file(p)
    end)
end

--- 列出所有目录
-- @function dirs
-- @tparam string path 目录路径
-- @tparam[opt] boolean recursive 是否递归
-- @treturn table 目录列表
function XiYuanPaths.dirs(path, recursive)
    return XiYuanPaths.list(path, recursive, function(p)
        return XiYuanPaths.is_dir(p)
    end)
end

--- 按扩展名列出文件
-- @function files_by_ext
-- @tparam string path 目录路径
-- @tparam string ext 扩展名 (不含点)
-- @tparam[opt] boolean recursive 是否递归
-- @treturn table 文件列表
function XiYuanPaths.files_by_ext(path, ext, recursive)
    ext = ext and ("." .. ext:gsub("^%.", "")) or ""

    return XiYuanPaths.list(path, recursive, function(p)
        if not XiYuanPaths.is_file(p) then
            return false
        end
        return XiYuanPaths.extname(p):lower() == ext:lower()
    end)
end

------------------------------------------------------------------------------
-- 用户目录
------------------------------------------------------------------------------ @en Get home directory

--- 获取用户目录 @en Get home directory
-- @function home @en Get home directory
-- @treturn string 用户目录路径 @en Get home directory
function XiYuanPaths.home()
    local home = os.getenv("HOME") or os.getenv("USERPROFILE") or ""
    if home == "" then
        home = os.getenv("USER") or "."
    end
    return XiYuanPaths.normalize(home)
end

--- 获取配置目录 @en Get config directory
-- @function config_dir @en Get config directory
-- @treturn string 配置目录路径 @en Get config directory
function XiYuanPaths.config_dir()
    if XiYuanPaths.is_windows() then
        return os.getenv("APPDATA") or XiYuanPaths.join(XiYuanPaths.home(), "AppData", "Roaming")
    elseif XiYuanPaths.is_macos() then
        return XiYuanPaths.join(XiYuanPaths.home(), "Library", "Preferences")
    else
        return os.getenv("XDG_CONFIG_HOME") or XiYuanPaths.join(XiYuanPaths.home(), ".config")
    end
end

--- 获取数据目录 @en Get data directory
-- @function data_dir @en Get data directory
-- @treturn string 数据目录路径 @en Get data directory
function XiYuanPaths.data_dir()
    if XiYuanPaths.is_windows() then
        return os.getenv("LOCALAPPDATA") or XiYuanPaths.join(XiYuanPaths.home(), "AppData", "Local")
    elseif XiYuanPaths.is_macos() then
        return XiYuanPaths.join(XiYuanPaths.home(), "Library", "Application Support")
    else
        return os.getenv("XDG_DATA_HOME") or XiYuanPaths.join(XiYuanPaths.home(), ".local", "share")
    end
end

--- 获取缓存目录 @en Get cache directory
-- @function cache_dir @en Get cache directory
-- @treturn string 缓存目录路径 @en Get cache directory
function XiYuanPaths.cache_dir()
    if XiYuanPaths.is_windows() then
        return os.getenv("LOCALAPPDATA") or XiYuanPaths.join(XiYuanPaths.home(), "AppData", "Local", "Cache")
    elseif XiYuanPaths.is_macos() then
        return XiYuanPaths.join(XiYuanPaths.home(), "Library", "Caches")
    else
        return os.getenv("XDG_CACHE_HOME") or XiYuanPaths.join(XiYuanPaths.home(), ".cache")
    end
end

--- 获取临时目录 @en Get temp directory
-- @function temp_dir @en Get temp directory
-- @treturn string 临时目录路径 @en Get temp directory
function XiYuanPaths.temp_dir()
    local tmp = os.getenv("TMPDIR") or os.getenv("TMP") or os.getenv("TEMP")
    if tmp then
        return XiYuanPaths.normalize(tmp)
    end

    if XiYuanPaths.is_windows() then
        local sysroot = os.getenv("SYSTEMROOT")
        return (sysroot and sysroot .. "\\Temp") or "C:\\Windows\\Temp"
    else
        return "/tmp"
    end
end

--- 获取应用程序数据目录 @en Get app directory
-- @function app_dir @en Get app directory
-- @tparam[opt] string app_name 应用名称 @en Get app directory
-- @treturn string 应用数据目录路径 @en Get app directory
function XiYuanPaths.app_dir(app_name)
    app_name = app_name or "XiYuanMailbox"
    return XiYuanPaths.join(XiYuanPaths.data_dir(), app_name)
end

--- 获取应用程序配置目录
-- @function app_config_dir
-- @tparam[opt] string app_name 应用名称
-- @treturn string 应用配置目录路径
function XiYuanPaths.app_config_dir(app_name)
    app_name = app_name or "XiYuanMailbox"
    return XiYuanPaths.join(XiYuanPaths.config_dir(), app_name)
end

--- 获取应用程序缓存目录
-- @function app_cache_dir
-- @tparam[opt] string app_name 应用名称
-- @treturn string 应用缓存目录路径
function XiYuanPaths.app_cache_dir(app_name)
    app_name = app_name or "XiYuanMailbox"
    return XiYuanPaths.join(XiYuanPaths.cache_dir(), app_name)
end

------------------------------------------------------------------------------
-- 临时文件
------------------------------------------------------------------------------

--- 创建临时文件
-- @function temp_file
-- @tparam[opt] string prefix 文件名前缀
-- @tparam[opt] string suffix 文件名后缀
-- @treturn string|nil 临时文件路径
-- @treturn string|nil 错误信息
function XiYuanPaths.temp_file(prefix, suffix)
    prefix = prefix or "tmp_"
    suffix = suffix or ""
    local temp_dir = XiYuanPaths.temp_dir()
    math.randomseed(os.time())

    -- 重试直到找到不存在的文件名
    for _ = 1, 100 do
        local random = string.format("%08x", math.random(0, 0xFFFFFFFF))
        local name = prefix .. random .. suffix
        local path = XiYuanPaths.join(temp_dir, name)

        -- 如果文件不存在，创建它
        local file, err = io.open(path, "w")
        if file then
            file:close()
            return path
        end

        -- 如果是其他错误（如权限问题），返回错误
        if err and err:find("Permission denied") then
            return nil, err
        end

        -- 否则继续尝试
    end

    return nil, "Failed to create temp file after 100 attempts"
end

--- 创建临时目录
-- @function temp_dir
-- @tparam[opt] string prefix 目录名前缀
-- @treturn string|nil 临时目录路径
-- @treturn string|nil 错误信息
function XiYuanPaths.make_temp_dir(prefix)
    prefix = prefix or "xiyuan_"
    local temp_dir = XiYuanPaths.temp_dir()

    -- 尝试创建目录，最多 10 次
    for i = 1, 10 do
        math.randomseed(os.time() + i)
        local random = string.format("%08x", math.random(0, 0xFFFFFFFF))
        local name = prefix .. random
        local path = XiYuanPaths.join(temp_dir, name)

        if XiYuanPaths.is_unix() then
            local cmd = "mkdir -p " .. "'" .. path:gsub("'", "'\\''") .. "'"
            local ok = os.execute(cmd)
            if ok then
                return path
            end
        else
            local ok, err = os.execute("mkdir \"" .. path .. "\"")
            if ok then
                return path
            end
        end
    end

    return nil, "Failed to create temporary directory after 10 attempts"
end

------------------------------------------------------------------------------
-- 工作目录
------------------------------------------------------------------------------ @en Get current working directory

--- 获取当前工作目录 @en Get current working directory
-- @function cwd @en Get current working directory
-- @treturn string 当前工作目录 @en Get current working directory
function XiYuanPaths.cwd()
    -- 方法 1: 尝试 io.popen（可能函数存在但调用时抛 "not supported"）
    local handle
    if XiYuanPaths.is_windows() then
        local ok = pcall(function() handle = safe_popen("cd 2>nul") end)
        if ok and handle then
            local result = handle:read("*l")
            handle:close()
            if result then
                return XiYuanPaths.normalize(result)
            end
        end
    else
        local ok = pcall(function() handle = safe_popen("pwd 2>/dev/null") end)
        if ok and handle then
            local result = handle:read("*l")
            handle:close()
            if result then
                return XiYuanPaths.normalize(result)
            end
        end
    end
    -- 方法 2: os.execute 重定向到临时文件（popen 不可用时的回退）
    local tmpname = os.tmpname()
    local tmp_cmd
    if XiYuanPaths.is_windows() then
        tmp_cmd = 'cd > "' .. tmpname .. '" 2>nul'
    else
        tmp_cmd = 'pwd > "' .. tmpname .. '" 2>/dev/null'
    end
    local exit_code = os.execute(tmp_cmd)
    if exit_code == 0 or exit_code == true then
        local f = io.open(tmpname, "r")
        if f then
            local result = f:read("*l")
            f:close()
            os.remove(tmpname)
            if result and #result > 0 then
                return XiYuanPaths.normalize(result)
            end
        end
    end

    -- 方法 3: 环境变量降级
    local pwd = os.getenv("PWD")
    if pwd then return XiYuanPaths.normalize(pwd) end
    if XiYuanPaths.is_windows() then
        local cd = os.getenv("CD") or os.getenv("=C:")
        if cd then return XiYuanPaths.normalize(cd) end
    end
    -- 方法 4: 最后降级
    return "."
end

--- 切换工作目录 @en Change directory
-- @function chdir @en Change directory
-- @tparam string path 目标目录 @en Change directory
-- @treturn boolean 是否成功 @en Change directory
function XiYuanPaths.chdir(path)
    if path == nil then
        return false
    end

    local ok, err
    if XiYuanPaths.is_windows() then
        ok, err = os.execute("cd /d \"" .. path .. "\" 2>nul")
    else
        ok, err = os.execute("cd \"" .. path .. "\" 2>/dev/null")
    end

    return ok == 0 or ok == true
end

------------------------------------------------------------------------------
-- 路径比较
------------------------------------------------------------------------------

--- 检查两个路径是否相同
-- @function same
-- @tparam string path1 路径1
-- @tparam string path2 路径2
-- @treturn boolean 是否相同
function XiYuanPaths.same(path1, path2)
    if path1 == nil or path2 == nil then
        return path1 == path2
    end

    path1 = XiYuanPaths.normalize(path1)
    path2 = XiYuanPaths.normalize(path2)

    return path1 == path2
end

--- 检查路径是否在指定目录内
-- @function inside
-- @tparam string path 目标路径
-- @tparam string container 容器目录
-- @treturn boolean 是否在目录内
function XiYuanPaths.inside(path, container)
    if path == nil or container == nil then
        return false
    end

    path = XiYuanPaths.normalize(path)
    container = XiYuanPaths.normalize(container)

    -- 确保 container 以 / 结尾
    if container ~= "/" and not container:match("/$") then
        container = container .. "/"
    end

    return path == container or path:sub(1, #container) == container
end

--- 获取路径差异
-- @function diff
-- @tparam string path1 路径1 @en Diff
-- @tparam string path2 路径2
-- @treturn string 差异描述
function XiYuanPaths.diff(path1, path2)
    if path1 == nil and path2 == nil then
        return "both nil"
    elseif path1 == nil then
        return "path1 nil, path2: " .. path2
    elseif path2 == nil then
        return "path1: " .. path1 .. ", path2 nil"
    end

    path1 = XiYuanPaths.normalize(path1)
    path2 = XiYuanPaths.normalize(path2)

    if path1 == path2 then
        return "same"
    end

    local parts1 = XiYuanPaths.split(path1)
    local parts2 = XiYuanPaths.split(path2)

    local common = 0
    for i = 1, math.min(#parts1, #parts2) do
        if parts1[i] == parts2[i] then
            common = i
        else
            break
        end
    end

    if common == 0 then
        return "different roots: " .. (parts1[1] or ".") .. " vs " .. (parts2[1] or ".")
    end

    local diff1 = table.concat(parts1, "/", common + 1)
    local diff2 = table.concat(parts2, "/", common + 1)

    return "diverged: " .. diff1 .. " vs " .. diff2
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanPaths

--[[
    XYuan Core - 路径工具模块
    提供跨平台的文件路径操作功能
]]

local _M = {
    _VERSION = "2.0.0",
}

--------------------------------------------------------------------------------
-- 平台检测
--------------------------------------------------------------------------------

local SEP = package.config:sub(1, 1)  -- 路径分隔符
local IS_WINDOWS = SEP == "\\"

_M.SEP = SEP
_M.IS_WINDOWS = IS_WINDOWS

--------------------------------------------------------------------------------
-- 路径分隔符常量
--------------------------------------------------------------------------------

_M.PATH_SEP = SEP  -- 路径分隔符
_M.PATH_LIST_SEP = ";"  -- 路径列表分隔符（Unix 上是 ":"，Windows 上是 ";"）
if SEP == "/" then
    _M.PATH_LIST_SEP = ":"
end

--------------------------------------------------------------------------------
-- 系统目录
--------------------------------------------------------------------------------

local function get_env(name, default)
    local value = os.getenv(name)
    return value or default
end

-- 用户主目录
_M.HOME = get_env("HOME") or get_env("USERPROFILE") or os.getenv("HOMEPATH") or "/tmp"

-- 用户配置目录
_M.CONFIG_HOME = get_env("XDG_CONFIG_HOME") or
                 (IS_WINDOWS and get_env("APPDATA")) or
                 (_M.HOME .. SEP .. ".config")

-- 用户数据目录
_M.DATA_HOME = get_env("XDG_DATA_HOME") or
               (IS_WINDOWS and get_env("LOCALAPPDATA")) or
               (_M.HOME .. SEP .. ".local" .. SEP .. "share")

-- 用户缓存目录
_M.CACHE_HOME = get_env("XDG_CACHE_HOME") or
                (_M.HOME .. SEP .. ".cache")

-- 临时目录
_M.TMP_DIR = get_env("TMP") or get_env("TEMP") or "/tmp"

--------------------------------------------------------------------------------
-- 项目目录
--------------------------------------------------------------------------------

-- 获取脚本所在目录
local function get_script_dir()
    local info = debug.getinfo(1, "S")
    if info then
        local path = info.source:match("^@(.*)$")
        if path then
            return path:gsub("[\\/][^\\/]+$", ""), path
        end
    end
    return nil, nil
end

-- 检测项目根目录
local function detect_project_root()
    -- 先尝试从脚本位置推断
    local script_dir, script_path = get_script_dir()
    if script_dir then
        -- 检查是否是 bin 目录
        if script_path:match("[\\/]bin[\\/]") then
            return script_dir:gsub("[\\/]bin$", "")
        end
        -- 检查是否有 VERSION 文件
        local test_path = script_dir .. SEP .. "VERSION"
        local f = io.open(test_path, "r")
        if f then
            f:close()
            return script_dir
        end
    end
    return nil
end

_M.PROJECT_ROOT = detect_project_root() or _M.HOME .. SEP .. ".xiyuan"

-- 项目子目录
_M.BIN_DIR = _M.PROJECT_ROOT .. SEP .. "bin"
_M.SRC_DIR = _M.PROJECT_ROOT .. SEP .. "src"
_M.CFG_DIR = _M.PROJECT_ROOT .. SEP .. "config"
_M.DATA_DIR = _M.PROJECT_ROOT .. SEP .. "data"
_M.LIB_DIR = _M.PROJECT_ROOT .. SEP .. "lib"

-- 用户数据目录
_M.USER_DIR = _M.HOME .. SEP .. ".xiyuan"
_M.USER_DATA_DIR = _M.USER_DIR .. SEP .. "data"
_M.USER_CACHE_DIR = _M.USER_DIR .. SEP .. "cache"
_M.USER_LOG_DIR = _M.USER_DIR .. SEP .. "log"

--------------------------------------------------------------------------------
-- 内部函数
--------------------------------------------------------------------------------

local function normalize_sep(path)
    return path:gsub("/", SEP):gsub("\\+", "\\")
end

local function split_path(path)
    local parts = {}
    for part in path:gmatch("[^" .. SEP .. "]+") do
        table.insert(parts, part)
    end
    return parts
end

--------------------------------------------------------------------------------
-- 基础路径操作
--------------------------------------------------------------------------------

--[[
    连接路径片段
    @param ... string 路径片段
    @return string
]]
function _M.join(...)
    local args = {...}
    if #args == 0 then
        return ""
    end

    local result = tostring(args[1]) or ""
    for i = 2, #args do
        local part = tostring(args[i]) or ""
        if part == "" then
            goto continue
        end

        -- 处理绝对路径
        if part:match("^" .. SEP) then
            result = part
        else
            -- 移除末尾分隔符
            result = result:gsub("[" .. SEP .. "]+$", "")
            -- 添加分隔符（如果需要）
            if result ~= "" and not result:match("[" .. SEP .. "]+$") then
                result = result .. SEP
            end
            result = result .. part
        end

        ::continue::
    end

    return normalize_sep(result)
end

--[[
    获取父目录
    @param path string 路径
    @return string
]]
function _M.dirname(path)
    if not path then return nil end
    path = normalize_sep(path)
    local parts = split_path(path)
    if #parts <= 1 then
        return path:match("^" .. SEP) and SEP or "."
    end
    table.remove(parts)
    return normalize_sep(table.concat(parts, SEP))
end

--[[
    获取文件名
    @param path string 路径
    @return string
]]
function _M.basename(path)
    if not path then return nil end
    path = normalize_sep(path)
    local parts = split_path(path)
    return parts[#parts] or ""
end

--[[
    获取文件名（不含扩展名）
    @param path string 路径
    @return string
]]
function _M.basename_noext(path)
    if not path then return nil end
    local name = _M.basename(path)
    return name:gsub("%.[^.]+$", ""), name:match("%.([^.]+)$")
end

--[[
    获取扩展名
    @param path string 路径
    @return string
]]
function _M.extname(path)
    if not path then return nil end
    return path:match("%.([^.]+)$")
end

--------------------------------------------------------------------------------
-- 路径规范化
--------------------------------------------------------------------------------

--[[
    规范化路径
    - 解析 .. 和 .
    - 移除多余的 / 或 \
    @param path string 路径
    @return string
]]
function _M.normalize(path)
    if not path then return nil end
    path = normalize_sep(path)

    -- 处理空路径
    if path == "" then
        return "."
    end

    -- 分割路径
    local parts = split_path(path)

    -- 处理绝对路径
    local is_absolute = path:match("^" .. SEP)
    local is_windows_drive = path:match("^[A-Za-z]:")
    local drive = ""
    if is_windows_drive then
        drive = path:match("^([A-Za-z]:)")
        parts = split_path(path:gsub("^[A-Za-z]:", ""))
        is_absolute = true
    end

    -- 处理路径片段
    local result = {}
    for _, part in ipairs(parts) do
        if part == "." then
            -- 忽略
        elseif part == ".." then
            local last = result[#result]
            if last and last ~= ".." then
                table.remove(result)
            elseif not is_absolute then
                table.insert(result, part)
            end
        else
            table.insert(result, part)
        end
    end

    -- 重建路径
    local normalized = table.concat(result, SEP)
    if is_windows_drive then
        return drive .. (normalized == "" and SEP or normalized)
    elseif is_absolute then
        return SEP .. normalized
    else
        return normalized == "" and "." or normalized
    end
end

--[[
    将路径转换为绝对路径
    @param path string 路径
    @param base string 基准路径（可选，默认当前目录）
    @return string
]]
function _M.abs(path, base)
    if not path then return nil end
    path = normalize_sep(path)

    -- 已经是绝对路径
    if path:match("^" .. SEP) or path:match("^[A-Za-z]:") then
        return _M.normalize(path)
    end

    base = base or _M.HOME
    return _M.normalize(_M.join(base, path))
end

--[[
    将绝对路径转换为相对路径
    @param path string 绝对路径
    @param base string 基准路径
    @return string
]]
function _M.rel(path, base)
    if not path or not base then return path end
    path = _M.abs(path)
    base = _M.abs(base)

    -- 确保都有相同的前缀
    if path:sub(1, #base) ~= base then
        return path
    end

    local rel = path:sub(#base + 1)
    return rel:gsub("^[" .. SEP .. "]+", "")
end

--------------------------------------------------------------------------------
-- 路径判断
--------------------------------------------------------------------------------

--[[
    检查路径是否是绝对路径
    @param path string 路径
    @return boolean
]]
function _M.is_abs(path)
    if not path then return false end
    return path:match("^" .. SEP) ~= nil or path:match("^[A-Za-z]:") ~= nil
end

--[[
    检查路径是否是相对路径
    @param path string 路径
    @return boolean
]]
function _M.is_rel(path)
    return not _M.is_abs(path)
end

--[[
    检查路径是否存在
    @param path string 路径
    @return boolean
]]
function _M.exists(path)
    if not path then return false end
    local f = io.open(normalize_sep(path), "r")
    if f then
        f:close()
        return true
    end
    return false
end

--[[
    检查是否是目录
    @param path string 路径
    @return boolean
]]
function _M.is_dir(path)
    if not path then return false end
    -- 使用 lfs 如果可用
    local lfs = rawget(_G, "lfs") or rawget(_G, "xiyuan") and rawget(_G.xiyuan, "lfs")
    if lfs and lfs.attributes then
        local attr = lfs.attributes(normalize_sep(path))
        return attr and attr.mode == "directory"
    end
    -- 回退：检查末尾斜杠
    return path:match("[\\/]$") ~= nil
end

--[[
    检查是否是文件
    @param path string 路径
    @return boolean
]]
function _M.is_file(path)
    if not path then return false end
    return _M.exists(path) and not _M.is_dir(path)
end

--------------------------------------------------------------------------------
-- 路径操作
--------------------------------------------------------------------------------

--[[
    确保目录存在
    @param path string 目录路径
    @return boolean 是否成功
]]
function _M.mkdir(path)
    if not path then return false end
    path = normalize_sep(path)

    -- 使用 lfs 如果可用
    local lfs = rawget(_G, "lfs") or rawget(_G, "xiyuan") and rawget(_G.xiyuan, "lfs")
    if lfs and lfs.mkdir then
        local ok, err = lfs.mkdir(path)
        return ok, err
    end

    -- 回退：使用 shell 命令
    local cmd
    if IS_WINDOWS then
        cmd = 'mkdir "' .. path .. '" 2>nul'
    else
        cmd = 'mkdir -p "' .. path .. '"'
    end
    local handle = io.popen(cmd)
    if handle then
        handle:close()
        return true
    end
    return false
end

--[[
    确保父目录存在
    @param path string 文件路径
    @return boolean
]]
function _M.mkdir_parent(path)
    local parent = _M.dirname(path)
    if parent and parent ~= "." then
        return _M.mkdir(parent)
    end
    return true
end

--[[
    创建临时文件路径
    @param prefix string 前缀（可选）
    @return string
]]
function _M.temp(prefix)
    prefix = prefix or "xiyuan"
    local name = string.format("%s_%s_%d.tmp", prefix, os.date("%Y%m%d%H%M%S"), math.random(1000, 9999))
    return _M.join(_M.TMP_DIR, name)
end

--[[
    创建临时目录路径
    @param prefix string 前缀（可选）
    @return string
]]
function _M.temp_dir(prefix)
    prefix = prefix or "xiyuan"
    local name = string.format("%s_%s_%d", prefix, os.date("%Y%m%d%H%M%S"), math.random(1000, 9999))
    return _M.join(_M.TMP_DIR, name)
end

--------------------------------------------------------------------------------
-- 路径列表
--------------------------------------------------------------------------------

--[[
    获取路径列表分隔符
    @return string
]]
function _M.list_sep()
    return _M.PATH_LIST_SEP
end

--[[
    分割路径列表
    @param path_list string 路径列表
    @return table
]]
function _M.split_list(path_list)
    if not path_list then return {} end
    local parts = {}
    for part in path_list:gmatch("[^" .. _M.PATH_LIST_SEP .. "]+") do
        table.insert(parts, part)
    end
    return parts
end

--[[
    合并路径列表
    @param paths table 路径数组
    @return string
]]
function _M.join_list(paths)
    return table.concat(paths, _M.PATH_LIST_SEP)
end

--------------------------------------------------------------------------------
-- 文件扩展名操作
--------------------------------------------------------------------------------

--[[
    替换扩展名
    @param path string 路径
    @param new_ext string 新扩展名（含或不加 .）
    @return string
]]
function _M.replace_ext(path, new_ext)
    if not path then return nil end
    new_ext = new_ext or ""
    if new_ext ~= "" and new_ext:sub(1, 1) ~= "." then
        new_ext = "." .. new_ext
    end
    return path:gsub("%.[^.]+$", "") .. new_ext
end

--[[
    添加扩展名
    @param path string 路径
    @param ext string 扩展名
    @return string
]]
function _M.add_ext(path, ext)
    if not path then return nil end
    ext = ext or ""
    if ext ~= "" and ext:sub(1, 1) ~= "." then
        ext = "." .. ext
    end
    return path .. ext
end

--------------------------------------------------------------------------------
-- 路径匹配
--------------------------------------------------------------------------------

--[[
    通配符匹配
    @param pattern string 通配符模式（如 "*.txt", "test?.lua"）
    @param path string 路径
    @return boolean
]]
function _M.match(pattern, path)
    if not pattern or not path then return false end
    -- 将通配符转换为 Lua 模式
    pattern = pattern
        :gsub("%", "%%")
        :gsub("%.", "%%.")
        :gsub("%*", ".*")
        :gsub("%?", ".")
    pattern = "^" .. pattern .. "$"
    return path:match(pattern) ~= nil
end

--------------------------------------------------------------------------------
-- URI/URL 转换
--------------------------------------------------------------------------------

--[[
    路径转换为 file:// URI
    @param path string 文件路径
    @return string
]]
function _M.to_uri(path)
    if not path then return nil end
    path = _M.abs(path)
    path = path:gsub("\\", "/")  -- Windows 分隔符转换为 /
    -- 编码特殊字符
    path = path:gsub("[^%w%-%_%.%~%/]", function(c)
        return string.format("%%%02X", string.byte(c))
    end)
    return "file://" .. path
end

--[[
    file:// URI 转换为路径
    @param uri string URI
    @return string
]]
function _M.from_uri(uri)
    if not uri then return nil end
    if not uri:match("^file://") then
        return nil
    end
    local path = uri:gsub("^file://", "")
    -- 解码特殊字符
    path = path:gsub("%%([0-9A-Fa-f][0-9A-Fa-f])", function(hex)
        return string.char(tonumber(hex, 16))
    end)
    path = path:gsub("/", SEP)  -- 转换为本地分隔符
    return path
end

return _M

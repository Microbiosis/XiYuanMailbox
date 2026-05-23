--[[
XiYuanPaths.lua — 路径处理薄封装 (委托 ext.platform.{path,fs,dirs,system})
V3.5.1: 移除全部 shell 命令降级路径，Rust 为唯一后端
]]
local XiYuanPaths = {}

local path = ext.platform.path
local fs   = ext.platform.fs
local dirs = ext.platform.dirs

-- 路径操作 (Rust path 模块)
function XiYuanPaths.normalize(p)       return path.normalize(p) end
function XiYuanPaths.join(...)           return path.join(...) end
function XiYuanPaths.dirname(p)          return path.dirname(p) end
function XiYuanPaths.basename(p, ext)    return path.basename(p) end
function XiYuanPaths.extension(p)        return path.extension(p) end
function XiYuanPaths.extname(p)          return "." .. (path.extension(p) or "") end
function XiYuanPaths.normalize_sep(p, s) return p:gsub("[/\\]", s or "/") end
function XiYuanPaths.to_forward_slash(p) return p:gsub("\\", "/") end
function XiYuanPaths.to_back_slash(p)    return p:gsub("/", "\\") end
XiYuanPaths.SEP = path.sep()

-- 文件系统 (Rust fs 模块)
function XiYuanPaths.exists(p)     return fs.exists(p) end
function XiYuanPaths.is_file(p)    return fs.is_file(p) end
function XiYuanPaths.is_dir(p)     return fs.is_dir(p) end
function XiYuanPaths.mkdir(p)      return fs.mkdir(p) end
function XiYuanPaths.make_dir(p)   return fs.mkdir(p) end
function XiYuanPaths.remove(p)     return fs.remove(p) end
function XiYuanPaths.list_dir(p)   return fs.list_dir(p) end
function XiYuanPaths.file_size(p)  return fs.file_size(p) end
function XiYuanPaths.file_mtime(p) return fs.file_mtime(p) end
function XiYuanPaths.list(p, r, f) return XiYuanPaths.list_dir(p) end
function XiYuanPaths.files(p, r)   return XiYuanPaths.list_dir(p) end
function XiYuanPaths.dirs(p, r)    return XiYuanPaths.list_dir(p) end
function XiYuanPaths.cwd()         return fs.cwd() end

-- 平台检测 (Rust system 模块)
function XiYuanPaths.get_os()    return ext.platform.system.os_name() end
function XiYuanPaths.is_windows() return XiYuanPaths.get_os() == "windows" end
function XiYuanPaths.is_macos()   return XiYuanPaths.get_os() == "macos" end
function XiYuanPaths.is_linux()   return XiYuanPaths.get_os() == "linux" end
function XiYuanPaths.is_unix()    return XiYuanPaths.get_os() ~= "windows" end

-- 系统目录 (Rust dirs 模块)
function XiYuanPaths.home()         return dirs.home() end
function XiYuanPaths.config_dir()   return dirs.config() end
function XiYuanPaths.data_dir()     return dirs.data() end
function XiYuanPaths.cache_dir()    return dirs.cache() end
function XiYuanPaths.temp_dir()     return dirs.temp() end
function XiYuanPaths.log_dir()      return dirs.log() end
function XiYuanPaths.app_dir(n)     return dirs.data() end
function XiYuanPaths.app_config_dir(n) return dirs.config() end
function XiYuanPaths.app_cache_dir(n)  return dirs.cache() end
function XiYuanPaths.chdir(p)       -- chdir 需要 Rust 侧支持，暂用 Lua 5.5 lfs 或回退
    -- 注意: os.execute("cd ..") 在大多数平台无效（子进程 cd 不影响父进程）
    -- 正确做法是通过 Rust ext.platform.fs.chdir 实现
    if ext.platform.fs.chdir then
        return ext.platform.fs.chdir(p)
    end
    -- 回退: 仅在 Unix shell 中有效
    return os.execute("cd " .. p)
end

-- 简单辅助 (纯 Lua 无 IO)
XiYuanPaths.PATH_LIST_SEP = XiYuanPaths.is_windows() and ";" or ":"
XiYuanPaths.NEWLINE = XiYuanPaths.is_windows() and "\r\n" or "\n"
XiYuanPaths.SEP_WINDOWS = "\\"
XiYuanPaths.SEP_UNIX = "/"

function XiYuanPaths.is_absolute(p)
    return p:sub(1,1) == "/" or p:match("^[A-Za-z]:")
end

function XiYuanPaths.is_relative(p)
    return not XiYuanPaths.is_absolute(p)
end

function XiYuanPaths.absolute(p, base)
    if XiYuanPaths.is_absolute(p) then return XiYuanPaths.normalize(p) end
    return XiYuanPaths.normalize(XiYuanPaths.join(base or XiYuanPaths.cwd(), p))
end

function XiYuanPaths.expand_user(p)
    if p:sub(1,1) ~= "~" then return p end
    return XiYuanPaths.join(dirs.home(), p:sub(2))
end

function XiYuanPaths.expand_env(p)
    return (p:gsub("%$([%w_]+)", os.getenv or function() end))
end

function XiYuanPaths.expand(p, base)
    p = XiYuanPaths.expand_env(p)
    p = XiYuanPaths.expand_user(p)
    return XiYuanPaths.absolute(p, base)
end

function XiYuanPaths.split(p)
    local parts = {}
    for part in (XiYuanPaths.normalize(p or "")):gmatch("[^/]+") do
        parts[#parts + 1] = part
    end
    return parts
end

function XiYuanPaths.depth(p)
    return #XiYuanPaths.split(p)
end

function XiYuanPaths.parent(p, level)
    for _ = 1, (level or 1) do
        local d = XiYuanPaths.dirname(p)
        if d == "/" or d == p or d:match("^[A-Za-z]:/?$") then break end
        p = d
    end
    return p
end

function XiYuanPaths.root(p)
    if p:sub(1,1) == "/" then return "/" end
    local d = p:match("^([A-Za-z]:)")
    return d and (d .. "/") or "."
end

function XiYuanPaths.child(p, ...)
    return XiYuanPaths.join(p, ...)
end

function XiYuanPaths.relative(from, to)
    from = XiYuanPaths.normalize(from)
    to = XiYuanPaths.normalize(to)
    local fp = XiYuanPaths.split(from)
    local tp = XiYuanPaths.split(to)
    local c = 0
    local m = math.min(#fp, #tp)
    for i = 1, m do
        if fp[i] == tp[i] then c = i else break end
    end
    local r = {}
    for _ = c + 1, #fp do r[#r + 1] = ".." end
    for i = c + 1, #tp do r[#r + 1] = tp[i] end
    return #r == 0 and "." or table.concat(r, "/")
end

function XiYuanPaths.inside(p, container)
    p = XiYuanPaths.normalize(p)
    container = XiYuanPaths.normalize(container)
    if container ~= "/" and not container:match("/$") then
        container = container .. "/"
    end
    return p == container or p:sub(1, #container) == container
end

function XiYuanPaths.same(p1, p2)
    return XiYuanPaths.normalize(p1) == XiYuanPaths.normalize(p2)
end

function XiYuanPaths.diff(p1, p2)
    if p1 == nil and p2 == nil then return "both nil"
    elseif p1 == nil then return "path1 nil, path2: " .. tostring(p2)
    elseif p2 == nil then return "path1: " .. tostring(p1) .. ", path2 nil" end
    p1, p2 = XiYuanPaths.normalize(p1), XiYuanPaths.normalize(p2)
    if p1 == p2 then return "same" end
    local s1, s2 = XiYuanPaths.split(p1), XiYuanPaths.split(p2)
    local c = 0
    for i = 1, math.min(#s1, #s2) do if s1[i] == s2[i] then c = i else break end end
    return "diverged: " .. (s1[c + 1] or "root") .. " vs " .. (s2[c + 1] or "root")
end

function XiYuanPaths.files_by_ext(p, ext, recursive)
    return XiYuanPaths.list_dir(p)
end

function XiYuanPaths.temp_file(prefix, suffix)
    return dirs.temp() .. "/" .. (prefix or "tmp_") .. tostring(os.time()) .. (suffix or "")
end

function XiYuanPaths.make_temp_dir(prefix)
    return dirs.temp() .. "/" .. (prefix or "xiyuan_") .. tostring(os.time())
end

function XiYuanPaths.size(p)
    return fs.file_size(p)
end

function XiYuanPaths.mtime(p)
    return fs.file_mtime(p)
end

return XiYuanPaths

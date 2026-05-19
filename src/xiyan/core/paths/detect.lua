-- paths/detect.lua — 操作系统检测与平台缓存
-- XiYuan Mailbox 路径模块 — 子模块

return function(xp)

-- 跨平台 stderr 静默重定向
local function rd_null()
    if package.config:sub(1,1) == "\\" then return ">NUL 2>&1" end
    return ">/dev/null 2>&1"
end

xp.SEP = package.config:sub(1, 1)
xp.SEP_WINDOWS = "\\"
xp.SEP_UNIX = "/"

local _cached_os = nil

function xp.get_os()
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
            if platform == "darwin" then return "macos"
            elseif platform == "windows" or platform == "mingw" or platform == "msys" then return "windows"
            elseif platform == "linux" then return "linux"
            elseif platform == "freebsd" then return "unix"
            end
            return "unix"
        end
    end
    if os.getenv("WINDIR") or os.getenv("SYSTEMROOT") then return "windows" end
    local home = os.getenv("HOME") or ""
    if home:match("^/Users/") then return "macos" end
    return "linux"
end

function xp.is_windows()
    if not _cached_os then _cached_os = xp.get_os() end
    return _cached_os == "windows"
end

function xp.is_macos()
    if not _cached_os then _cached_os = xp.get_os() end
    return _cached_os == "macos"
end

function xp.is_linux()
    if not _cached_os then _cached_os = xp.get_os() end
    return _cached_os == "linux"
end

function xp.is_unix()
    if not _cached_os then _cached_os = xp.get_os() end
    return _cached_os == "linux" or _cached_os == "macos" or _cached_os == "unix"
end

end

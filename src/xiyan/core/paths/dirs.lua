-- paths/dirs.lua — 标准目录、临时文件、工作目录
-- XiYuan Mailbox 路径模块 — 子模块

return function(xp)

local function safe_popen(cmd)
    local ok, handle = pcall(io.popen, cmd)
    if ok and handle then return handle end
    return nil
end

-- ═══════════ 用户目录 ═══════════

function xp.home()
    if xp.is_windows() then
        local home = os.getenv("USERPROFILE") or os.getenv("HOMEDRIVE") .. (os.getenv("HOMEPATH") or "")
        return xp.normalize(home)
    end
    return os.getenv("HOME") or "/tmp"
end

function xp.config_dir()
    if xp.is_windows() then
        return xp.join(os.getenv("APPDATA") or xp.home(), "XiYuanMailbox")
    elseif xp.is_macos() then
        return xp.join(xp.home(), "Library", "Application Support", "XiYuanMailbox")
    end
    local xdg = os.getenv("XDG_CONFIG_HOME")
    return xdg and xp.join(xdg, "XiYuanMailbox") or xp.join(xp.home(), ".config", "XiYuanMailbox")
end

function xp.data_dir()
    if xp.is_windows() then
        return xp.join(os.getenv("LOCALAPPDATA") or xp.home(), "XiYuanMailbox", "data")
    elseif xp.is_macos() then
        return xp.join(xp.home(), "Library", "Application Support", "XiYuanMailbox", "data")
    end
    local xdg = os.getenv("XDG_DATA_HOME")
    return xdg and xp.join(xdg, "XiYuanMailbox") or xp.join(xp.home(), ".local", "share", "XiYuanMailbox")
end

function xp.cache_dir()
    if xp.is_windows() then
        return xp.join(os.getenv("TEMP") or xp.home(), "XiYuanMailbox", "cache")
    elseif xp.is_macos() then
        return xp.join(xp.home(), "Library", "Caches", "XiYuanMailbox")
    end
    local xdg = os.getenv("XDG_CACHE_HOME")
    return xdg and xp.join(xdg, "XiYuanMailbox") or xp.join(xp.home(), ".cache", "XiYuanMailbox")
end

function xp.temp_dir()
    if xp.is_windows() then
        return os.getenv("TEMP") or os.getenv("TMP") or "C:\\Temp"
    end
    return os.getenv("TMPDIR") or "/tmp"
end

function xp.app_dir(app_name)
    app_name = app_name or "XiYuanMailbox"
    return xp.join(xp.config_dir(), app_name)
end

function xp.app_config_dir(app_name)
    return xp.app_dir(app_name)
end

function xp.app_cache_dir(app_name)
    app_name = app_name or "XiYuanMailbox"
    if xp.is_windows() then
        return xp.join(os.getenv("TEMP") or xp.home(), app_name, "cache")
    elseif xp.is_macos() then
        return xp.join(xp.home(), "Library", "Caches", app_name)
    end
    return xp.join(xp.cache_dir(), app_name)
end

-- ═══════════ 临时文件 ═══════════

function xp.temp_file(prefix, suffix)
    prefix = prefix or "xiyuan"
    suffix = suffix or ""
    local tmpdir = xp.temp_dir()
    local max_tries = 100
    for _ = 1, max_tries do
        local filename = prefix .. "_" .. tostring(math.random(100000, 999999)) .. suffix
        local fullpath = xp.join(tmpdir, filename)
        local file = io.open(fullpath, "r")
        if not file then
            local wf = io.open(fullpath, "w")
            if wf then wf:close(); return fullpath end
        else
            file:close()
        end
    end
    return nil
end

function xp.make_temp_dir(prefix)
    prefix = prefix or "xiyuan"
    local tmpdir = xp.temp_dir()
    local max_tries = 50
    for _ = 1, max_tries do
        local dirname = prefix .. "_" .. tostring(math.random(10000, 99999))
        local fullpath = xp.join(tmpdir, dirname)
        local ok = os.execute(xp.is_windows()
            and ('mkdir "%s" 2>nul'):format(fullpath)
            and true
            or ("mkdir -p '%s' 2>/dev/null"):format(fullpath) and true)
        if ok and xp.is_dir(fullpath) then return fullpath end
    end
    return nil
end

-- ═══════════ 进程工作目录 ═══════════

function xp.cwd()
    if xp.is_windows() then
        local handle = safe_popen('cd')
        if handle then
            local cwd = handle:read("*l")
            handle:close()
            if cwd then return xp.normalize(cwd) end
        end
    else
        local handle = safe_popen("pwd 2>/dev/null")
        if handle then
            local cwd = handle:read("*l")
            handle:close()
            if cwd then return cwd end
        end
    end
    return "."
end

function xp.chdir(path)
    if path == nil then return false end
    local ok, err = os.execute("cd \"" .. path .. "\" 2>/dev/null")
    return ok
end

-- ═══════════ 路径比较 ═══════════

function xp.same(path1, path2)
    if path1 == nil or path2 == nil then return false end
    return xp.normalize(xp.absolute(path1)) == xp.normalize(xp.absolute(path2))
end

function xp.inside(path, container)
    if path == nil or container == nil then return false end
    return xp.normalize(xp.absolute(path)):find("^" .. xp.escape_pattern(xp.normalize(xp.absolute(container))), 1, true) ~= nil
end

function xp.diff(path1, path2)
    local p1 = xp.split(xp.normalize(xp.absolute(path1)))
    local p2 = xp.split(xp.normalize(xp.absolute(path2)))
    local i = 1
    while p1[i] and p2[i] and p1[i] == p2[i] do i = i + 1 end
    local result = {}
    for j = #p1, i, -1 do result[#result + 1] = ".." end
    for j = i, #p2 do result[#result + 1] = p2[j] end
    return table.concat(result, "/")
end

end

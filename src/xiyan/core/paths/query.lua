-- paths/query.lua — 文件系统查询与目录遍历
-- XiYuan Mailbox 路径模块 — 子模块

return function(xp)

local function safe_popen(cmd)
    local ok, handle = pcall(io.popen, cmd)
    if ok and handle then return handle end
    return nil
end

local function rd_null()
    if xp.is_windows() then return ">NUL 2>&1" end
    return ">/dev/null 2>&1"
end

-- ═══════════ 存在性检查 ═══════════

function xp.exists(path)
    if path == nil then return false end
    local file = io.open(path, "r")
    if file then file:close(); return true end
    local handle = safe_popen("test -d " .. "'" .. (path:gsub("'", "'\\''")) .. "' " .. rd_null() .. " && echo yes || echo no")
    if handle then
        local result = handle:read("*l")
        handle:close()
        return result == "yes"
    end
    return false
end

function xp.is_file(path)
    if path == nil then return false end
    local file = io.open(path, "r")
    if file then file:close(); return true end
    return false
end

function xp.is_dir(path, strict)
    if path == nil then return false end
    local ok_lfs, lfs = pcall(require, "lfs")
    if ok_lfs and lfs and lfs.attributes then
        local attr = lfs.attributes(path)
        if attr then return attr.mode == "directory" end
    end
    if xp.is_windows() then
        local ok, handle = pcall(io.popen, 'if exist "' .. path:gsub('"', '""') .. '\\" (echo yes) else (echo no)')
        if ok and handle then
            local result = handle:read("*l")
            handle:close()
            if result == "yes" then return true end
        end
    else
        local ok, handle = pcall(io.popen, "test -d " .. "'" .. (path:gsub("'", "'\\''")) .. "' " .. rd_null() .. " && echo yes || echo no")
        if ok and handle then
            local result = handle:read("*l")
            handle:close()
            if result == "yes" then return true end
        end
    end
    if path == "." or path == ".." then return true end
    if path:match("[/\\]$") then return true end
    if path:match("%.[%w]+$") and not path:match("[/\\]%.[/\\]?$") then return false end
    if not path:match("[/\\]?[^/\\]+%.[^/\\]+$") then return true end
    return false
end

-- ═══════════ 文件属性 ═══════════

function xp.size(path)
    if path == nil or not xp.is_file(path) then return 0 end
    if xp.is_windows() then
        local handle = safe_popen('dir /a "' .. path .. '" 2>nul')
        if handle then
            local result = handle:read("*l")
            handle:close()
            local size = result:match("%d+,%d+,%d+,%s+(%d+)")
            if size then return tonumber(size) or 0 end
        end
    elseif xp.is_macos() then
        local handle = safe_popen("stat -f %z " .. "'" .. (path:gsub("'", "'\\''")) .. "'")
        if handle then
            local result = handle:read("*l")
            handle:close()
            return tonumber(result) or 0
        end
    else
        local handle = safe_popen("stat -c %s " .. "'" .. (path:gsub("'", "'\\''")) .. "'")
        if handle then
            local result = handle:read("*l")
            handle:close()
            return tonumber(result) or 0
        end
    end
    return 0
end

function xp.mtime(path)
    if path == nil then return 0 end
    if xp.is_windows() then
        local handle = safe_popen('for %I in ("' .. path .. '") do @echo %~tI')
        if handle then
            local datestr = handle:read("*l")
            handle:close()
            if datestr then
                local y, m, d, h, min = datestr:match("(%d+)[-/](%d+)[-/](%d+)%s+(%d+):(%d+)")
                if y and m and d then
                    y, m, d, h, min = tonumber(y), tonumber(m), tonumber(d), tonumber(h), tonumber(min)
                    if y < 100 then y = y + 2000 end
                    return os.time({ year = y, month = m, day = d, hour = h or 0, min = min or 0 })
                end
            end
            return os.time()
        end
    elseif xp.is_macos() then
        local handle = safe_popen("stat -f %m " .. "'" .. (path:gsub("'", "'\\''")) .. "'")
        if handle then
            local result = handle:read("*l")
            handle:close()
            return tonumber(result) or 0
        end
    else
        local handle = safe_popen("stat -c %Y " .. "'" .. (path:gsub("'", "'\\''")) .. "'")
        if handle then
            local result = handle:read("*l")
            handle:close()
            return tonumber(result) or 0
        end
    end
    return 0
end

-- ═══════════ 目录遍历 ═══════════

function xp.list(path, recursive, filter)
    if path == nil then return {} end
    local results = {}
    local function scan(dir)
        local handle = io.popen(xp.is_windows()
            and ('dir /b "%s" 2>nul'):format(dir:gsub("/", "\\"))
            or ("ls -1 '%s' 2>/dev/null"):format(dir))
        if not handle then return end
        for line in handle:lines() do
            if line ~= "" then
                local full = xp.join(dir, line)
                if not filter or filter(full) then
                    results[#results + 1] = full
                end
            end
        end
        handle:close()
        if recursive then
            for _, entry in ipairs(results) do
                if xp.is_dir(entry) then scan(entry) end
            end
        end
    end
    scan(path)
    return results
end

function xp.files(path, recursive)
    return xp.list(path, recursive, xp.is_file)
end

function xp.dirs(path, recursive)
    return xp.list(path, recursive, xp.is_dir)
end

function xp.files_by_ext(path, ext, recursive)
    ext = "." .. ext:gsub("^%.", ""):lower()
    return xp.list(path, recursive, function(p)
        return xp.is_file(p) and xp.extname(p):lower() == ext
    end)
end

end

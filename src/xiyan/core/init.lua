-- xiyan/core/init.lua — 核心模块聚合垫片
-- 将 require("xiyan.core").Paths 等映射到 Rust ext.* 原生模块

local core = {}

-- Paths → ext.platform.path + ext.platform.dirs + ext.platform.fs
if ext and ext.platform then
    local path = ext.platform.path
    local dirs = ext.platform.dirs
    local fs = ext.platform.fs
    local system = ext.platform.system
    local env = ext.platform.env

    core.Paths = {
        normalize = path and path.normalize,
        join = path and path.join,
        dirname = path and path.dirname,
        basename = path and path.basename,
        extension = path and path.extension,
        sep = path and path.sep,
        eol = path and path.eol,
        home = dirs and dirs.home,
        config_dir = dirs and dirs.config,
        data_dir = dirs and dirs.data,
        cache_dir = dirs and dirs.cache,
        temp_dir = dirs and dirs.temp,
        log_dir = dirs and dirs.log,
        exists = fs and fs.exists,
        is_file = fs and fs.is_file,
        is_dir = fs and fs.is_dir,
        mkdir = fs and fs.mkdir,
        remove = fs and fs.remove,
        list_dir = fs and fs.list_dir,
        file_size = fs and fs.file_size,
        cwd = fs and fs.cwd,
        os_name = system and system.os_name,
        get_os = system and system.os_name,
        is_absolute = function(p) return p and (p:sub(1,1) == "/" or p:sub(2,2) == ":") end,
        to_forward_slash = function(p) return p and p:gsub("\\", "/") end,
        normalize_sep = path and path.sep,
        temp_file = function()
            local t = dirs and dirs.temp() or "/tmp"
            return t .. "/xiyan_" .. tostring(os.time()) .. "_" .. tostring(math.random(10000))
        end,
        make_temp_dir = function()
            local t = dirs and dirs.temp() or "/tmp"
            local d = t .. "/xiyan_" .. tostring(os.time()) .. "_" .. tostring(math.random(10000))
            if fs then fs.mkdir(d) end
            return d
        end,
        rmdir = fs and fs.remove,
        expand_env = function(s)
            if env then
                return s:gsub("%$([%w_]+)", function(var) return env.get(var) or "$" .. var end)
            end
            return s
        end,
    }
else
    -- 独立运行 (无 Rust VM) 时的回退
    core.Paths = {
        normalize = function(p) return p and p:gsub("\\", "/"):gsub("//+", "/"):gsub("/$", "") end,
        join = function(...) return table.concat({...}, "/") end,
        dirname = function(p) return p and p:match("(.+)/[^/]+$") or "." end,
        basename = function(p) return p and p:match("[^/]+$") or p end,
        extension = function(p) return p and p:match("%.([^%.]+)$") or "" end,
        sep = package.config:sub(1, 1),
        home = os.getenv("HOME") or os.getenv("USERPROFILE"),
        exists = function(p) local f = io.open(p); if f then f:close(); return true end return false end,
        is_absolute = function(p) return p and (p:sub(1,1) == "/" or p:sub(2,2) == ":") end,
    }
end

-- Strings → ext.string
if ext and ext.string then
    core.Strings = ext.string
else
    core.Strings = {
        trim = function(s) return s and s:match("^%s*(.-)%s*$") end,
        split = function(s, sep)
            local result = {}
            if not s then return result end
            local pattern = "([^" .. (sep or "%s") .. "]+)"
            for match in s:gmatch(pattern) do
                table.insert(result, match)
            end
            return result
        end,
        replace = function(s, pat, rep) return s and s:gsub(pat, rep) end,
        char_count = function(s) return s and #s or 0 end,
        escape_html = ext and ext.string and ext.string.escape_html or function(s) return s end,
    }
end

-- Config → ext.config
if ext and ext.config then
    core.Config = ext.config
else
    core.Config = {
        get = function() return nil end,
        set = function() return false end,
        has = function() return false end,
        delete = function() return false end,
        save = function() return false end,
    }
end

-- Log → ext.log
if ext and ext.log then
    core.Log = ext.log
else
    core.Log = {
        init = function() end,
        set_level = function() end,
        get_level = function() return "info" end,
        log = function(_, msg) print(msg) end,
        close = function() end,
    }
end

-- JSON → ext.json
if ext and ext.json then
    core.JSON = ext.json
else
    core.JSON = {
        encode = function() return "{}" end,
        decode = function() return {} end,
    }
end

-- Utils (合并多个 ext 模块的功能)
core.Utils = {}
if ext and ext.encoding then
    core.Utils.base64_encode = ext.encoding.base64_encode
    core.Utils.base64_decode = ext.encoding.base64_decode
    core.Utils.hex_encode = ext.encoding.hex_encode
    core.Utils.hex_decode = ext.encoding.hex_decode
end
if ext and ext.hash then
    core.Utils.md5 = function(s) return ext.hash.digest("md5", s) end
    core.Utils.sha256 = function(s) return ext.hash.digest("sha256", s) end
end

-- 文件操作回退
core.Utils.file_read = function(path)
    local f, err = io.open(path, "r")
    if not f then return nil, err end
    local content = f:read("*a")
    f:close()
    return content
end

core.Utils.file_write = function(path, content)
    local f, err = io.open(path, "w")
    if not f then return nil, err end
    f:write(content)
    f:close()
    return true
end

core.Utils.file_delete = function(path)
    return os.remove(path)
end

-- 注册到 package.loaded 以支持 require("xiyan.core")
package.loaded["xiyan.core"] = core

return core

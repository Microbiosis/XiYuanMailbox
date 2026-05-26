-- xiyan/core/init.lua — 核心模块聚合
-- 将 require("xiyan.core").Paths 等映射到 Rust ext.bindings.* 原生模块

local core = {}

-- Paths → ext.bindings.platform (.path + .dirs + .fs)
local platform = require("ext.bindings.platform")
local path = platform.path
local dirs = platform.dirs
local fs = platform.fs
local system = platform.system
local env = platform.env

core.Paths = {
    normalize = path.normalize,
    join = path.join,
    dirname = path.dirname,
    basename = path.basename,
    extension = path.extension,
    sep = path.sep,
    eol = path.eol,
    home = dirs.home,
    config_dir = dirs.config,
    data_dir = dirs.data,
    cache_dir = dirs.cache,
    temp_dir = dirs.temp,
    log_dir = dirs.log,
    exists = fs.exists,
    is_file = fs.is_file,
    is_dir = fs.is_dir,
    mkdir = fs.mkdir,
    remove = fs.remove,
    list_dir = fs.list_dir,
    file_size = fs.file_size,
    cwd = fs.cwd,
    os_name = system.os_name,
    get_os = system.os_name,
    is_absolute = function(p) return p and (p:sub(1,1) == "/" or p:sub(2,2) == ":") end,
    to_forward_slash = function(p) return p and p:gsub("\\", "/") end,
    normalize_sep = path.sep,
    temp_file = function()
        return dirs.temp() .. "/xiyan_" .. tostring(os.time()) .. "_" .. tostring(math.random(10000))
    end,
    make_temp_dir = function()
        local d = dirs.temp() .. "/xiyan_" .. tostring(os.time()) .. "_" .. tostring(math.random(10000))
        fs.mkdir(d)
        return d
    end,
    rmdir = fs.remove,
    expand_env = function(s)
        return s:gsub("%$([%w_]+)", function(var) return env.get(var) or "$" .. var end)
    end,
}

-- Strings → ext.bindings.string
core.Strings = require("ext.bindings.string")

-- Config → ext.bindings.config
core.Config = require("ext.bindings.config")

-- Log → ext.bindings.log
core.Log = require("ext.bindings.log")

-- JSON → ext.bindings.json
core.JSON = require("ext.bindings.json")

-- Utils (合并 encoding + hash + 文件操作)
local encoding = require("ext.bindings.encoding")
local hash = require("ext.bindings.hash")

core.Utils = {
    base64_encode = encoding.base64_encode,
    base64_decode = encoding.base64_decode,
    hex_encode = encoding.hex_encode,
    hex_decode = encoding.hex_decode,
    md5 = function(s) return hash.digest("md5", s) end,
    sha256 = function(s) return hash.digest("sha256", s) end,
    file_read = function(path)
        local f, err = io.open(path, "r")
        if not f then return nil, err end
        local content = f:read("*a")
        f:close()
        return content
    end,
    file_write = function(path, content)
        local f, err = io.open(path, "w")
        if not f then return nil, err end
        f:write(content)
        f:close()
        return true
    end,
    file_delete = function(path)
        return os.remove(path)
    end,
}

-- 注册到 package.loaded 以支持 require("xiyan.core")
package.loaded["xiyan.core"] = core

return core

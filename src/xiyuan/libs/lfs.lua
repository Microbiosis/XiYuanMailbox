--[[
    LuaFileSystem 纯 Lua 回退实现
    用于在没有 .so/.dll 的情况下提供基本的文件系统操作

    注意：这是简化版本，功能有限
]]

local _M = {
    _VERSION = "1.0.0 (Lua fallback)",
    _COPYRIGHT = "LuaFileSystem fallback - limited functionality",
}

--------------------------------------------------------------------------------
-- 跨平台路径处理
--------------------------------------------------------------------------------
local SEP = package.config:sub(1, 1)
local IS_WINDOWS = SEP == "\\"

local function normalize_path(path)
    if not path then return "" end
    path = path:gsub("\\", "/"):gsub("/+", "/")
    if IS_WINDOWS and path:match("^%a:/") then
        path = path:gsub("/", "\\")
    end
    return path
end

local function split_path(path)
    path = normalize_path(path)
    if IS_WINDOWS then
        local drive, rest = path:match("^([A-Za-z]:)(.*)")
        if drive then
            return drive, rest or ""
        end
    end
    local dir, file = path:match("^(.*)/([^/]+)$")
    if not dir then
        return "", path
    end
    return dir, file
end

--------------------------------------------------------------------------------
-- 目录迭代器
--------------------------------------------------------------------------------
local Dir = {}
Dir.__index = Dir

function Dir:close()
    if self.handle then
        self.handle:close()
        self.handle = nil
    end
end

function Dir:files()
    return self
end

function Dir:next()
    if not self.handle then
        return nil
    end
    local name = self.handle:read("*l")
    if name then
        return name
    end
    self:close()
    return nil
end

function Dir:entries()
    local entries = {}
    if self.handle then
        for name in self.handle:lines() do
            if name ~= "." and name ~= ".." then
                entries[#entries + 1] = name
            end
        end
    end
    self:close()
    return entries
end

--------------------------------------------------------------------------------
-- 文件属性
--------------------------------------------------------------------------------
local function get_attr(path)
    local normalized = normalize_path(path)

    -- 使用 Lua 原生功能尝试获取信息
    local f = io.open(normalized, "rb")
    if f then
        f:close()
        -- 文件存在
        return {
            mode = "file",
            size = f:seek("end"),
        }
    end

    -- 检查目录
    local handle = io.popen((IS_WINDOWS and "dir /A-D " or "test -d ") .. "\"" .. normalized .. "\" 2>nul")
    if handle then
        local result = handle:read("*a")
        handle:close()
        if result and result ~= "" then
            return {
                mode = "directory",
                size = 0,
            }
        end
    end

    return nil
end

--------------------------------------------------------------------------------
-- LuaFileSystem API
--------------------------------------------------------------------------------

--[[
    改变当前目录
    @param path string 新目录
    @return boolean 成功
]]
function _M.chdir(path)
    if IS_WINDOWS then
        return os.execute("cd /D \"" .. path .. "\" > nul") == 0
    else
        return os.execute("cd \"" .. path .. "\" > /dev/null 2>&1") == 0
    end
end

--[[
    获取当前目录
    @return string 当前目录
]]
function _M.currentdir()
    if IS_WINDOWS then
        local handle = io.popen("cd 2>nul")
        if handle then
            local dir = handle:read("*a"):gsub("[\r\n]", ""):gsub("\\$", "")
            handle:close()
            return dir
        end
    else
        local handle = io.popen("pwd 2>/dev/null")
        if handle then
            local dir = handle:read("*a"):gsub("%s+$", ""):gsub("%s+", "")
            handle:close()
            return dir
        end
    end
    return "."
end

--[[
    创建目录迭代器（兼容标准 lfs 风格）
    @param path string 目录路径
    @return function 迭代函数
]]
function _M.dir(path)
    path = path or "."

    local dir_handle
    if IS_WINDOWS then
        dir_handle = io.popen('dir /B "' .. normalize_path(path) .. '" 2>nul')
    else
        dir_handle = io.popen('ls -1 "' .. normalize_path(path) .. '" 2>/dev/null')
    end

    if not dir_handle then
        return function() return nil end
    end

    -- 返回标准 Lua 迭代器
    return function()
        local line = dir_handle:read("*l")
        if not line then
            dir_handle:close()
            return nil
        end
        -- 跳过 . 和 ..
        if line == "." or line == ".." then
            return function() return nil end
        end
        return line
    end
end

--[[
    获取文件属性
    @param path string 文件路径
    @return table 属性
]]
function _M.attributes(path)
    path = normalize_path(path)

    -- 获取文件大小
    local f = io.open(path, "rb")
    if f then
        local size = f:seek("end")
        f:close()
        return {
            mode = "file",
            size = size,
            mtime = os.time(),
            atime = os.time(),
            ctime = os.time(),
        }
    end

    -- 检查目录
    if IS_WINDOWS then
        local handle = io.popen('cmd /C "if exist \\"' .. path .. '\\" echo EXISTS" 2>nul')
        if handle then
            local result = handle:read("*a")
            handle:close()
            if result:match("EXISTS") then
                return {
                    mode = "directory",
                    size = 0,
                    mtime = os.time(),
                    atime = os.time(),
                    ctime = os.time(),
                }
            end
        end
    else
        local handle = io.popen('test -d "' .. path .. '" && echo YES 2>/dev/null')
        if handle then
            local result = handle:read("*a")
            handle:close()
            if result:match("YES") then
                return {
                    mode = "directory",
                    size = 0,
                    mtime = os.time(),
                    atime = os.time(),
                    ctime = os.time(),
                }
            end
        end
    end

    return nil
end

--[[
    获取文件模式
    @param path string 文件路径
    @return string 模式
]]
function _M.link(target, name, sparse)
    -- 符号链接（Unix）
    if not IS_WINDOWS then
        return os.execute("ln -s \"" .. target .. "\" \"" .. name .. "\"")
    end
    return false
end

--[[
    创建目录
    @param path string 目录路径
    @return boolean 成功
]]
function _M.mkdir(path)
    path = normalize_path(path)
    if IS_WINDOWS then
        return os.execute('mkdir "' .. path .. '" 2>nul') == 0
    else
        return os.execute("mkdir -p \"" .. path .. "\" 2>/dev/null") == 0
    end
end

--[[
    删除目录
    @param path string 目录路径
    @return boolean 成功
]]
function _M.rmdir(path)
    path = normalize_path(path)
    if IS_WINDOWS then
        return os.execute('rmdir "' .. path .. '" 2>nul') == 0
    else
        return os.execute("rmdir \"" .. path .. "\" 2>/dev/null") == 0
    end
end

--[[
    删除文件
    @param path string 文件路径
    @return boolean 成功
]]
function _M.remove(path)
    path = normalize_path(path)
    if IS_WINDOWS then
        return os.execute('del /Q "' .. path .. '" > nul 2>nul') == 0
    else
        return os.execute("rm -f \"" .. path .. "\" 2>/dev/null") == 0
    end
end

--[[
    重命名文件/目录
    @param oldname string 原名称
    @param newname string 新名称
    @return boolean 成功
]]
function _M.rename(oldname, newname)
    if IS_WINDOWS then
        return os.execute('ren "' .. oldname .. '" "' .. newname .. '" 2>nul') == 0
    else
        return os.execute("mv \"" .. oldname .. "\" \"" .. newname .. "\" 2>/dev/null") == 0
    end
end

--[[
    获取符号链接目标
    @param path string 链接路径
    @return string 目标路径
]]
function _M.readlink(path)
    if not IS_WINDOWS then
        local handle = io.popen("readlink \"" .. path .. "\" 2>/dev/null")
        if handle then
            local target = handle:read("*a"):gsub("%s+$", "")
            handle:close()
            return target
        end
    end
    return nil
end

--[[
    获取临时目录
    @return string 临时目录路径
]]
function _M.tmpdir()
    if IS_WINDOWS then
        return os.getenv("TEMP") or os.getenv("TMP") or "C:\\Temp"
    else
        return os.getenv("TMPDIR") or "/tmp"
    end
end

--[[
    锁定文件区域
    @param file userdata 文件句柄
    @param section table 锁定区域
    @return boolean 成功
]]
function _M.lock(file, section)
    return false -- 不支持
end

--[[
    解锁文件区域
    @param file userdata 文件句柄
    @param section table 锁定区域
    @return boolean 成功
]]
function _M.unlock(file, section)
    return false -- 不支持
end

return _M

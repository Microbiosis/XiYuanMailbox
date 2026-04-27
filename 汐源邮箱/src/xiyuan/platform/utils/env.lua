--[[
    环境变量工具
    跨平台环境变量操作封装

    Author: 汐源邮箱团队
    Version: 1.0.0
]]
local _M = {}
-- Windows平台标识
local is_windows = package.config:sub(1,1) == "\\"
--[[
    获取环境变量
    @param key string 变量名
    @param default string 默认值
    @return string 值
]]
function _M.get(key, default)
    local value = os.getenv(key)
    if value == nil then
        return default
    end
    return value
end
--[[
    设置环境变量
    @param key string 变量名
    @param value string 值
    @return boolean 是否成功
]]
function _M.set(key, value)
    if value == nil then
        return _M.unset(key)
    end

    if is_windows then
        local cmd = string.format('set "%s=%s"', key, value)
        return os.execute(cmd) == 0
    else
        return os.execute(string.format("export %s=%s", key, value)) == 0
    end
end
--[[
    删除环境变量
    @param key string 变量名
    @return boolean 是否成功
]]
function _M.unset(key)
    if is_windows then
        local cmd = string.format('set "%s="', key)
        return os.execute(cmd .. " > nul 2>&1") == 0
    else
        return os.execute("unset " .. key) == 0
    end
end
--[[
    获取所有环境变量
    @return table 变量表
]]
function _M.all()
    local result = {}

    if is_windows then
        local f = io.popen("set")
        if f then
            for line in f:lines() do
                local key, value = line:match("^([^=]+)=(.*)$")
                if key and value then
                    result[key] = value
                end
            end
            f:close()
        end
    else
        for key, value in os.getenv() do
            result[key] = value
        end
    end

    return result
end
--[[
    检查变量是否存在
    @param key string 变量名
    @return boolean
]]
function _M.exists(key)
    return os.getenv(key) ~= nil
end
--[[
    展开变量（替换${var}和$var格式）
    @param str string 含变量的字符串
    @return string 展开后的字符串
]]
function _M.expand(str)
    if not str then
        return nil
    end

    -- 处理 ${var} 格式
    str = str:gsub("%${([%w_]+)}", function(var)
        return os.getenv(var) or ""
    end)

    -- 处理 $var 格式
    str = str:gsub("$([%w_]+)", function(var)
        return os.getenv(var) or ""
    end)

    return str
end
--[[
    获取路径分隔符
    @return string
]]
function _M.path_separator()
    return is_windows and ";" or ":"
end
--[[
    获取路径列表（PATH等）
    @param var_name string 变量名
    @return table 路径列表
]]
function _M.path_list(var_name)
    var_name = var_name or "PATH"
    local value = os.getenv(var_name)
    if not value then
        return {}
    end

    local sep = _M.path_separator()
    local parts = {}

    for part in value:gmatch("[^" .. sep .. "]+") do
        table.insert(parts, part)
    end

    return parts
end
--[[
    添加到路径列表
    @param path_str string 要添加的路径
    @param var_name string 变量名
    @param prepend boolean 是否添加到开头
    @return boolean 是否成功
]]
function _M.add_path(path_str, var_name, prepend)
    var_name = var_name or "PATH"
    local sep = _M.path_separator()
    local current = os.getenv(var_name) or ""

    -- 检查是否已存在
    local paths = _M.path_list(var_name)
    for _, p in ipairs(paths) do
        if p == path_str then
            return true  -- 已存在
        end
    end

    -- 添加路径
    local new_path
    if prepend then
        new_path = path_str .. sep .. current
    else
        new_path = current .. sep .. path_str
    end

    return _M.set(var_name, new_path)
end
--[[
    从路径列表移除
    @param path_str string 要移除的路径
    @param var_name string 变量名
    @return boolean 是否成功
]]
function _M.remove_path(path_str, var_name)
    var_name = var_name or "PATH"
    local sep = _M.path_separator()

    local paths = _M.path_list(var_name)
    local new_paths = {}

    for _, p in ipairs(paths) do
        if p ~= path_str then
            table.insert(new_paths, p)
        end
    end

    return _M.set(var_name, table.concat(new_paths, sep))
end
--[[
    获取用户目录
    @return string 用户目录路径
]]
function _M.home_dir()
    if is_windows then
        return os.getenv("USERPROFILE") or
               os.getenv("HOME") or
               os.getenv("HOMEPATH") or
               ""
    else
        return os.getenv("HOME") or ""
    end
end
--[[
    获取临时目录
    @return string 临时目录路径
]]
function _M.tmp_dir()
    if is_windows then
        return os.getenv("TEMP") or
               os.getenv("TMP") or
               os.getenv("WINDIR") .. "\\Temp" or
               "C:\\Windows\\Temp"
    else
        return os.getenv("TMPDIR") or
               os.getenv("TMP") or
               os.getenv("TEMP") or
               "/tmp"
    end
end
--[[
    获取用户目录
    @return string 用户目录路径
]]
function _M.user_dir()
    if is_windows then
        return os.getenv("USERPROFILE") or
               os.getenv("USERNAME") or
               ""
    else
        return os.getenv("USER") or
               os.getenv("USERNAME") or
               ""
    end
end
--[[
    获取主机名
    @return string 主机名
]]
function _M.hostname()
    if is_windows then
        local f = io.popen("hostname")
        if f then
            local result = f:read("*a"):gsub("%s+$", "")
            f:close()
            return result
        end
    else
        local f = io.popen("hostname")
        if f then
            local result = f:read("*a"):gsub("%s+$", "")
            f:close()
            return result
        end
    end
    return "unknown"
end
--[[
    获取CPU核心数
    @return number 核心数
]]
function _M.cpu_count()
    if is_windows then
        local f = io.popen("echo %NUMBER_OF_PROCESSORS%")
        if f then
            local result = tonumber(f:read("*a"):gsub("%s+", ""))
            f:close()
            return result or 1
        end
    else
        local f = io.popen("nproc 2>/dev/null || echo 1")
        if f then
            local result = tonumber(f:read("*a"):gsub("%s+", ""))
            f:close()
            return result or 1
        end
    end
    return 1
end
--[[
    获取内存信息（字节）
    @return number, number 总量和可用量
]]
function _M.memory_info()
    if is_windows then
        local f = io.popen('systeminfo | findstr /C:"Total Physical Memory" /C:"Available Physical Memory"')
        if f then
            local output = f:read("*a")
            f:close()

            local total = output:match("Total Physical Memory.*:%s*([%d,]+)")
            local avail = output:match("Available Physical Memory.*:%s*([%d,]+)")

            if total then
                total = tonumber(total:gsub(",", "")) * 1024 * 1024
            end
            if avail then
                avail = tonumber(avail:gsub(",", "")) * 1024 * 1024
            end

            return total or 0, avail or 0
        end
    else
        -- Linux
        local f = io.open("/proc/meminfo", "r")
        if f then
            local total = 0
            local avail = 0

            for line in f:lines() do
                if line:match("^MemTotal:") then
                    total = tonumber(line:match("(%d+)")) * 1024
                elseif line:match("^MemAvailable:") then
                    avail = tonumber(line:match("(%d+)")) * 1024
                end
            end

            f:close()
            return total, avail
        end
    end
    return 0, 0
end
--[[
    获取平台信息
    @return string 平台描述
]]
function _M.platform()
    local os_name = "Unknown"
    local os_version = ""

    if is_windows then
        os_name = "Windows"
        local f = io.popen("ver")
        if f then
            os_version = f:read("*a"):gsub("%s+$", "")
            f:close()
        end
    else
        local f = io.popen("uname -s -r 2>/dev/null || echo unknown")
        if f then
            os_version = f:read("*a"):gsub("%s+$", "")
            f:close()
            if os_version:find("Darwin") then
                os_name = "macOS"
            elseif os_version:find("Linux") then
                os_name = "Linux"
            else
                os_name = os_version
            end
        end
    end

    return string.format("%s %s", os_name, os_version)
end
--[[
    获取环境类型
    @return string "development" | "production" | "test"
]]
function _M.environment()
    return _M.get("NODE_ENV") or
           _M.get("LUA_ENV") or
           _M.get("RAILS_ENV") or
           _M.get("APP_ENV") or
           "development"
end
--[[
    检查是否为特定环境
    @param env_name string 环境名
    @return boolean
]]
function _M.is(env_name)
    return _M.environment() == env_name
end
--[[
    检查是否为开发环境
    @return boolean
]]
function _M.is_development()
    return _M.is("development")
end
--[[
    检查是否为生产环境
    @return boolean
]]
function _M.is_production()
    return _M.is("production")
end
--[[
    检查是否为测试环境
    @return boolean
]]
function _M.is_test()
    return _M.is("test")
end
return _M

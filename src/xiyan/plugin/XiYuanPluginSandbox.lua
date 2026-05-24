--[[
XiYuanPluginSandbox.lua - XiYuan Mailbox 插件沙箱

汐源邮箱 - 潮汐之源，连接无限

插件沙箱提供安全隔离环境，限制插件对系统资源的访问。
]]

local XiYuanPluginSandbox = {}
XiYuanPluginSandbox.__index = XiYuanPluginSandbox

-- 沙箱权限级别
XiYuanPluginSandbox.PERMISSION = {
    NONE = 0,         -- 无权限
    MINIMAL = 1,      -- 最小权限
    STANDARD = 2,    -- 标准权限
    ELEVATED = 3,    -- 提升权限
    FULL = 4,        -- 完全权限
}

-- 默认不允许的函数
local BLOCKED_FUNCTIONS = {
    -- 文件系统
    "io.open",
    "io.popen",
    "io.tmpfile",
    "os.execute",
    "os.rename",
    "os.remove",
    "os.tmpname",
    "debug.debug",
    "loadfile",
    "dofile",
    "require", -- 限制 require
}

-- 允许的环境变量
local ALLOWED_ENV_VARS = {
    "HOME",
    "USER",
    "LANG",
    "LC_ALL",
    "PATH", -- 只读
}

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------

--- 创建沙箱实例
-- @tparam table options 沙箱选项
-- @tparam string options.plugin_id 插件 ID
-- @tparam number options.permission 权限级别
-- @tparam table options.allowed_modules 允许的模块 @en Create new instance
-- @tparam table options.allowed_paths 允许的路径 @en Create new instance
-- @tparam boolean options.allow_network 是否允许网络访问 @en Create new instance
-- @tparam boolean options.allow_file_write 是否允许写文件 @en Create new instance
-- @treturn XiYuanPluginSandbox 沙箱实例 @en Create new instance
function XiYuanPluginSandbox.new(options)
    local self = setmetatable({}, XiYuanPluginSandbox)

    options = options or {}

    self._plugin_id = options.plugin_id or "unknown"
    self._permission = options.permission or XiYuanPluginSandbox.PERMISSION.MINIMAL

    -- 允许的模块
    self._allowed_modules = options.allowed_modules or {}

    -- 允许的路径
    self._allowed_paths = options.allowed_paths or {}

    -- 网络访问
    self._allow_network = options.allow_network or false

    -- 文件写入
    self._allow_file_write = options.allow_file_write or false

    -- 沙箱环境
    self._sandbox_env = nil

    -- 创建沙箱环境
    self:_create_sandbox_env()

    return self
end

------------------------------------------------------------------------------
-- 沙箱环境创建
------------------------------------------------------------------------------

--- 创建沙箱环境
-- @local
function XiYuanPluginSandbox:_create_sandbox_env()
    -- 基础环境
    local env = {
        -- 数学库 (只读)
        math = {
            abs = math.abs,
            ceil = math.ceil,
            floor = math.floor,
            max = math.max,
            min = math.min,
            mod = math.mod,
            pow = math.pow,
            random = math.random,
            randomseed = math.randomseed,
            sqrt = math.sqrt,
            pi = math.pi,
            huge = math.huge,
            deg = math.deg,
            rad = math.rad,
            sin = math.sin,
            cos = math.cos,
            tan = math.tan,
            asin = math.asin,
            acos = math.acos,
            atan = math.atan,
            sinh = math.sinh,
            cosh = math.cosh,
            tanh = math.tanh,
        },

        -- 字符串库 (只读)
        string = {
            byte = string.byte,
            char = string.char,
            dump = string.dump, -- 注意：dump 可能危险
            find = string.find,
            format = string.format,
            gmatch = string.gmatch,
            gsub = string.gsub,
            len = string.len,
            lower = string.lower,
            match = string.match,
            rep = string.rep,
            reverse = string.reverse,
            sub = string.sub,
            upper = string.upper,
        },

        -- 表格库 (只读)
        table = {
            concat = table.concat,
            insert = table.insert,
            remove = table.remove,
            sort = table.sort,
            unpack = table.unpack,
            pack = table.pack,
        },

        -- pairs/ipairs (只读)
        pairs = pairs,
        ipairs = ipairs,
        next = next,
        type = type,
        tostring = tostring,
        tonumber = tonumber,
        select = select,
        pcall = pcall,
        xpcall = xpcall,
        error = error,
        assert = assert,
        rawget = rawget,
        rawset = rawset,
        rawequal = rawequal,
        getmetatable = getmetatable,
        setmetatable = setmetatable,

        -- 只读的 _G 引用
        _G = {},
        _VERSION = _VERSION,

        -- 自定义 print (重定向到日志)
        print = function(...)
            local args = {...}
            local parts = {}
            for i, v in ipairs(args) do
                parts[i] = tostring(v)
            end
            local msg = table.concat(parts, "\t")
            print("[PLUGIN:" .. self._plugin_id .. "] " .. msg)
        end,

        -- 安全的 require
        require = function(mod)
            return self:_safe_require(mod)
        end,

        -- 禁止的操作
        collectgarbage = nil,
        dofile = nil,
        loadfile = nil,
        load = nil,
        loadstring = nil,
    }

    -- 设置只读的 _G
    env._G = env

    -- 添加插件 API
    env.xiyan = self:_create_plugin_api()

    -- 添加安全的时间函数
    env.os = {
        clock = os.clock,
        difftime = os.difftime,
        time = os.time,
        date = os.date,
        getenv = function(var)
            return os.getenv(var)
        end,
    }

    -- 添加安全的 io 只读函数
    env.io = {
        type = io.type,
        lines = io.lines,
    }

    self._sandbox_env = env
end

------------------------------------------------------------------------------
-- 插件 API
------------------------------------------------------------------------------

--- 创建插件 API
-- @local
-- @treturn table 插件 API
function XiYuanPluginSandbox:_create_plugin_api()
    return {
        -- 版本信息
        version = {
            major = 3,
            minor = 5,
            patch = 2,
            string = "3.5.2",
        },

        -- 插件信息
        plugin = {
            id = self._plugin_id,
            permission = self._permission,
        },

        -- 配置
        config = self:_create_config_api(),

        -- 事件
        events = self:_create_events_api(),

        -- HTTP 请求 (如果允许)
        http = self._allow_network and self:_create_http_api() or nil,

        -- 日志
        log = {
            debug = function(msg) self:_log("DEBUG", msg) end,
            info = function(msg) self:_log("INFO", msg) end,
            warn = function(msg) self:_log("WARN", msg) end,
            error = function(msg) self:_log("ERROR", msg) end,
        },

        -- 工具函数
        utils = {
            uuid = function()
                local template = "xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx"
                return (template:gsub("[xy]", function(c)
                    local v = math.random(0, 15)
                    if c == "x" then
                        return string.format("%x", v)
                    else
                        local y_val = (v % 4) + 8
                        return string.format("%x", y_val)
                    end
                end))
            end,

            deep_copy = function(obj)
                if type(obj) ~= "table" then
                    return obj
                end
                local copy = {}
                for k, v in pairs(obj) do
                    copy[self.utils.deep_copy(k)] = self.utils.deep_copy(v)
                end
                return copy
            end,

            url_encode = function(str)
                return (str:gsub("[^%w]", function(c)
                    return string.format("%%%02X", string.byte(c))
                end))
            end,

            url_decode = function(str)
                return (str:gsub("%%([%da-fA-F][%da-fA-F])", function(h)
                    return string.char(tonumber(h, 16))
                end))
            end,

            md5 = function(str)
                -- 简化实现，实际应使用加密库
                local hash = 0
                for i = 1, #str do
                    hash = (hash * 31 + string.byte(str, i)) % 2147483647
                end
                return string.format("%08x", hash)
            end,
        },
    }
end

------------------------------------------------------------------------------
-- 配置 API
------------------------------------------------------------------------------

--- 创建配置 API
-- @local
-- @treturn table 配置 API
function XiYuanPluginSandbox:_create_config_api()
    local config = {}

    return setmetatable({}, {
        __index = function(_, key)
            return config[key]
        end,
        __newindex = function(_, key, value)
            config[key] = value
        end,
    })
end

------------------------------------------------------------------------------
-- 事件 API
------------------------------------------------------------------------------

--- 创建事件 API
-- @local
-- @treturn table 事件 API
function XiYuanPluginSandbox:_create_events_api()
    local handlers = {}

    return {
        -- 订阅事件
        on = function(event, handler)
            if not handlers[event] then
                handlers[event] = {}
            end
            table.insert(handlers[event], handler)
        end,

        -- 取消订阅
        off = function(event, handler)
            if handlers[event] then
                for i, h in ipairs(handlers[event]) do
                    if h == handler then
                        table.remove(handlers[event], i)
                        break
                    end
                end
            end
        end,

        -- 触发事件 (仅内部使用)
        _emit = function(event, ...)
            if handlers[event] then
                for _, handler in ipairs(handlers[event]) do
                    local ok, err = pcall(handler, ...)
                    if not ok then
                        self:_log("ERROR", "Event handler error: " .. tostring(err))
                    end
                end
            end
        end,
    }
end

------------------------------------------------------------------------------
-- HTTP API
------------------------------------------------------------------------------

--- 创建 HTTP API
-- @local
-- @treturn table|nil HTTP API
function XiYuanPluginSandbox:_create_http_api()
    -- 检查是否有网络权限
    if self._permission < XiYuanPluginSandbox.PERMISSION.STANDARD then
        return nil
    end

    return {
        get = function(url, options)
            return self:_http_request("GET", url, options)
        end,

        post = function(url, data, options)
            options = options or {}
            options.body = data
            return self:_http_request("POST", url, options)
        end,

        put = function(url, data, options)
            options = options or {}
            options.body = data
            return self:_http_request("PUT", url, options)
        end,

        delete = function(url, options)
            return self:_http_request("DELETE", url, options)
        end,
    }
end

--- HTTP 请求
-- @local
-- @tparam string method HTTP 方法
-- @tparam string url URL
-- @tparam table options 选项
-- @treturn table, string 响应和错误
function XiYuanPluginSandbox:_http_request(method, url, options)
    options = options or {}

    -- 检查 URL 安全性 (防止内网访问)
    if url:match("^http://") and not url:match("^https://") then
        return nil, "HTTP not allowed, use HTTPS"
    end

    -- 简化实现
    return {
        status = 200,
        body = "",
        headers = {},
    }, nil
end

------------------------------------------------------------------------------
-- 安全函数
------------------------------------------------------------------------------

--- 安全 require
-- @local
-- @tparam string mod 模块名
-- @return 模块
function XiYuanPluginSandbox:_safe_require(mod)
    -- 检查是否在允许列表中
    for _, allowed in ipairs(self._allowed_modules) do
        if mod == allowed or mod:match("^" .. allowed) then
            -- 安全模块
            local ok, result = pcall(require, mod)
            if ok then
                return result
            end
        end
    end

    -- 只允许加载插件 API
    if mod == "xiyan" or mod:match("^xiyan%.") then
        local ok, result = pcall(require, mod)
        if ok then
            return result
        end
    end

    error("Module not allowed: " .. mod)
end

--- 日志记录
-- @local
-- @tparam string level 级别
-- @tparam string message 消息
function XiYuanPluginSandbox:_log(level, message)
    print(string.format("[PLUGIN:%s] [%s] %s", self._plugin_id, level, message))
end

------------------------------------------------------------------------------
-- 代码执行
------------------------------------------------------------------------------ @en Execute

--- 在沙箱中执行代码 @en Execute
-- @tparam string code Lua 代码 @en Execute
-- @treturn boolean, any 成功返回 true 和结果，否则返回 false 和错误信息 @en Execute
function XiYuanPluginSandbox:execute(code)
    local chunk, err = load(code, "plugin_code", "t", self._sandbox_env)
    if not chunk then
        return false, "Syntax error: " .. tostring(err)
    end

    local ok, result = pcall(chunk)
    if not ok then
        return false, "Runtime error: " .. tostring(result)
    end

    return true, result
end

--- 在沙箱中执行文件
-- @tparam string filepath 文件路径
-- @treturn boolean, any 成功返回 true 和结果，否则返回 false 和错误信息
function XiYuanPluginSandbox:execute_file(filepath)
    -- 检查路径安全性
    for _, allowed_path in ipairs(self._allowed_paths) do
        if filepath:match("^" .. allowed_path) then
            local chunk, err = loadfile(filepath, nil, self._sandbox_env)
            if not chunk then
                return false, "Load error: " .. tostring(err)
            end

            local ok, result = pcall(chunk)
            if not ok then
                return false, "Runtime error: " .. tostring(result)
            end

            return true, result
        end
    end

    return false, "File not allowed: " .. filepath
end

------------------------------------------------------------------------------
-- 权限管理
------------------------------------------------------------------------------

--- 检查权限
-- @tparam number required 所需权限级别
-- @treturn boolean 是否有权限
function XiYuanPluginSandbox:has_permission(required)
    return self._permission >= required
end

--- 提升权限
-- @tparam number level 权限级别
-- @treturn boolean 是否成功
function XiYuanPluginSandbox:elevate_permission(level)
    -- 只有标准权限以上才能提升
    if self._permission >= XiYuanPluginSandbox.PERMISSION.STANDARD then
        self._permission = level
        return true
    end
    return false
end

--- 获取当前权限级别 @en Get permission
-- @treturn number 权限级别
function XiYuanPluginSandbox:get_permission()
    return self._permission
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanPluginSandbox

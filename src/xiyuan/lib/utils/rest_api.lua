--[[
    REST API Service Module
    REST API 服务模块
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流

    Provides lightweight HTTP server, RESTful API, JSON processing
    提供轻量 HTTP 服务器、RESTful API、JSON 处理
]]
local _M = {}
-- ============================================================================
-- 版本信息
-- ============================================================================
_M.VERSION = "1.0.0"
-- ============================================================================
-- 性能优化：缓存全局函数
-- ============================================================================
local type = type
local pairs = pairs
local ipairs = ipairs
local tostring = tostring
local tonumber = tonumber
local pcall = pcall
local table_concat = table.concat
local table_insert = table.insert
local string_sub = string.sub
local string_match = string.match
local string_gmatch = string.gmatch
local string_format = string.format
local string_gsub = string.gsub
local string_find = string.find
-- ============================================================================
-- Simple logger (fallback if not provided)
-- 简单日志器（如未提供则使用）
-- ============================================================================
local logger = logger or {
    error = function(msg) print("[ERROR] " .. msg) end,
    warn = function(msg) print("[WARN] " .. msg) end,
    info = function(msg) print("[INFO] " .. msg) end,
    debug = function(_) end,
}
-- ============================================================================
-- 状态常量
-- ============================================================================
_M.Status = {
    STOPPED = "stopped",
    RUNNING = "running",
    ERROR = "error"
}
-- HTTP 方法常量
_M.Methods = {
    GET = "GET",
    POST = "POST",
    PUT = "PUT",
    DELETE = "DELETE",
    PATCH = "PATCH",
    OPTIONS = "OPTIONS",
    HEAD = "HEAD"
}
-- ============================================================================
-- 内置中间件
-- ============================================================================
local Middleware = {}
--- 日志中间件
Middleware.LogMiddleware = function(req,_, next)
    local log_time = os.date("%Y-%m-%d %H:%M:%S")
    print(string_format("[%s] %s %s", log_time, req.method or "UNKNOWN", req.path or "/"))
    next()
end
--- CORS 中间件
Middleware.CorsMiddleware = function(_, res, next)
    res.headers = res.headers or {}
    res.headers["Access-Control-Allow-Origin"] = "*"
    res.headers["Access-Control-Allow-Methods"] = "GET, POST, PUT, DELETE, OPTIONS"
    res.headers["Access-Control-Allow-Headers"] = "Content-Type, Authorization"
    res.headers["Access-Control-Max-Age"] = "86400"
    next()
end
--- JSON 解析中间件
Middleware.JsonMiddleware = function(req,_, next)
    local content_type = req.headers and req.headers["content-type"] or ""
    if string_find and string_find(content_type, "application/json") then
        if req.body and req.body ~= "" then
            local json_ok, json_body = pcall(function()
                return _M.parse_json(req.body)
            end)
            if json_ok and json_body then
                req.json = json_body
            end
        end
    end
    next()
end
_M.Middleware = Middleware
-- ============================================================================
-- JSON 解析和编码
-- ============================================================================
--- 解析 JSON
function _M.parse_json(str)
    if not str or str == "" then
        return nil
    end

    -- 尝试使用 dkjson
    local dkjson_loaded, dkjson = pcall(require, "dkjson")
    if dkjson_loaded and dkjson then
        local obj, _ = dkjson.decode(str, 1, nil)
        if obj then return obj end
    end

    -- 内置简单解析器
    return _M._parse_json_inline(str)
end
-- ============================================================================
-- JSON 解析辅助函数（提取以减少嵌套）
-- ============================================================================
--- 跳过空白字符
local function skip_whitespace(s, i, len)
    while i <= len and string_match(string_sub(s, i, i), "%s") do
        i = i + 1
    end
    return i
end
--- 解析转义字符
local escape_map = {
    n = "\n",
    t = "\t",
    r = "\r",
    ["\\"] = "\\",
    ['"'] = '"'
}
local function parse_escape_char(ch)
    return escape_map[ch] or ch
end
--- 解析 JSON 字符串
local function parse_json_string(s, i, len)
    local result = {}
    i = i + 1  -- 跳过开始的引号

    while i <= len do
        local ch = string_sub(s, i, i)

        -- 字符串结束
        if ch == '"' then
            return table_concat(result), i + 1
        end

        -- 处理转义字符
        if ch == "\\" then
            i = i + 1
            local next_ch = string_sub(s, i, i)
            table_insert(result, parse_escape_char(next_ch))
        else
            table_insert(result, ch)
        end

        i = i + 1
    end

    return nil, i
end
--- 解析 JSON 对象
local function parse_json_object(s, i, len)
    local obj = {}
    i = i + 1  -- 跳过开始的 {
    while i <= len do
        -- 跳过空白
        i = skip_whitespace(s, i, len)

        -- 检查结束
        if string_sub(s, i, i) == "}" then
            return obj, i + 1
        end

        -- 跳过逗号
        if string_sub(s, i, i) == "," then
            i = i + 1
            i = skip_whitespace(s, i, len)
        end

        -- 解析键
        local key, new_i = _M._parse_json_inline_at(s, i, len)
        if not key then break end

        i = new_i
        i = skip_whitespace(s, i, len)

        -- 检查冒号
        if string_sub(s, i, i) == ":" then
            i = i + 1
            local val, val_i = _M._parse_json_inline_at(s, i, len)
            obj[key] = val
            i = val_i
        else
            break
        end
    end

    return obj, i
end
--- 解析 JSON 数组
local function parse_json_array(s, i, len)
    local arr = {}
    i = i + 1  -- 跳过开始的 [
    while i <= len do
        -- 跳过空白
        i = skip_whitespace(s, i, len)

        -- 检查结束
        if string_sub(s, i, i) == "]" then
            return arr, i + 1
        end

        -- 跳过逗号
        if string_sub(s, i, i) == "," then
            i = i + 1
            i = skip_whitespace(s, i, len)
        end

        -- 解析值
        local val, new_i = _M._parse_json_inline_at(s, i, len)
        if val ~= nil then
            table_insert(arr, val)
            i = new_i
        else
            break
        end
    end

    return arr, i
end
--- 解析 JSON 数值
local function parse_json_number(s, i)
    local num_str = string_match(s, "^%-?%d+%.?%d*", i)
    if num_str then
        return tonumber(num_str), i + #num_str
    end
    return nil, i
end
--- 在指定位置解析 JSON 值（内部使用）
function _M._parse_json_inline_at(s, i, len)
    -- 跳过空白
    i = skip_whitespace(s, i, len)

    if i > len then return nil, i end

    local c = string_sub(s, i, i)

    -- 字符串
    if c == '"' then
        return parse_json_string(s, i, len)
    end

    -- 对象
    if c == "{" then
        return parse_json_object(s, i, len)
    end

    -- 数组
    if c == "[" then
        return parse_json_array(s, i, len)
    end

    -- 布尔值和 null
    if c == "t" and string_sub(s, i, i + 3) == "true" then
        return true, i + 4
    end
    if c == "f" and string_sub(s, i, i + 4) == "false" then
        return false, i + 5
    end
    if c == "n" and string_sub(s, i, i + 3) == "null" then
        return nil, i + 4
    end

    -- 数值
    return parse_json_number(s, i)
end
--- 内联 JSON 解析器
function _M._parse_json_inline(str)
    local len = #str
    local result = _M._parse_json_inline_at(str, 1, len)
    return result
end
--- 编码 JSON
function _M.encode_json(obj, indent)
    indent = indent or 0

    if obj == nil then
        return "null"
    elseif type(obj) == "boolean" then
        return obj and "true" or "false"
    elseif type(obj) == "number" then
        return tostring(obj)
    elseif type(obj) == "string" then
        local escaped = obj
            :gsub('\\', '\\\\')
            :gsub('"', '\\"')
            :gsub('\n', '\\n')
            :gsub('\r', '\\r')
            :gsub('\t', '\\t')
        return '"' .. escaped .. '"'
    elseif type(obj) == "table" then
        local is_array = next(obj) and type(next(obj)) == "number"
        if is_array then
            local items = {}
            for i, v in ipairs(obj) do
                items[i] = _M.encode_json(v, indent + 1)
            end
            if indent > 0 then
                return "[" .. table_concat(items, ",") .. "]"
            else
                return "[" .. table_concat(items, ",") .. "]"
            end
        else
            local items = {}
            for k, v in pairs(obj) do
                if type(k) == "string" then
                    table_insert(items, string_format('"%s":%s', k, _M.encode_json(v, indent + 1)))
                end
            end
            return "{" .. table_concat(items, ",") .. "}"
        end
    else
        return "null"
    end
end
_M.to_json = _M.encode_json
_M.from_json = _M.parse_json
-- ============================================================================
-- HTTP 响应构建器
-- ============================================================================
local Response = {}
Response.__index = Response
function Response.new()
    return setmetatable({
        status_code = 200,
        headers = {},
        body = "",
        _sent = false
    }, Response)
end
function Response:status(code)
    self.status_code = code
    return self
end
function Response:json(data)
    self.headers["Content-Type"] = "application/json"
    self.body = _M.encode_json(data)
    return self
end
function Response:text(str)
    self.headers["Content-Type"] = "text/plain"
    self.body = str
    return self
end
function Response:html(str)
    self.headers["Content-Type"] = "text/html"
    self.body = str
    return self
end
function Response:set_header(name, value)
    self.headers[name] = value
    return self
end
function Response:send(data)
    if data ~= nil then
        self.body = data
    end
    self._sent = true
    return self
end
function Response:to_http()
    local lines = { string_format("HTTP/1.1 %d %s", self.status_code, self:_get_status_text()) }

    for k, v in pairs(self.headers) do
        table_insert(lines, string_format("%s: %s", k, v))
    end

    if self.body and self.body ~= "" then
        table_insert(lines, string_format("Content-Length: %d", #self.body))
    end

    table_insert(lines, "")
    table_insert(lines, "")
    table_insert(lines, self.body or "")

    return table_concat(lines, "\r\n")
end
function Response:_get_status_text()
    local texts = {
        [200] = "OK",
        [201] = "Created",
        [204] = "No Content",
        [400] = "Bad Request",
        [401] = "Unauthorized",
        [403] = "Forbidden",
        [404] = "Not Found",
        [405] = "Method Not Allowed",
        [500] = "Internal Server Error",
        [502] = "Bad Gateway",
        [503] = "Service Unavailable",
    }
    return texts[self.status_code] or "Unknown"
end
_M.Response = Response
-- ============================================================================
-- REST API 服务器
-- ============================================================================
local RestAPI = {}
RestAPI.__index = RestAPI
function _M.new()
    local instance = {
        routes = {},           -- 路由表
        middlewares = {},      -- 中间件
        state = _M.Status.STOPPED,
        socket = nil,
        host = "0.0.0.0",
        port = 8080,
        timeout = 30,
        on_error = nil,
    }
    setmetatable(instance, RestAPI)
    return instance
end
-- ============================================================================
-- 路由管理
-- ============================================================================
--- 注册路由
function RestAPI:register_route(method, path, handler)
    if not self.routes[method] then
        self.routes[method] = {}
    end

    -- 转换路径为模式
    local pattern, keys = self:_path_to_pattern(path)

    table_insert(self.routes[method], {
        pattern = pattern,
        keys = keys,
        path = path,
        handler = handler
    })

    return self
end
--- 路径转正则模式
function RestAPI._path_to_pattern(path)
    local keys = {}
    local pattern = path

    -- 替换 :param 为捕获组
    pattern = string_gsub(pattern, "/:([%w_]+)", function(key)
        table_insert(keys, key)
        return "/([^/]+)"
    end)

    -- 替换通配符
    pattern = string_gsub(pattern, "/%*", "/([^/]+)")

    -- 转义特殊字符
    pattern = pattern:gsub("%(", "%%(")
    pattern = pattern:gsub("%)", "%%)")

    return "^" .. pattern .. "$", keys
end
--- GET 请求
function RestAPI:get(path, handler)
    return self:register_route(_M.Methods.GET, path, handler)
end
--- POST 请求
function RestAPI:post(path, handler)
    return self:register_route(_M.Methods.POST, path, handler)
end
--- PUT 请求
function RestAPI:put(path, handler)
    return self:register_route(_M.Methods.PUT, path, handler)
end
--- DELETE 请求
function RestAPI:delete(path, handler)
    return self:register_route(_M.Methods.DELETE, path, handler)
end
--- PATCH 请求
function RestAPI:patch(path, handler)
    return self:register_route(_M.Methods.PATCH, path, handler)
end
-- ============================================================================
-- 中间件管理
-- ============================================================================
--- 使用中间件
function RestAPI:use(middleware)
    if type(middleware) == "function" then
        table_insert(self.middlewares, middleware)
    end
    return self
end
-- ============================================================================
-- 请求处理
-- ============================================================================
--- 处理请求
function RestAPI:handle_request(_, request_data)
    local req = self:_parse_request(request_data)
    if not req then
        return self:_error_response(400, "Invalid request")
    end

    local res = Response.new()

    -- 执行中间件链
    local current = 1
    local function next()
        if current <= #self.middlewares then
            local middleware = self.middlewares[current]
            current = current + 1
            middleware(req, res, next)
        else
            -- 执行路由
            self:_handle_route(req, res)
        end
    end

    next()

    return res
end
--- 解析请求
function RestAPI._parse_request(request_data)
    local lines = {}
    for line in string_gmatch(request_data, "[^\r\n]+") do
        table_insert(lines, line)
    end

    if #lines == 0 then
        return nil
    end

    -- 解析请求行
    local request_line = lines[1]
    local method, path, version = string_match(request_line, "^(%w+)%s+([^%s]+)%s+HTTP/([%d%.]+)")

    if not method or not path then
        return nil
    end

    local req = {
        method = method,
        path = path,
        version = version,
        headers = {},
        body = ""
    }

    -- 解析头部
    local body_start = 2
    for i = 2, #lines do
        local line = lines[i]
        if line == "" then
            body_start = i + 1
            break
        end
        local key, value = string_match(line, "^([^:]+):%s*(.+)")
        if key and value then
            req.headers[key] = value
        end
    end

    -- 解析请求体
    if body_start <= #lines then
        req.body = table_concat(lines, "\r\n", body_start)
    end

    -- 解析查询参数
    local query_start = string_find(path, "?")
    if query_start then
        req.query = {}
        local query_string = string_sub(path, query_start + 1)
        req.path = string_sub(path, 1, query_start - 1)
        for key, value in string_gmatch(query_string, "([^=&]+)=([^&]*)") do
            req.query[key] = value
        end
    end

    return req
end
--- 处理路由
function RestAPI:_handle_route(req, res)
    local routes = self.routes[req.method]

    if not routes then
        res:status(405):json({error = "Method not allowed"})
        return
    end

    for i, route in ipairs(routes) do
        local params = {string_match(req.path, route.pattern)}

        if #params > 0 then
            local param_obj = {}
            for _, key in ipairs(route.keys) do
                param_obj[key] = params[i]
            end

            local ok, result = pcall(function()
                route.handler(req, res, param_obj)
            end)

            if ok then
                return
            else
                logger.error("Route handler error: " .. tostring(result))
                res:status(500):json({error = "Internal server error"})
                return
            end
        end
    end

    res:status(404):json({error = "Not found"})
end
--- 错误响应
function RestAPI._error_response(status, message)
    local res = Response.new()
    res:status(status):json({error = message})
    return res
end
_M.RestAPI = RestAPI
return _M

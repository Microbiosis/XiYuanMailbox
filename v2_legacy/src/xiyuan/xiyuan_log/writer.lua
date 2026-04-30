---
--- 汐源邮箱日志输出器
--- 支持多种输出目标：文件、控制台、syslog
---

local xiyuan_log_writer = {}
local xiyuan_log_writer_mt = { __name = "xiyuan_log_writer" }

-- ============================================
-- 工具函数
-- ============================================

local xiyuan_path = require("xiyuan.xiyuan_utils").path

--- 获取时间戳
local function get_timestamp(format)
    format = format or "%Y-%m-%d %H:%M:%S"
    return os.date(format)
end

--- 确保目录存在
local function ensure_dir(path)
    local ok, err = xiyuan_path.mkdir_p(xiyuan_path.normalize(path))
    if not ok then
        return false, err
    end
    return true
end

-- ============================================
-- 控制台输出器
-- ============================================

local console_writer = {}
console_writer.__index = console_writer

function console_writer.new(config)
    local self = setmetatable({}, console_writer)
    self.config = config or {}
    self.colors = self.config.colors ~= false
    self.use_colors = false

    -- 检测终端是否支持颜色
    if self.colors and os.getenv("TERM") then
        local term = os.getenv("TERM")
        if term ~= "dumb" and term:find("xterm", 1, true) then
            self.use_colors = true
        end
    end

    return self
end

function console_writer:write(level, message, meta)
    local color = ""
    if self.use_colors then
        local level_module = require("xiyuan.xiyuan_log.level")
        color = level_module.color(level)
    end

    local reset = self.use_colors and "\27[0m" or ""

    if meta and meta.module then
        print(string.format("%s[%s][%s][%s] %s%s",
            color, get_timestamp(), level, meta.module, message, reset))
    else
        print(string.format("%s[%s][%s] %s%s",
            color, get_timestamp(), level, message, reset))
    end

    return true
end

function console_writer:flush()
    -- 控制台不需要刷新
    return true
end

function console_writer:close()
    -- 控制台不需要关闭
    return true
end

console_writer.__index = console_writer

-- ============================================
-- 文件输出器
-- ============================================

local file_writer = {}
file_writer.__index = file_writer

function file_writer.new(config)
    local self = setmetatable({}, file_writer)
    self.config = config or {}
    self.file_path = self.config.path
    self.file = nil
    self.buffer = {}
    self.buffer_size = self.config.buffer_size or 4096
    self.auto_flush = self.config.auto_flush or false

    return self
end

function file_writer:open()
    if self.file then
        return true
    end

    -- 确保目录存在
    local dir = xiyuan_path.dirname(self.file_path)
    local ok, err = ensure_dir(dir)
    if not ok then
        return false, "Cannot create directory: " .. tostring(err)
    end

    -- 打开文件
    self.file, err = io.open(self.file_path, "a")
    if not self.file then
        return false, "Cannot open file: " .. err
    end

    -- 设置缓冲
    self.file:setvbuf("line")

    return true
end

function file_writer:write(level, message, meta)
    local ok, err = self:open()
    if not ok then
        return false, err
    end

    local line
    if meta and meta.module then
        line = string.format("[%s][%s][%s] %s\n",
            get_timestamp(), level, meta.module, message)
    else
        line = string.format("[%s][%s] %s\n",
            get_timestamp(), level, message)
    end

    local result, err = self.file:write(line)
    if not result then
        return false, err
    end

    if self.auto_flush then
        self.file:flush()
    end

    return true
end

function file_writer:flush()
    if self.file then
        self.file:flush()
    end
    return true
end

function file_writer:close()
    if self.file then
        self.file:flush()
        self.file:close()
        self.file = nil
    end
    return true
end

function file_writer:rotate(new_path)
    self:close()

    if new_path then
        self.file_path = new_path
    end

    return self:open()
end

file_writer.__index = file_writer

-- ============================================
-- 环形缓冲区输出器
-- ============================================

local ring_writer = {}
ring_writer.__index = ring_writer

function ring_writer.new(config)
    local self = setmetatable({}, ring_writer)
    self.config = config or {}
    self.max_lines = self.config.max_lines or 1000
    self.lines = {}
    self.count = 0

    return self
end

function ring_writer:write(level, message, meta)
    local line
    if meta and meta.module then
        line = string.format("[%s][%s][%s] %s",
            get_timestamp(), level, meta.module, message)
    else
        line = string.format("[%s][%s] %s",
            get_timestamp(), level, message)
    end

    if #self.lines >= self.max_lines then
        table.remove(self.lines, 1)
    end

    table.insert(self.lines, line)
    self.count = self.count + 1

    return true
end

function ring_writer:flush()
    -- 环形缓冲区不需要刷新
    return true
end

function ring_writer:close()
    return true
end

function ring_writer:get_lines(start, count)
    start = start or 1
    count = count or #self.lines

    local lines = {}
    for i = start, math.min(start + count - 1, #self.lines) do
        table.insert(lines, self.lines[i])
    end

    return lines
end

function ring_writer:clear()
    self.lines = {}
    self.count = 0
end

ring_writer.__index = ring_writer

-- ============================================
-- Syslog 输出器
-- ============================================

local syslog_writer = {}
syslog_writer.__index = syslog_writer

-- Syslog 级别映射
local SYSLOG_LEVELS = {
    TRACE = 7,     -- LOG_DEBUG
    DEBUG = 7,
    INFO = 6,     -- LOG_INFO
    WARN = 4,     -- LOG_WARNING
    ERROR = 3,    -- LOG_ERR
    FATAL = 2,    -- LOG_CRIT
}

function syslog_writer.new(config)
    local self = setmetatable({}, syslog_writer)
    self.config = config or {}
    self.ident = self.config.ident or "xiyuan"
    self.facility = self.config.facility or "local0"
    self.connected = false

    return self
end

function syslog_writer:connect()
    if self.connected then
        return true
    end

    -- 尝试使用luasocket或C扩展连接syslog
    local socket
    local ok, mod = pcall(require, "socket")
    if ok then
        socket = mod
    else
        ok, mod = pcall(require, "xiyuan_socket")
        if ok then
            socket = mod
        end
    end

    if not socket then
        return false, "No socket library available"
    end

    -- Unix domain socket
    local udp, err = socket.udp()
    if not udp then
        return false, err
    end

    udp:setpeername("/dev/log")
    self.socket = udp
    self.connected = true

    return true
end

function syslog_writer:write(level, message, meta)
    local ok, err = self:connect()
    if not ok then
        return false, err
    end

    local priority = SYSLOG_LEVELS[level] or 6
    local tag = meta and meta.module or self.ident
    local line = "<" .. tostring(priority) .. ">" .. tag .. ": " .. message

    self.socket:send(line .. "\n")
    return true
end

function syslog_writer:flush()
    return true
end

function syslog_writer:close()
    if self.socket then
        self.socket:close()
        self.socket = nil
        self.connected = false
    end
    return true
end

syslog_writer.__index = syslog_writer

-- ============================================
-- 工厂函数
-- ============================================

--- 创建控制台输出器
function xiyuan_log_writer.console(config)
    return console_writer.new(config)
end

--- 创建文件输出器
function xiyuan_log_writer.file(config)
    return file_writer.new(config)
end

--- 创建环形缓冲区输出器
function xiyuan_log_writer.ring(config)
    return ring_writer.new(config)
end

--- 创建 syslog 输出器
function xiyuan_log_writer.syslog(config)
    return syslog_writer.new(config)
end

--- 根据类型创建输出器
function xiyuan_log_writer.create(config)
    local writer_type = config.type or "console"

    if writer_type == "console" then
        return xiyuan_log_writer.console(config)
    elseif writer_type == "file" then
        return xiyuan_log_writer.file(config)
    elseif writer_type == "ring" then
        return xiyuan_log_writer.ring(config)
    elseif writer_type == "syslog" then
        return xiyuan_log_writer.syslog(config)
    else
        return xiyuan_log_writer.console(config)
    end
end

return xiyuan_log_writer

---
--- 汐源邮箱日志轮转
--- 支持按时间、大小、日期轮转
---

local xiyuan_log_rotation = {}

-- ============================================
-- 工具函数
-- ============================================

local xiyuan_path = require("xiyuan.xiyuan_utils").path
local xiyuan_string = require("xiyuan.xiyuan_utils").string
local xiyuan_utils = require("xiyuan.xiyuan_utils")

-- ============================================
-- 轮转类型
-- ============================================

local ROTATION_TYPES = {
    NONE = "none",
    DAILY = "daily",
    WEEKLY = "weekly",
    MONTHLY = "monthly",
    SIZE = "size",
}

xiyuan_log_rotation.ROTATION_TYPES = ROTATION_TYPES

-- ============================================
-- 文件信息
-- ============================================

--- 获取文件信息
local function get_file_info(path)
    local file = io.open(path, "r")
    if not file then
        return nil
    end

    local stat = file:seek("stat")
    file:close()

    return {
        size = stat.size,
        mtime = stat.modification,
    }
end

--- 解析文件名
local function parse_filename(path)
    local dirname = xiyuan_path.dirname(path)
    local basename = xiyuan_path.basename(path)
    local ext = xiyuan_path.extname(basename)
    local name = basename:sub(1, -#ext - 1)

    return {
        dirname = dirname,
        name = name,
        ext = ext,
        path = path,
    }
end

--- 生成轮转文件名
local function generate_rotated_name(base_path, suffix)
    local parsed = parse_filename(base_path)
    local timestamp = os.date("%Y%m%d_%H%M%S")
    local filename = string.format("%s.%s%s%s",
        parsed.name, suffix or "", timestamp, parsed.ext)
    return xiyuan_path.join(parsed.dirname, filename)
end

--- 获取日期后缀
local function get_date_suffix(rotation_type)
    if rotation_type == ROTATION_TYPES.DAILY then
        return os.date("%Y%m%d")
    elseif rotation_type == ROTATION_TYPES.WEEKLY then
        -- ISO 周数
        local year, week = os.date("%Y%W")
        return year .. "_week" .. week
    elseif rotation_type == ROTATION_TYPES.MONTHLY then
        return os.date("%Y%m")
    else
        return ""
    end
end

-- ============================================
-- 轮转检查器
-- ============================================

local rotation_checker = {}
rotation_checker.__index = rotation_checker

function rotation_checker.new(config)
    local self = setmetatable({}, rotation_checker)

    self.file_path = config.path
    self.rotation_type = config.rotation_type or ROTATION_TYPES.DAILY
    self.max_size = config.max_size or 10 * 1024 * 1024  -- 10MB
    self.max_age = config.max_age or 7  -- 天数
    self.max_files = config.max_files or 10

    self.last_check_time = 0
    self.last_rotation_time = 0
    self.current_file_size = 0

    -- 解析 max_size
    if type(self.max_size) == "string" then
        self.max_size = xiyuan_utils.string.parse_size(self.max_size)
    end

    return self
end

function rotation_checker:check()
    local now = os.time()

    -- 检查是否需要轮转
    local should_rotate = false
    local reason = ""

    -- 大小检查
    if self.rotation_type == ROTATION_TYPES.SIZE then
        local info = get_file_info(self.file_path)
        if info then
            self.current_file_size = info.size
            if info.size >= self.max_size then
                should_rotate = true
                reason = "size"
            end
        end
    end

    -- 时间检查
    if not should_rotate and self.rotation_type ~= ROTATION_TYPES.NONE then
        local last_time = self.last_rotation_time
        if last_time == 0 then
            local info = get_file_info(self.file_path)
            if info then
                last_time = info.mtime
            end
        end

        if last_time > 0 then
            local should_rotate_time = false

            if self.rotation_type == ROTATION_TYPES.DAILY then
                local last_day = os.date("*t", last_time)
                local today = os.date("*t", now)
                should_rotate_time = last_day.yday ~= today.yday
            elseif self.rotation_type == ROTATION_TYPES.WEEKLY then
                local last_week = os.date("%Y%W", last_time)
                local this_week = os.date("%Y%W", now)
                should_rotate_time = last_week ~= this_week
            elseif self.rotation_type == ROTATION_TYPES.MONTHLY then
                local last_month = os.date("%Y%m", last_time)
                local this_month = os.date("%Y%m", now)
                should_rotate_time = last_month ~= this_month
            end

            if should_rotate_time then
                should_rotate = true
                reason = "time"
            end
        end
    end

    if should_rotate then
        self.last_rotation_time = now
    end

    return should_rotate, reason
end

function rotation_checker:get_rotated_name()
    if self.rotation_type == ROTATION_TYPES.SIZE then
        return generate_rotated_name(self.file_path, "size_")
    else
        local suffix = get_date_suffix(self.rotation_type)
        return generate_rotated_name(self.file_path, suffix .. "_")
    end
end

rotation_checker.__index = rotation_checker

-- ============================================
-- 轮转执行器
-- ============================================

local rotation_executor = {}
rotation_executor.__index = rotation_executor

function rotation_executor.new(config)
    local self = setmetatable({}, rotation_executor)

    self.file_path = config.path
    self.max_age = config.max_age or 7
    self.max_files = config.max_files or 10
    self.compress = config.compress or false

    return self
end

function rotation_executor:rotate(new_path)
    new_path = new_path or generate_rotated_name(self.file_path)

    -- 检查原文件是否存在
    local file = io.open(self.file_path, "r")
    if not file then
        return true  -- 没有文件需要轮转
    end
    file:close()

    -- 重命名当前文件
    local ok, err = os.rename(self.file_path, new_path)
    if not ok then
        return false, "Cannot rename log file: " .. tostring(err)
    end

    return true, new_path
end

function rotation_executor:cleanup()
    -- 获取所有轮转文件
    local parsed = parse_filename(self.file_path)
    local pattern = xiyuan_path.join(parsed.dirname, parsed.name .. ".*" .. parsed.ext)

    local files = {}
    for path in io.popen("ls -1 " .. pattern:gsub(" ", "\\ ") .. " 2>/dev/null"):lines() do
        local info = get_file_info(path)
        if info then
            table.insert(files, {
                path = path,
                mtime = info.mtime,
                size = info.size,
            })
        end
    end

    if #files == 0 then
        return true
    end

    -- 按修改时间排序
    table.sort(files, function(a, b)
        return a.mtime < b.mtime
    end)

    -- 删除过旧的文件
    local now = os.time()
    local cutoff = now - self.max_age * 24 * 3600

    for _, file in ipairs(files) do
        if file.mtime < cutoff then
            os.remove(file.path)
        end
    end

    -- 删除多余的文件
    while #files > self.max_files do
        os.remove(files[1].path)
        table.remove(files, 1)
    end

    return true
end

function rotation_executor:compress_file(path)
    -- 简单的 gzip 压缩
    local ok = os.execute("gzip -f " .. path)
    return ok
end

rotation_executor.__index = rotation_executor

-- ============================================
-- 轮转管理器
-- ============================================

local rotation_manager = {}
rotation_manager.__index = rotation_manager

function rotation_manager.new(config)
    local self = setmetatable({}, rotation_manager)

    self.checker = rotation_checker.new(config)
    self.executor = rotation_executor.new(config)
    self.writer = nil  -- 将在初始化时设置

    return self
end

function rotation_manager:set_writer(writer)
    self.writer = writer
end

function rotation_manager:check_and_rotate()
    local should_rotate, reason = self.checker:check()
    if not should_rotate then
        return false
    end

    local new_path = self.checker:get_rotated_name()

    -- 执行轮转
    local ok, err = self.executor:rotate(new_path)
    if not ok then
        return false, err
    end

    -- 压缩旧文件
    if self.executor.compress and new_path then
        self.executor:compress_file(new_path)
    end

    -- 清理旧文件
    self.executor:cleanup()

    -- 重新打开日志文件
    if self.writer and self.writer.rotate then
        self.writer:rotate()
    end

    return true, new_path
end

rotation_manager.__index = rotation_manager

-- ============================================
-- 工厂函数
-- ============================================

--- 创建轮转管理器
function xiyuan_log_rotation.new(config)
    return rotation_manager.new(config)
end

--- 创建轮转检查器
function xiyuan_log_rotation.checker(config)
    return rotation_checker.new(config)
end

--- 创建轮转执行器
function xiyuan_log_rotation.executor(config)
    return rotation_executor.new(config)
end

return xiyuan_log_rotation

--[[
XiYuanQuota - 配额管理

汐源邮箱 - 潮汐之源，连接无限

管理邮箱存储配额，监控使用情况，支持配额警告和限制。
]]

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

local XiYuanQuota = {}
XiYuanQuota.__index = XiYuanQuota
XiYuanQuota.__name = "XiYuanQuota"

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- 配额级别
XiYuanQuota.LEVEL = {
    NORMAL = "normal",         -- 正常 (< 70%)
    WARNING = "warning",       -- 警告 (70-85%)
    CRITICAL = "critical",     -- 危险 (85-95%)
    FULL = "full",            -- 满了 (> 95%)
}

--- 配额单位
XiYuanQuota.UNIT = {
    BYTES = "B",
    KB = "KB",
    MB = "MB",
    GB = "GB",
}

--- 默认配额配置
XiYuanQuota.DEFAULTS = {
    total_quota = 10 * 1024 * 1024 * 1024,  -- 10GB
    warning_threshold = 0.70,   -- 70%
    critical_threshold = 0.85, -- 85%
    full_threshold = 0.95,     -- 95%
    per_folder_limits = {},    -- 各文件夹限额
}

--- 默认文件夹限额 (相对于总配额的比例)
XiYuanQuota.DEFAULT_FOLDER_LIMITS = {
    INBOX = 0.50,      -- 收件箱最多 50%
    Drafts = 0.02,     -- 草稿箱 2%
    Sent = 0.20,       -- 已发送 20%
    Trash = 0.05,      -- 垃圾箱 5%
    Archive = 0.50,    -- 归档 50%
}

------------------------------------------------------------------------------
-- 类型定义
------------------------------------------------------------------------------

---@class QuotaStatus
---@field used number 已用空间
---@field total number 总配额
---@field available number 可用空间
---@field percentage number 使用百分比
---@field level string 配额级别
---@field messages_count number 邮件数量

---@class FolderQuota
---@field name string 文件夹名
---@field used number 已用空间
---@field limit number 限额
---@field percentage number 使用百分比
---@field level string 配额级别
---@field messages_count number 邮件数量

---@class QuotaWarning
---@field level string 警告级别
---@field message string 警告信息
---@field percentage number 使用百分比
---@field used number 已用空间
---@field available number 可用空间

------------------------------------------------------------------------------ @en Create new instance
-- 构造函数 @en Create new instance
------------------------------------------------------------------------------ @en Create new instance

--- function XiYuanQuota.new @en Function XiYuanQuota.new
function XiYuanQuota.new(options)
    local self = setmetatable({}, XiYuanQuota)

    self._options = {}
    for k, v in pairs(XiYuanQuota.DEFAULTS) do
        self._options[k] = options and options[k] or v
    end

    -- 应用默认文件夹限额
    for folder, ratio in pairs(XiYuanQuota.DEFAULT_FOLDER_LIMITS) do
        if not self._options.per_folder_limits[folder] then
            self._options.per_folder_limits[folder] = self._options.total_quota * ratio
        end
    end

    -- 当前使用情况
    self._usage = {
        total = 0,
        messages = 0,
        by_folder = {},
    }

    -- 配额历史
    self._history = {}

    -- 回调函数
    self._callbacks = {
        on_warning = nil,
        on_critical = nil,
        on_full = nil,
    }

    -- 上次警告级别
    self._last_level = XiYuanQuota.LEVEL.NORMAL

    return self
end

------------------------------------------------------------------------------
-- 使用情况更新
------------------------------------------------------------------------------

function XiYuanQuota:set_usage(total, messages)
    local prev_total = self._usage.total
    self._usage.total = total
    self._usage.messages = messages

    -- 记录历史
    table.insert(self._history, {
        timestamp = os.time(),
        total = total,
        messages = messages,
    })

    -- 只保留最近 100 条记录
    if #self._history > 100 then
        table.remove(self._history, 1)
    end

    -- 检查是否需要触发警告
    self:_check_warnings(prev_total, total)
end

function XiYuanQuota:update_folder_usage(folder, size, messages)
    self._usage.by_folder[folder] = {
        used = size,
        messages = messages,
    }
end

function XiYuanQuota:add_usage(size, message_count)
    self._usage.total = self._usage.total + size
    self._usage.messages = self._usage.messages + (message_count or 1)
end

function XiYuanQuota:remove_usage(size, message_count)
    self._usage.total = math.max(0, self._usage.total - size)
    self._usage.messages = math.max(0, self._usage.messages - (message_count or 1))
end

function XiYuanQuota:get_usage()
    return {
        total = self._usage.total,
        messages = self._usage.messages,
        by_folder = self._usage.by_folder,
    }
end

------------------------------------------------------------------------------
-- 配额查询
------------------------------------------------------------------------------

function XiYuanQuota:get_status()
    local used = self._usage.total
    local total = self._options.total_quota
    local available = math.max(0, total - used)
    local percentage = (total > 0) and (used / total) or 0

    return {
        used = used,
        total = total,
        available = available,
        percentage = percentage,
        level = self:_get_level(percentage),
        messages_count = self._usage.messages,
    }
end

function XiYuanQuota:get_folder_status(folder_name)
    local folder_usage = self._usage.by_folder[folder_name] or {used = 0, messages = 0}
    local folder_limit = self._options.per_folder_limits[folder_name] or self._options.total_quota
    local percentage = (folder_limit > 0) and (folder_usage.used / folder_limit) or 0

    return {
        name = folder_name,
        used = folder_usage.used,
        limit = folder_limit,
        percentage = percentage,
        available = math.max(0, folder_limit - folder_usage.used),
        level = self:_get_level(percentage),
        messages_count = folder_usage.messages,
    }
end

function XiYuanQuota:get_all_folder_status()
    local folders = {}
    for folder_name, _ in pairs(self._usage.by_folder) do
        table.insert(folders, self:get_folder_status(folder_name))
    end
    -- 按使用量排序
    table.sort(folders, function(a, b) return a.used > b.used end)
    return folders
end

function XiYuanQuota:_get_level(percentage)
    if percentage >= self._options.full_threshold then
        return XiYuanQuota.LEVEL.FULL
    elseif percentage >= self._options.critical_threshold then
        return XiYuanQuota.LEVEL.CRITICAL
    elseif percentage >= self._options.warning_threshold then
        return XiYuanQuota.LEVEL.WARNING
    else
        return XiYuanQuota.LEVEL.NORMAL
    end
end

------------------------------------------------------------------------------
-- 配额检查
------------------------------------------------------------------------------

function XiYuanQuota:can_receive(size)
    local status = self:get_status()
    return status.available >= size
end

function XiYuanQuota:can_store_in_folder(folder_name, size)
    local status = self:get_folder_status(folder_name)
    return status.available >= size
end

function XiYuanQuota:check_before_add(folder_name, size)
    local folder_status = self:get_folder_status(folder_name)
    local overall_status = self:get_status()

    local issues = {}

    -- 检查文件夹配额
    if folder_status.available < size then
        table.insert(issues, {
            type = "folder_quota",
            folder = folder_name,
            needed = size,
            available = folder_status.available,
            message = string.format("%s 文件夹空间不足 (需要 %.2f MB，可用 %.2f MB)",
                folder_name, size / 1024 / 1024, folder_status.available / 1024 / 1024),
        })
    end

    -- 检查总配额
    if overall_status.available < size then
        table.insert(issues, {
            type = "overall_quota",
            needed = size,
            available = overall_status.available,
            message = string.format("邮箱总空间不足 (需要 %.2f MB，可用 %.2f MB)",
                size / 1024 / 1024, overall_status.available / 1024 / 1024),
        })
    end

    return {
        allowed = #issues == 0,
        issues = issues,
    }
end

------------------------------------------------------------------------------
-- 警告系统
------------------------------------------------------------------------------

function XiYuanQuota:_check_warnings(prev_total, current_total)
    local status = self:get_status()
    local level = status.level

    -- 级别下降时不触发警告
    if self:_level_value(level) <= self:_level_value(self._last_level) then
        return
    end

    self._last_level = level

    -- 触发相应回调
    if level == XiYuanQuota.LEVEL.WARNING and self._callbacks.on_warning then
        self._callbacks.on_warning(self:_create_warning(status))
    elseif level == XiYuanQuota.LEVEL.CRITICAL and self._callbacks.on_critical then
        self._callbacks.on_critical(self:_create_warning(status))
    elseif level == XiYuanQuota.LEVEL.FULL and self._callbacks.on_full then
        self._callbacks.on_full(self:_create_warning(status))
    end
end

function XiYuanQuota:_create_warning(status)
    return {
        level = status.level,
        percentage = status.percentage,
        used = status.used,
        available = status.available,
        message = self:_get_warning_message(status),
    }
end

function XiYuanQuota:_get_warning_message(status)
    if status.level == XiYuanQuota.LEVEL.FULL then
        return string.format("邮箱已满！使用了 %.2f GB / %.2f GB",
            status.used / 1024 / 1024 / 1024,
            status.total / 1024 / 1024 / 1024)
    elseif status.level == XiYuanQuota.LEVEL.CRITICAL then
        return string.format("邮箱空间严重不足！已使用 %.1f%%，只剩 %.2f GB",
            status.percentage * 100,
            status.available / 1024 / 1024 / 1024)
    elseif status.level == XiYuanQuota.LEVEL.WARNING then
        return string.format("邮箱空间使用较多，已使用 %.1f%%，建议清理",
            status.percentage * 100)
    end
    return ""
end

function XiYuanQuota:_level_value(level)
    local levels = {
        [XiYuanQuota.LEVEL.NORMAL] = 0,
        [XiYuanQuota.LEVEL.WARNING] = 1,
        [XiYuanQuota.LEVEL.CRITICAL] = 2,
        [XiYuanQuota.LEVEL.FULL] = 3,
    }
    return levels[level] or 0
end

------------------------------------------------------------------------------
-- 配额配置
------------------------------------------------------------------------------

function XiYuanQuota:set_quota(total_bytes)
    self._options.total_quota = total_bytes

    -- 重新计算文件夹限额
    for folder, ratio in pairs(XiYuanQuota.DEFAULT_FOLDER_LIMITS) do
        if not self._options.per_folder_limits[folder] then
            self._options.per_folder_limits[folder] = total_bytes * ratio
        end
    end
end

function XiYuanQuota:get_quota()
    return self._options.total_quota
end

function XiYuanQuota:set_folder_limit(folder_name, limit_bytes)
    self._options.per_folder_limits[folder_name] = limit_bytes
end

function XiYuanQuota:get_folder_limit(folder_name)
    return self._options.per_folder_limits[folder_name] or self._options.total_quota
end

function XiYuanQuota:set_thresholds(warning, critical, full)
    if warning then self._options.warning_threshold = warning end
    if critical then self._options.critical_threshold = critical end
    if full then self._options.full_threshold = full end
end

------------------------------------------------------------------------------
-- 回调
------------------------------------------------------------------------------

function XiYuanQuota:on_warning(callback)
    self._callbacks.on_warning = callback
end

function XiYuanQuota:on_critical(callback)
    self._callbacks.on_critical = callback
end

function XiYuanQuota:on_full(callback)
    self._callbacks.on_full = callback
end

------------------------------------------------------------------------------
-- 历史
------------------------------------------------------------------------------

function XiYuanQuota:get_history(days)
    days = days or 7
    local cutoff = os.time() - (days * 24 * 3600)

    local history = {}
    for _, entry in ipairs(self._history) do
        if entry.timestamp >= cutoff then
            table.insert(history, entry)
        end
    end

    return history
end

function XiYuanQuota:get_trend(days)
    days = days or 7
    local history = self:get_history(days)

    if #history < 2 then
        return {
            trend = "unknown",
            change = 0,
            daily_average = 0,
        }
    end

    local first = history[1]
    local last = history[#history]
    local change = last.total - first.total
    local days_span = (last.timestamp - first.timestamp) / 86400

    local trend
    if math.abs(change) < 1024 * 1024 then
        trend = "stable"
    elseif change > 0 then
        trend = "increasing"
    else
        trend = "decreasing"
    end

    return {
        trend = trend,
        change = change,
        change_mb = change / 1024 / 1024,
        daily_average = days_span > 0 and (change / days_span) or 0,
        daily_average_mb = days_span > 0 and (change / days_span / 1024 / 1024) or 0,
    }
end

------------------------------------------------------------------------------
-- 格式化
------------------------------------------------------------------------------

function XiYuanQuota.format_size(bytes)
    if bytes >= 1024 * 1024 * 1024 then
        return string.format("%.2f GB", bytes / 1024 / 1024 / 1024)
    elseif bytes >= 1024 * 1024 then
        return string.format("%.2f MB", bytes / 1024 / 1024)
    elseif bytes >= 1024 then
        return string.format("%.2f KB", bytes / 1024)
    else
        return string.format("%d B", bytes)
    end
end

function XiYuanQuota.format_percentage(value)
    return string.format("%.1f%%", value * 100)
end

------------------------------------------------------------------------------
-- 便捷函数
------------------------------------------------------------------------------

function XiYuanQuota.check_quota(used, total, options)
    local quota = XiYuanQuota.new(options)
    quota:set_usage(used, 0)
    return quota:get_status()
end

return XiYuanQuota

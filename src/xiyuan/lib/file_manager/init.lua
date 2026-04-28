--[[
    文件管理模块 / File Manager Module

    支持文件有效期设置、过期自动清理、附件管理
    Support file expiry, auto cleanup, and attachment management

    @module xiyuan.lib.file_manager
    @version 1.0
]]

local _M = {}

_M._VERSION = "1.0"

--------------------------------------------------------------------------------
-- 常量定义
--------------------------------------------------------------------------------

-- 文件状态
_M.STATUS = {
    ACTIVE = "active",
    EXPIRED = "expired",
    DELETED = "deleted",
    ARCHIVED = "archived"
}

-- 清理策略
_M.CLEANUP_POLICY = {
    AUTO = "auto",           -- 自动清理
    MANUAL = "manual",       -- 手动清理
    SCHEDULED = "scheduled" -- 定时清理
}

-- 清理条件
_M.CLEANUP_CONDITION = {
    EXPIRED = "expired",         -- 已过期
    NEVER_ACCESSED = "never_accessed",  -- 从未访问
    LOW_ACTIVITY = "low_activity",      -- 低活跃度
    LARGE_SIZE = "large_size",          -- 占用空间大
    OLD = "old"                         -- 旧文件
}

-- 默认配置
_M.DEFAULT_CONFIG = {
    default_expiry_days = 30,      -- 默认过期天数
    max_storage_gb = 10,          -- 最大存储(GD)
    auto_cleanup_enabled = true,    -- 自动清理
    cleanup_schedule = "daily",     -- 清理周期
    cleanup_condition = "expired",  -- 清理条件
    cleanup_threshold_days = 90,    -- 清理阈值(天)
    notify_before_cleanup = true,   -- 清理前通知
    preserve_starred = true        -- 保留星标文件
}

--------------------------------------------------------------------------------
-- 数据结构
--------------------------------------------------------------------------------

-- 文件记录
local files = {}

-- 清理任务
local cleanup_tasks = {}

--------------------------------------------------------------------------------
-- 工具函数
--------------------------------------------------------------------------------

local function generate_id(prefix)
    prefix = prefix or "file"
    return string.format("%s_%s_%d", prefix, math.random(1000000, 9999999), os.time())
end

local function deep_copy(obj)
    if type(obj) ~= "table" then
        return obj
    end
    local copy = {}
    for k, v in pairs(obj) do
        copy[k] = deep_copy(v)
    end
    return copy
end

-- 配置 (在 deep_copy 定义之后)
local config = deep_copy(_M.DEFAULT_CONFIG)

local function format_timestamp(ts)
    return os.date("%Y-%m-%d %H:%M:%S", ts)
end

local function days_to_seconds(days)
    return days * 24 * 3600
end

local function format_size(bytes)
    if bytes < 1024 then
        return bytes .. " B"
    elseif bytes < 1024 * 1024 then
        return string.format("%.1f KB", bytes / 1024)
    elseif bytes < 1024 * 1024 * 1024 then
        return string.format("%.1f MB", bytes / 1024 / 1024)
    else
        return string.format("%.2f GB", bytes / 1024 / 1024 / 1024)
    end
end

--------------------------------------------------------------------------------
-- 文件管理
--------------------------------------------------------------------------------

--[[
    添加文件记录
    @param file_info table 文件信息
        - name: string 文件名
        - size: number 文件大小
        - type: string 文件类型
        - path: string 文件路径
    @param options table 选项
        - expiry_days: number 过期天数
        - starred: boolean 是否星标
        - tags: table 标签
    @return string 文件ID
]]
function _M.add_file(file_info, options)
    options = options or {}

    local file_id = generate_id("file")

    -- 计算过期时间
    local expiry_days = options.expiry_days or config.default_expiry_days
    local expires_at = os.time() + days_to_seconds(expiry_days)

    local file = {
        id = file_id,
        name = file_info.name,
        size = file_info.size or 0,
        type = file_info.type or "unknown",
        path = file_info.path or "",
        status = _M.STATUS.ACTIVE,
        starred = options.starred or false,
        tags = options.tags or {},
        created_at = os.time(),
        updated_at = os.time(),
        accessed_at = os.time(),
        expires_at = expires_at,
        last_cleanup_check = nil,
        metadata = file_info.metadata or {}
    }

    files[file_id] = file
    return file_id
end

--[[
    获取文件信息
    @param file_id string 文件ID
    @return table 文件信息
]]
function _M.get_file(file_id)
    return files[file_id]
end

--[[
    更新文件
    @param file_id string 文件ID
    @param updates table 更新内容
    @return boolean 是否成功
]]
function _M.update_file(file_id, updates)
    local file = files[file_id]
    if not file then
        return false
    end

    if updates.name then
        file.name = updates.name
    end
    if updates.starred ~= nil then
        file.starred = updates.starred
    end
    if updates.tags then
        file.tags = updates.tags
    end
    if updates.size then
        file.size = updates.size
    end

    file.updated_at = os.time()
    return true
end

--[[
    访问文件 (更新访问时间)
    @param file_id string 文件ID
    @return boolean 是否成功
]]
function _M.access_file(file_id)
    local file = files[file_id]
    if not file then
        return false
    end

    file.accessed_at = os.time()
    return true
end

--[[
    删除文件
    @param file_id string 文件ID
    @param permanent boolean 是否永久删除
    @return boolean 是否成功
]]
function _M.delete_file(file_id, permanent)
    local file = files[file_id]
    if not file then
        return false
    end

    if permanent then
        files[file_id] = nil
    else
        file.status = _M.STATUS.DELETED
        file.deleted_at = os.time()
    end

    return true
end

--[[
    获取文件列表
    @param options table 查询选项
    @return table 文件列表
]]
function _M.list_files(options)
    options = options or {}
    local result = {}

    for _, file in pairs(files) do
        local include = true

        -- 状态过滤
        if options.status and file.status ~= options.status then
            include = false
        end

        -- 星标过滤
        if options.starred and not file.starred then
            include = false
        end

        -- 标签过滤
        if options.tag then
            local has_tag = false
            for _, tag in ipairs(file.tags) do
                if tag == options.tag then
                    has_tag = true
                    break
                end
            end
            if not has_tag then
                include = false
            end
        end

        -- 类型过滤
        if options.type and file.type ~= options.type then
            include = false
        end

        if include then
            table.insert(result, deep_copy(file))
        end
    end

    -- 排序
    local sort_by = options.sort_by or "updated_at"
    table.sort(result, function(a, b)
        return (a[sort_by] or 0) > (b[sort_by] or 0)
    end)

    return result
end

--------------------------------------------------------------------------------
-- 过期管理
--------------------------------------------------------------------------------

--[[
    设置文件过期时间
    @param file_id string 文件ID
    @param expiry_days number 过期天数
    @return boolean 是否成功
]]
function _M.set_expiry(file_id, expiry_days)
    local file = files[file_id]
    if not file then
        return false
    end

    file.expires_at = os.time() + days_to_seconds(expiry_days)
    file.updated_at = os.time()
    return true
end

--[[
    延长过期时间
    @param file_id string 文件ID
    @param days number 延长的天数
    @return boolean 是否成功
]]
function _M.extend_expiry(file_id, days)
    local file = files[file_id]
    if not file then
        return false
    end

    local additional = days_to_seconds(days)
    file.expires_at = (file.expires_at or os.time()) + additional
    file.updated_at = os.time()
    return true
end

--[[
    获取即将过期的文件
    @param days number 多少天内过期
    @return table 文件列表
]]
function _M.get_expiring_files(days)
    days = days or 7
    local threshold = os.time() + days_to_seconds(days)
    local result = {}

    for _, file in pairs(files) do
        if file.status == _M.STATUS.ACTIVE and file.expires_at then
            if file.expires_at <= threshold then
                table.insert(result, deep_copy(file))
            end
        end
    end

    -- 按过期时间排序
    table.sort(result, function(a, b)
        return (a.expires_at or 0) < (b.expires_at or 0)
    end)

    return result
end

--------------------------------------------------------------------------------
-- 清理管理
--------------------------------------------------------------------------------

--[[
    执行清理
    @param options table 清理选项
        - condition: string 清理条件
        - dry_run: boolean 模拟运行
        - preserve_starred: boolean 保留星标
        - preserve_tagged: table 保留的标签
    @return table 清理结果
]]
function _M.cleanup(options)
    options = options or {}
    options.condition = options.condition or config.cleanup_condition
    options.preserve_starred = options.preserve_starred ~= nil and options.preserve_starred or config.preserve_starred

    local result = {
        scanned = 0,
        cleaned = 0,
        preserved = 0,
        freed_size = 0,
        files = {}
    }

    for _, file in pairs(files) do
        if file.status == _M.STATUS.ACTIVE then
            result.scanned = result.scanned + 1
            local should_clean = false
            local reason = nil

            -- 检查是否应该清理
            if options.condition == _M.CLEANUP_CONDITION.EXPIRED then
                if file.expires_at and os.time() > file.expires_at then
                    should_clean = true
                    reason = "expired"
                end
            elseif options.condition == _M.CLEANUP_CONDITION.OLD then
                local age_days = (os.time() - (file.updated_at or 0)) / 86400
                if age_days > config.cleanup_threshold_days then
                    should_clean = true
                    reason = "old"
                end
            elseif options.condition == _M.CLEANUP_CONDITION.NEVER_ACCESSED then
                if file.accessed_at == file.created_at then
                    should_clean = true
                    reason = "never_accessed"
                end
            end

            -- 检查是否保留
            if should_clean then
                if options.preserve_starred and file.starred then
                    result.preserved = result.preserved + 1
                    should_clean = false
                end

                if options.preserve_tagged then
                    for _, tag in ipairs(file.tags) do
                        if options.preserve_tagged[tag] then
                            result.preserved = result.preserved + 1
                            should_clean = false
                            break
                        end
                    end
                end
            end

            if should_clean then
                if not options.dry_run then
                    file.status = _M.STATUS.EXPIRED
                    file.last_cleanup_check = os.time()
                end

                result.cleaned = result.cleaned + 1
                result.freed_size = result.freed_size + (file.size or 0)
                table.insert(result.files, {
                    id = file.id,
                    name = file.name,
                    reason = reason
                })
            end
        end
    end

    return result
end

--[[
    创建定时清理任务
    @param options table 任务选项
        - schedule: string cron表达式
        - condition: string 清理条件
    @return string 任务ID
]]
function _M.create_cleanup_task(options)
    options = options or {}

    local task_id = generate_id("cleanup")
    local task = {
        id = task_id,
        schedule = options.schedule or config.cleanup_schedule,
        condition = options.condition or config.cleanup_condition,
        enabled = true,
        last_run = nil,
        next_run = os.time() + 86400,
        created_at = os.time()
    }

    cleanup_tasks[task_id] = task
    return task_id
end

--[[
    获取清理任务列表
    @return table 任务列表
]]
function _M.list_cleanup_tasks()
    local result = {}
    for _, task in pairs(cleanup_tasks) do
        table.insert(result, deep_copy(task))
    end
    return result
end

--------------------------------------------------------------------------------
-- 存储统计
--------------------------------------------------------------------------------

--[[
    获取存储统计
    @return table 统计数据
]]
function _M.get_storage_stats()
    local stats = {
        total_files = 0,
        active_files = 0,
        expired_files = 0,
        deleted_files = 0,
        total_size = 0,
        active_size = 0,
        by_type = {},
        by_tag = {},
        storage_limit = config.max_storage_gb * 1024 * 1024 * 1024,
        usage_percentage = 0
    }

    for _, file in pairs(files) do
        stats.total_files = stats.total_files + 1
        stats.total_size = stats.total_size + (file.size or 0)

        if file.status == _M.STATUS.ACTIVE then
            stats.active_files = stats.active_files + 1
            stats.active_size = stats.active_size + (file.size or 0)

            -- 按类型统计
            stats.by_type[file.type] = (stats.by_type[file.type] or 0) + 1

            -- 按标签统计
            for _, tag in ipairs(file.tags) do
                stats.by_tag[tag] = (stats.by_tag[tag] or 0) + 1
            end
        elseif file.status == _M.STATUS.EXPIRED then
            stats.expired_files = stats.expired_files + 1
        elseif file.status == _M.STATUS.DELETED then
            stats.deleted_files = stats.deleted_files + 1
        end
    end

    stats.formatted_total_size = format_size(stats.total_size)
    stats.formatted_active_size = format_size(stats.active_size)
    stats.usage_percentage = math.floor(stats.active_size / stats.storage_limit * 100)

    return stats
end

--------------------------------------------------------------------------------
-- 配置管理
--------------------------------------------------------------------------------

--[[
    设置配置
    @param cfg table 配置
]]
function _M.set_config(cfg)
    if cfg.default_expiry_days then
        config.default_expiry_days = cfg.default_expiry_days
    end
    if cfg.max_storage_gb then
        config.max_storage_gb = cfg.max_storage_gb
    end
    if cfg.auto_cleanup_enabled ~= nil then
        config.auto_cleanup_enabled = cfg.auto_cleanup_enabled
    end
    if cfg.cleanup_threshold_days then
        config.cleanup_threshold_days = cfg.cleanup_threshold_days
    end
end

--[[
    获取配置
    @return table 配置
]]
function _M.get_config()
    return deep_copy(config)
end

--------------------------------------------------------------------------------
-- 模块导出
--------------------------------------------------------------------------------

return _M

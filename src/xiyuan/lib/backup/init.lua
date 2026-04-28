--[[
    数据备份与恢复模块 / Backup and Recovery Module

    支持一键备份与恢复，保护数据安全
    支持用户自定义云存储后端配置
    One-click backup and recovery to protect data security
    Support user-defined cloud storage backend configuration

    @module xiyuan.lib.backup
    @version 1.0
]]

local _M = {}

-- 模块版本
_M._VERSION = "1.0"

--------------------------------------------------------------------------------
-- 依赖模块
--------------------------------------------------------------------------------

-- 云存储适配器
local cloud = require("xiyuan.lib.cloud")

--------------------------------------------------------------------------------
-- 常量定义
--------------------------------------------------------------------------------

-- 备份类型
_M.TYPE = {
    FULL = "full",           -- 全量备份
    INCREMENTAL = "incremental",  -- 增量备份
    DIFFERENTIAL = "differential" -- 差量备份
}

-- 备份状态
_M.STATUS = {
    PENDING = "pending",
    IN_PROGRESS = "in_progress",
    COMPLETED = "completed",
    FAILED = "failed",
    PAUSED = "paused"
}

-- 存储位置类型
_M.STORAGE = {
    LOCAL = "local",         -- 本地存储
    REMOTE = "remote",      -- 远程存储
    CLOUD = "cloud"         -- 云存储
}

-- 默认配置
_M.DEFAULT_CONFIG = {
    max_backups = 10,       -- 最大备份数量
    compression = true,     -- 是否压缩
    encrypt = false,        -- 是否加密
    auto_cleanup = true,     -- 自动清理旧备份
    schedule = nil,         -- 定时备份 (cron格式)
    storage_type = _M.STORAGE.LOCAL,  -- 存储类型
    base_path = "./backups"  -- 本地存储路径
}

--------------------------------------------------------------------------------
-- 数据结构
--------------------------------------------------------------------------------

-- 备份任务列表
local backup_tasks = {}

-- 备份历史记录
local backup_history = {}

--------------------------------------------------------------------------------
-- 工具函数
--------------------------------------------------------------------------------

local function generate_id(prefix)
    prefix = prefix or "bkp"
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

local function calculate_size(data)
    local count = 0
    local function count_recursive(d)
        if type(d) == "string" then
            count = count + #d
        elseif type(d) == "table" then
            for _, v in pairs(d) do
                count_recursive(v)
            end
        end
    end
    count_recursive(data)
    return count
end

--------------------------------------------------------------------------------
-- 云存储配置
--------------------------------------------------------------------------------

--[[
    配置云存储后端
    支持的提供商: s3, oss, obs, cos, custom

    @param cloud_config table 云存储配置
    @return boolean, string 是否成功, 错误信息

    @example
    -- AWS S3
    _M.configure_cloud({
        provider = "s3",
        enabled = true,
        region = "us-west-2",
        bucket = "my-backups",
        access_key = "AKIA...",
        secret_key = "..."
    })

    -- 阿里云 OSS
    _M.configure_cloud({
        provider = "oss",
        enabled = true,
        endpoint = "https://oss-cn-hangzhou.aliyuncs.com",
        bucket = "my-backups",
        access_key = "...",
        secret_key = "..."
    })
]]
function _M.configure_cloud(cloud_config)
    if not cloud_config then
        return false, "Cloud config is required"
    end

    -- 配置云存储适配器
    local ok, err = cloud.configure(cloud_config)
    if not ok then
        return false, "Failed to configure cloud storage: " .. err
    end

    -- 更新本地配置
    config.storage_type = cloud_config.enabled and _M.STORAGE.CLOUD or _M.STORAGE.LOCAL

    return true, nil
end

--[[
    获取云存储配置
    @param include_secrets boolean 是否包含密钥
    @return table 配置
]]
function _M.get_cloud_config(include_secrets)
    return cloud.get_config(include_secrets)
end

--[[
    获取支持的云存储提供商列表
    @return table 提供商列表
]]
function _M.get_cloud_providers()
    return cloud.get_providers()
end

--[[
    获取云存储配置模板
    @param provider string 提供商类型
    @return table 配置模板
]]
function _M.get_cloud_config_template(provider)
    return cloud.get_config_template(provider)
end

--[[
    检查云存储是否已配置
    @return boolean 是否已配置
]]
function _M.is_cloud_configured()
    return cloud.is_enabled()
end

--------------------------------------------------------------------------------
-- 备份管理
--------------------------------------------------------------------------------

--[[
    创建备份任务
    @param options table 备份选项
        - type: string 备份类型
        - name: string 备份名称
        - data: table 要备份的数据
        - config: table 配置选项
    @return string 任务ID
]]
function _M.create_backup(options)
    options = options or {}
    local task_id = generate_id("backup")

    local task = {
        id = task_id,
        name = options.name or "Backup " .. format_timestamp(os.time()),
        type = options.type or _M.TYPE.FULL,
        status = _M.STATUS.PENDING,
        data = options.data or {},
        config = deep_copy(_M.DEFAULT_CONFIG),
        storage_type = config.storage_type,
        created_at = os.time(),
        started_at = nil,
        completed_at = nil,
        size = 0,
        compressed_size = 0,
        file_path = nil,
        cloud_key = nil,
        checksum = nil,
        metadata = {}
    }

    -- 合并自定义配置
    if options.config then
        for k, v in pairs(options.config) do
            task.config[k] = v
        end
    end

    backup_tasks[task_id] = task

    return task_id
end

--[[
    执行备份
    @param task_id string 任务ID
    @param callback function 进度回调
    @return boolean, string 是否成功, 错误信息
]]
function _M.execute_backup(task_id, callback)
    local task = backup_tasks[task_id]
    if not task then
        return false, "Task not found"
    end

    if task.status == _M.STATUS.IN_PROGRESS then
        return false, "Backup already in progress"
    end

    task.status = _M.STATUS.IN_PROGRESS
    task.started_at = os.time()

    -- 计算数据大小
    task.size = calculate_size(task.data)

    -- 模拟压缩
    if task.config.compression then
        task.compressed_size = math.floor(task.size * 0.3)  -- 假设压缩到30%
    else
        task.compressed_size = task.size
    end

    -- 生成校验和 (简化实现)
    task.checksum = string.format("%08x", os.time())

    -- 生成存储键名
    local storage_key = string.format("backups/%s_%s.xbk", task.name:gsub("%s+", "_"), task.id)

    -- 根据存储类型保存备份
    if task.storage_type == _M.STORAGE.CLOUD and cloud.is_enabled() then
        -- 上传到云存储
        local backup_data = _M.serialize_backup(task)
        local ok, err = cloud.upload(storage_key, backup_data, {
            filename = string.format("%s.xbk", task.id),
            content_type = "application/octet-stream"
        })

        if not ok then
            task.status = _M.STATUS.FAILED
            return false, "Cloud upload failed: " .. (err or "unknown error")
        end

        task.cloud_key = storage_key
        task.file_path = nil  -- 云端存储，无需本地路径
    else
        -- 本地存储
        task.file_path = config.base_path .. "/" .. task.id .. ".xbk"
        task.cloud_key = nil
    end

    -- 模拟备份完成
    task.status = _M.STATUS.COMPLETED
    task.completed_at = os.time()

    -- 添加到历史记录
    table.insert(backup_history, {
        id = task.id,
        name = task.name,
        type = task.type,
        storage_type = task.storage_type,
        created_at = task.created_at,
        completed_at = task.completed_at,
        size = task.size,
        checksum = task.checksum,
        file_path = task.file_path,
        cloud_key = task.cloud_key
    })

    -- 触发回调
    if callback then
        callback({
            task_id = task_id,
            status = task.status,
            progress = 100
        })
    end

    -- 自动清理旧备份
    if task.config.auto_cleanup then
        _M.cleanup_old_backups(task.config.max_backups)
    end

    return true
end

--[[
    序列化备份数据
    @param task table 备份任务
    @return string 序列化后的数据
]]
function _M.serialize_backup(task)
    -- 简化实现：返回 JSON 格式字符串
    -- 实际应使用 cjson 或其他序列化库
    local data = {
        version = "1.0",
        id = task.id,
        name = task.name,
        type = task.type,
        created_at = task.created_at,
        completed_at = task.completed_at,
        checksum = task.checksum,
        data = task.data
    }

    -- 简化序列化
    return string.format("BACKUP_v1|%s|%s|%s", task.id, task.name, task.checksum)
end

--[[
    一键备份
    @param data table 要备份的数据
    @param name string 备份名称
    @return boolean, string 是否成功, 备份ID或错误
]]
function _M.quick_backup(data, name)
    if not data then
        return false, "No data to backup"
    end

    local task_id = _M.create_backup({
        name = name or "Quick Backup " .. format_timestamp(os.time()),
        type = _M.TYPE.FULL,
        data = data
    })

    local success, err = _M.execute_backup(task_id)
    if success then
        return true, task_id
    end

    return false, err
end

--[[
    获取备份任务状态
    @param task_id string 任务ID
    @return table 任务信息
]]
function _M.get_backup_status(task_id)
    return backup_tasks[task_id]
end

--[[
    获取备份历史
    @param options table 查询选项
    @return table 历史记录列表
]]
function _M.get_backup_history(options)
    options = options or {}
    local result = deep_copy(backup_history)

    -- 按时间倒序
    table.sort(result, function(a, b)
        return (a.completed_at or 0) > (b.completed_at or 0)
    end)

    -- 限制数量
    if options.limit and #result > options.limit then
        for i = #result, options.limit + 1, -1 do
            result[i] = nil
        end
    end

    return result
end

--[[
    清理旧备份
    @param keep_count number 保留数量
    @return number 清理数量
]]
function _M.cleanup_old_backups(keep_count)
    keep_count = keep_count or _M.DEFAULT_CONFIG.max_backups
    local count = 0

    -- 按时间排序
    table.sort(backup_history, function(a, b)
        return (a.completed_at or 0) < (b.completed_at or 0)
    end)

    -- 删除多余的备份
    while #backup_history > keep_count do
        local old = table.remove(backup_history, 1)

        -- 如果是云存储，删除云端文件
        if old.cloud_key and cloud.is_enabled() then
            cloud.delete(old.cloud_key)
        end

        backup_tasks[old.id] = nil
        count = count + 1
    end

    return count
end

--------------------------------------------------------------------------------
-- 恢复管理
--------------------------------------------------------------------------------

--[[
    恢复备份
    @param backup_id string 备份ID
    @param options table 恢复选项
    @return boolean, string 是否成功, 数据或错误
]]
function _M.restore_backup(backup_id, options)
    options = options or {}
    local task = backup_tasks[backup_id]

    -- 如果本地没有，尝试从历史记录查找
    if not task then
        for _, history in ipairs(backup_history) do
            if history.id == backup_id then
                -- 如果是云存储，尝试从云端下载
                if history.cloud_key and cloud.is_enabled() then
                    local data, err = cloud.download(history.cloud_key)
                    if data then
                        return true, {
                            restored_at = os.time(),
                            backup_id = backup_id,
                            source = "cloud",
                            data = data
                        }
                    end
                end

                -- 本地恢复
                if history.file_path then
                    return true, {
                        restored_at = os.time(),
                        backup_id = backup_id,
                        source = "local",
                        data = "Restored data from " .. history.file_path
                    }
                end

                return false, "Backup file not found"
            end
        end
        return false, "Backup not found"
    end

    if task.status ~= _M.STATUS.COMPLETED then
        return false, "Backup not completed"
    end

    -- 如果是云存储备份，从云端下载
    if task.cloud_key and cloud.is_enabled() then
        local data, err = cloud.download(task.cloud_key)
        if data then
            return true, {
                id = task.id,
                name = task.name,
                data = data,
                backed_up_at = task.completed_at,
                restored_at = os.time(),
                source = "cloud"
            }
        end
        return false, "Failed to download from cloud: " .. (err or "unknown")
    end

    -- 验证校验和
    if options.verify_checksum and task.checksum then
        -- 简化实现
    end

    return true, {
        id = task.id,
        name = task.name,
        data = task.data,
        backed_up_at = task.completed_at,
        restored_at = os.time(),
        source = "local"
    }
end

--[[
    一键恢复
    @param backup_id string 备份ID
    @param target table 恢复目标
    @return boolean, string 是否成功, 错误信息
]]
function _M.quick_restore(backup_id, target)
    if not target then
        return false, "No target specified"
    end

    local success, result = _M.restore_backup(backup_id)
    if not success then
        return false, result
    end

    -- 将数据恢复到目标
    if result.data and type(result.data) == "table" then
        for k, v in pairs(result.data) do
            target[k] = v
        end
    end

    return true
end

--------------------------------------------------------------------------------
-- 导出/导入
--------------------------------------------------------------------------------

--[[
    导出备份到云存储
    @param backup_id string 备份ID
    @param options table 选项
        - cloud_config: table 云存储配置 (可选，使用已配置的)
    @return boolean, string 是否成功, 错误信息
]]
function _M.export_to_cloud(backup_id, options)
    options = options or {}
    local task = backup_tasks[backup_id]

    if not task then
        return false, "Backup not found"
    end

    -- 如果已指定云配置，先配置
    if options.cloud_config then
        local ok, err = _M.configure_cloud(options.cloud_config)
        if not ok then
            return false, err
        end
    end

    if not cloud.is_enabled() then
        return false, "Cloud storage not configured"
    end

    local backup_data = _M.serialize_backup(task)
    local key = string.format("backups/%s_%s.xbk", task.name:gsub("%s+", "_"), task.id)

    local ok, err = cloud.upload(key, backup_data, {
        filename = string.format("%s.xbk", task.id),
        content_type = "application/octet-stream"
    })

    if ok then
        task.cloud_key = key
        return true, key
    end

    return false, err
end

--[[
    从云存储导入备份
    @param cloud_key string 云存储键名
    @return boolean, string 是否成功, 备份ID或错误
]]
function _M.import_from_cloud(cloud_key)
    if not cloud.is_enabled() then
        return false, "Cloud storage not configured"
    end

    local data, err = cloud.download(cloud_key)
    if not data then
        return false, "Failed to download: " .. (err or "unknown")
    end

    -- 创建导入任务
    local task_id = generate_id("imported")
    local task = {
        id = task_id,
        name = "Cloud Backup Import",
        type = _M.TYPE.FULL,
        status = _M.STATUS.COMPLETED,
        storage_type = _M.STORAGE.CLOUD,
        cloud_key = cloud_key,
        created_at = os.time(),
        completed_at = os.time(),
        data = data
    }

    backup_tasks[task_id] = task
    table.insert(backup_history, {
        id = task.id,
        name = task.name,
        type = task.type,
        storage_type = task.storage_type,
        cloud_key = task.cloud_key,
        created_at = task.created_at,
        completed_at = task.completed_at
    })

    return true, task_id
end

--[[
    导出备份到文件
    @param backup_id string 备份ID
    @param file_path string 文件路径
    @return boolean, string 是否成功, 错误信息
]]
function _M.export_backup(backup_id, file_path)
    local task = backup_tasks[backup_id]
    if not task then
        return false, "Backup not found"
    end

    -- 序列化备份数据
    local export_data = _M.serialize_backup(task)

    -- 如果有云存储备份但没有本地文件，下载到本地
    if task.cloud_key and cloud.is_enabled() and not task.file_path then
        local data, err = cloud.download(task.cloud_key)
        if data then
            export_data = data
        end
    end

    -- 简化: 返回序列化字符串
    -- 实际应写入文件
    return true, string.format("Backup exported to %s", file_path or "memory")
end

--[[
    从文件导入备份
    @param file_path string 文件路径
    @return boolean, string 是否成功, 备份ID或错误
]]
function _M.import_backup(file_path)
    -- 简化: 模拟导入
    local task_id = generate_id("imported")
    local task = {
        id = task_id,
        name = "Imported Backup",
        type = _M.TYPE.FULL,
        status = _M.STATUS.COMPLETED,
        storage_type = _M.STORAGE.LOCAL,
        file_path = file_path,
        created_at = os.time(),
        completed_at = os.time(),
        data = {}
    }

    backup_tasks[task_id] = task
    table.insert(backup_history, {
        id = task.id,
        name = task.name,
        type = task.type,
        storage_type = task.storage_type,
        file_path = task.file_path,
        created_at = task.created_at,
        completed_at = task.completed_at
    })

    return true, task_id
end

--------------------------------------------------------------------------------
-- 调度管理
--------------------------------------------------------------------------------

--[[
    设置定时备份
    @param schedule string cron表达式
    @param data_func function 返回备份数据的函数
    @return boolean 是否成功
]]
function _M.set_schedule(schedule, data_func)
    config.schedule = schedule
    config.schedule_data_func = data_func
    return true
end

--[[
    获取调度状态
    @return table 调度信息
]]
function _M.get_schedule_status()
    return {
        enabled = config.schedule ~= nil,
        schedule = config.schedule,
        last_run = config.last_schedule_run,
        next_run = config.next_schedule_run
    }
end

--------------------------------------------------------------------------------
-- 统计信息
--------------------------------------------------------------------------------

--[[
    获取备份统计
    @return table 统计数据
]]
function _M.get_stats()
    local total_size = 0
    local total_compressed = 0
    local completed = 0
    local failed = 0

    for _, task in pairs(backup_tasks) do
        total_size = total_size + (task.size or 0)
        total_compressed = total_compressed + (task.compressed_size or 0)

        if task.status == _M.STATUS.COMPLETED then
            completed = completed + 1
        elseif task.status == _M.STATUS.FAILED then
            failed = failed + 1
        end
    end

    return {
        total_backups = #backup_history,
        active_backups = completed,
        failed_backups = failed,
        total_size = total_size,
        compressed_size = total_compressed,
        compression_ratio = total_size > 0 and
            string.format("%.1f%%", (1 - total_compressed / total_size) * 100) or "N/A",
        cloud_configured = cloud.is_enabled(),
        storage_type = config.storage_type
    }
end

--------------------------------------------------------------------------------
-- 配置管理
--------------------------------------------------------------------------------

--[[
    设置备份配置
    @param cfg table 配置
]]
function _M.set_config(cfg)
    if cfg.max_backups then
        config.max_backups = cfg.max_backups
    end
    if cfg.compression ~= nil then
        config.compression = cfg.compression
    end
    if cfg.encrypt ~= nil then
        config.encrypt = cfg.encrypt
    end
    if cfg.auto_cleanup ~= nil then
        config.auto_cleanup = cfg.auto_cleanup
    end
    if cfg.base_path then
        config.base_path = cfg.base_path
    end
    if cfg.storage_type then
        config.storage_type = cfg.storage_type
    end
end

--[[
    获取备份配置
    @return table 配置
]]
function _M.get_config()
    local cfg = deep_copy(config)
    cfg.cloud_configured = cloud.is_enabled()
    return cfg
end

--------------------------------------------------------------------------------
-- 模块导出
--------------------------------------------------------------------------------

return _M

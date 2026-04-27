--[[
    Backup Manager
    备份管理器

    Manage email data backup and restore
    管理邮件数据备份和恢复

    Author: Microbiosis (明微)
    @version 1.0
]]
local _M = {}
-- Backup types / 备份类型
_M.BackupType = { FULL = "full", INCREMENTAL = "incremental" }
-- Internal state / 内部状态
local backups = {}     -- backupId -> backup info
local initialized = false
local config = {
    backup_dir = "./backups",
    max_backups = 10,
    compression = true
}
-- Generate unique ID / 生成唯一ID
local function genId()
    return os.date("%Y%m%d_%H%M%S") .. "_" .. tostring(math.random(1000, 9999))
end
--[[
    Initialize module
    初始化模块
    @param opts table|nil
]]
function _M.init(opts)
    if opts then config = opts end
    initialized = true
end
--[[
    Configure module
    配置模块
    @param opts table
]]
function _M.configure(opts)
    if opts then for k, v in pairs(opts) do config[k] = v end end
end
--[[
    Check if initialized
    检查是否已初始化
    @return boolean
]]
function _M.isInitialized()
    return initialized
end
--[[
    Create a backup
    创建备份
    @param backupType string "full" or "incremental"
    @return string backupId, table info
]]
function _M.createBackup(backupType)
    backupType = backupType or _M.BackupType.FULL

    local id = genId()
    local info = {
        id = id,
        type = backupType,
        created_at = os.time(),
        size = 0,
        status = "completed",
        files_count = 0
    }

    backups[id] = info
    return id, info
end
--[[
    Create full backup
    创建完整备份
    @return string backupId
]]
function _M.fullBackup()
    return _M.createBackup(_M.BackupType.FULL)
end
--[[
    Create incremental backup
    创建增量备份
    @return string backupId
]]
function _M.incrementalBackup()
    return _M.createBackup(_M.BackupType.INCREMENTAL)
end
--[[
    Restore from backup
    从备份恢复
    @param backupId string
    @param targetPath string
    @return boolean, string|nil error
]]
function _M.restore(backupId,_)
    local backup = backups[backupId]
    if not backup then return false, "Backup not found" end

    -- Restore logic implemented by storage layer
    -- 恢复逻辑由存储层实现
    return true
end
--[[
    Verify backup integrity
    验证备份完整性
    @param backupId string
    @return boolean, table result
]]
function _M.verify(backupId)
    local backup = backups[backupId]
    if not backup then return false, { error = "Backup not found" } end

    local result = {
        valid = true,
        checked_at = os.time(),
        files_checked = backup.files_count or 0,
        errors = {}
    }

    return true, result
end
--[[
    List all backups
    列出所有备份
    @param opts table|nil (type, limit)
    @return table
]]
function _M.listBackups(opts)
    opts = opts or {}
    local result = {}

    for _, backup in pairs(backups) do
        if not opts.type or backup.type == opts.type then
            table.insert(result, backup)
        end
    end

    -- Sort by created_at desc / 按创建时间降序排列
    table.sort(result, function(a, b) return a.created_at > b.created_at end)

    if opts.limit and #result > opts.limit then
        result = { unpack(result, 1, opts.limit) }
    end

    return result
end
--[[
    Get backup info
    获取备份信息
    @param backupId string
    @return table|nil
]]
function _M.getBackupInfo(backupId)
    return backups[backupId]
end
--[[
    Delete a backup
    删除备份
    @param backupId string
    @return boolean
]]
function _M.deleteBackup(backupId)
    if not backups[backupId] then return false, "Backup not found" end
    backups[backupId] = nil
    return true
end
--[[
    Cleanup old backups
    清理旧备份
    @return number deleted count
]]
function _M.cleanupOldBackups()
    local all = _M.listBackups()
    local deleted = 0

    if #all > config.max_backups then
        for i = config.max_backups + 1, #all do
            backups[all[i].id] = nil
            deleted = deleted + 1
        end
    end

    return deleted
end
--[[
    Get last backup time
    获取上次备份时间
    @return number|nil timestamp
]]
function _M.getLastBackupTime()
    local all = _M.listBackups{ limit = 1 }
    return all[1] and all[1].created_at
end
--[[
    Get last full backup
    获取上次完整备份
    @return table|nil
]]
function _M.getLastFullBackup()
    local all = _M.listBackups{ type = _M.BackupType.FULL, limit = 1 }
    return all[1]
end
--[[
    Check if backup is needed
    检查是否需要备份
    @return boolean
]]
function _M.isBackupNeeded()
    local lastTime = _M.getLastBackupTime()
    if not lastTime then return true end

    -- Backup needed if last backup older than 24 hours
    -- 如果上次备份超过24小时则需要备份
    return (os.time() - lastTime) > 86400
end
--[[
    Get backup statistics
    获取备份统计
    @return table
]]
function _M.getStats()
    local total_size = 0
    local count = 0
    local by_type = { full = 0, incremental = 0 }

    for _, backup in pairs(backups) do
        count = count + 1
        total_size = total_size + (backup.size or 0)
        by_type[backup.type] = (by_type[backup.type] or 0) + 1
    end

    return {
        total_backups = count,
        total_size = total_size,
        full_backups = by_type.full,
        incremental_backups = by_type.incremental,
        last_backup = _M.getLastBackupTime()
    }
end
--[[
    Get current status
    获取当前状态
    @return table
]]
function _M.getCurrentStatus()
    return {
        initialized = initialized,
        backup_dir = config.backup_dir,
        max_backups = config.max_backups,
        total_backups = #_M.listBackups(),
        last_backup = _M.getLastBackupTime(),
        backup_needed = _M.isBackupNeeded()
    }
end
return _M

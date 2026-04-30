---
--- 汐源邮箱同步服务 - 冲突处理
---

local xiyuan_sync_conflict = {}
local _M = xiyuan_sync_conflict

_M._VERSION = "2.0.0"

-- ============================================
-- 冲突类型
-- ============================================

_M.CONFLICT_TYPES = {
    LOCAL_NEWER = "local_newer",     -- 本地较新
    REMOTE_NEWER = "remote_newer",   -- 远程较新
    BOTH_MODIFIED = "both_modified", -- 双方都修改
    LOCAL_DELETED = "local_deleted", -- 本地已删除
    REMOTE_DELETED = "remote_deleted", -- 远程已删除
}

-- ============================================
-- 冲突检测
-- ============================================

function _M.detect_conflict(local_msg, remote_msg)
    if not local_msg then
        return _M.CONFLICT_TYPES.REMOTE_NEWER
    end

    if not remote_msg then
        return _M.CONFLICT_TYPES.LOCAL_DELETED
    end

    local local_time = local_msg.modified_at or local_msg.created_at or 0
    local remote_time = remote_msg.date or 0

    if local_time > remote_time then
        return _M.CONFLICT_TYPES.LOCAL_NEWER
    elseif remote_time > local_time then
        return _M.CONFLICT_TYPES.REMOTE_NEWER
    else
        -- 时间相同，检查内容
        if local_msg.subject ~= remote_msg.subject then
            return _M.CONFLICT_TYPES.BOTH_MODIFIED
        end
    end

    return nil  -- 无冲突
end

-- ============================================
-- 冲突解决策略
-- ============================================

_M.RESOLUTION = {
    KEEP_LOCAL = "keep_local",
    KEEP_REMOTE = "keep_remote",
    KEEP_BOTH = "keep_both",
    MERGE = "merge",
    ASK_USER = "ask_user",
}

function _M.resolve(strategy, local_msg, remote_msg)
    if strategy == _M.RESOLUTION.KEEP_LOCAL then
        return local_msg
    elseif strategy == _M.RESOLUTION.KEEP_REMOTE then
        return remote_msg
    elseif strategy == _M.RESOLUTION.KEEP_BOTH then
        -- 创建副本
        return {
            local_msg = local_msg,
            remote_msg = remote_msg,
        }
    elseif strategy == _M.RESOLUTION.MERGE then
        return _M._merge_messages(local_msg, remote_msg)
    end

    return nil  -- 需要用户介入
end

function _M._merge_messages(local_msg, remote_msg)
    -- 简单合并：保留两边的内容
    local merged = {}

    -- 主题取最新的
    merged.subject = local_msg.date > remote_msg.date and local_msg.subject or remote_msg.subject

    -- 正文取最新的
    if (local_msg.date or 0) > (remote_msg.date or 0) then
        merged.body = local_msg.body
    else
        merged.body = remote_msg.body
    end

    -- 标志取并集
    local flags = {}
    for _, f in ipairs(local_msg.flags or {}) do
        flags[f] = true
    end
    for _, f in ipairs(remote_msg.flags or {}) do
        flags[f] = true
    end
    merged.flags = flags

    return merged
end

return _M

--[[
    Quick Actions Module - Undo, Stats & Config
    快捷操作模块 - 撤销、统计与配置
    Provides operation undo, statistics and configuration management.
    提供操作撤销、统计和配置管理功能。
]]
-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================
local base = require("xiyuan.core.quick_actions_base")
local ActionType = base.ActionType
local OperationStatus = base.OperationStatus
local state = base._get_state()
local config = base._get_config()
local deep_copy = base._deep_copy
local logger = {}
pcall(function()
    local _, l = pcall(require, "xiyuan.core.logger")
    if l then logger = l end
end)
-- ============================================================================
-- Module Definition / 模块定义
-- ============================================================================
local _M = {
    _VERSION = base._VERSION,
    _AUTHOR = base._AUTHOR
}
-- ============================================================================
-- Undo Functions / 撤销功能
-- ============================================================================
function _M.get_operation_history(user_id, limit)
    if not state.operation_history[user_id] then
        return {}
    end
    limit = limit or 20
    local history = state.operation_history[user_id]
    local start = math.max(1, #history - limit + 1)
    local result = {}
    for i = start, #history do
        table.insert(result, deep_copy(history[i]))
    end
    return result
end
function _M.can_undo(user_id)
    if not state.operation_history[user_id] or
       #state.operation_history[user_id] == 0 then
        return false, nil
    end
    local last_entry = state.operation_history[user_id][#state.operation_history[user_id]]
    local elapsed = os.time() - last_entry.timestamp
    if elapsed > config.undo_window then
        return false, nil
    end
    return true, last_entry
end
function _M.undo(user_id)
    local can_undo, entry = _M.can_undo(user_id)
    if not can_undo then
        return {
            success = false,
            error = "No operation to undo or undo window expired"
        }
    end
    local result = {
        success = true,
        undone_operation = deep_copy(entry),
        processed = 0,
        failed = 0,
        failed_ids = {}
    }
    local mail_ids = entry.mail_ids
    local undo_data = entry.undo_data
    if entry.type == ActionType.MARK_READ then
        for _, mail_id in ipairs(mail_ids) do
            local was_unread = undo_data[mail_id]
            if was_unread then
                result.processed = result.processed + 1
            else
                result.failed = result.failed + 1
                table.insert(result.failed_ids, mail_id)
            end
        end
    elseif entry.type == ActionType.MARK_UNREAD then
        for _, mail_id in ipairs(mail_ids) do
            local was_read = undo_data[mail_id]
            if was_read then
                result.processed = result.processed + 1
            else
                result.failed = result.failed + 1
                table.insert(result.failed_ids, mail_id)
            end
        end
    elseif entry.type == ActionType.MOVE then
        local from_folder = entry.details.to_folder
        for _, mail_id in ipairs(mail_ids) do
            local move_data = undo_data[mail_id]
            if move_data and move_data.to == from_folder then
                result.processed = result.processed + 1
            else
                result.failed = result.failed + 1
                table.insert(result.failed_ids, mail_id)
            end
        end
    elseif entry.type == ActionType.TAG then
        for _, mail_id in ipairs(mail_ids) do
            local tag_data = undo_data[mail_id]
            if tag_data and tag_data.action == "add" then
                result.processed = result.processed + 1
            else
                result.failed = result.failed + 1
                table.insert(result.failed_ids, mail_id)
            end
        end
    elseif entry.type == ActionType.UNTAG then
        for _, mail_id in ipairs(mail_ids) do
            local tag_data = undo_data[mail_id]
            if tag_data and tag_data.action == "remove" then
                result.processed = result.processed + 1
            else
                result.failed = result.failed + 1
                table.insert(result.failed_ids, mail_id)
            end
        end
    else
        result.success = false
        result.error = "Unknown operation type"
    end
    if result.success then
        table.remove(state.operation_history[user_id])
    end
    if result.failed > 0 then
        result.status = OperationStatus.PARTIAL
    else
        result.status = OperationStatus.SUCCESS
    end
    logger.info("Undo operation", {
        user_id = user_id,
        operation_id = entry.id,
        processed = result.processed
    })
    return result
end
function _M.clear_history(user_id)
    state.operation_history[user_id] = {}
    return true
end
-- ============================================================================
-- Statistics Functions / 统计功能
-- ============================================================================
function _M.get_stats(user_id)
    local history = state.operation_history[user_id] or {}
    local stats = {
        total_operations = #history,
        operations_by_type = {},
        recent_operations = {},
        undo_available = false
    }
    for _, entry in ipairs(history) do
        stats.operations_by_type[entry.type] =
            (stats.operations_by_type[entry.type] or 0) + 1
    end
    local recent = history
    if #recent > 10 then
        recent = {}
        for i = #history - 9, #history do
            table.insert(recent, history[i])
        end
    end
    stats.recent_operations = deep_copy(recent)
    local can_undo, _ = _M.can_undo(user_id)
    stats.undo_available = can_undo
    stats.template_count = 0
    stats.label_count = 0
    if state.user_templates[user_id] then
        for _ in pairs(state.user_templates[user_id]) do
            stats.template_count = stats.template_count + 1
        end
    end
    if state.user_labels[user_id] then
        for _ in pairs(state.user_labels[user_id]) do
            stats.label_count = stats.label_count + 1
        end
    end
    return stats
end
-- ============================================================================
-- Configuration Functions / 配置功能
-- ============================================================================
function _M.get_config()
    return deep_copy(config)
end
function _M.update_config(cfg)
    if not cfg then
        return false
    end
    for k, v in pairs(cfg) do
        if config[k] ~= nil then
            config[k] = v
        end
    end
    return true
end
function _M.shutdown()
    state.initialized = false
    logger.info("Quick actions shutdown")
    return true
end
return _M

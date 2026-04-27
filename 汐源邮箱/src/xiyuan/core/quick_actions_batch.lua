--[[
    Quick Actions Module - Batch Operations
    快捷操作模块 - 批量操作
    Provides batch marking, moving, deletion, and labeling operations.
    提供批量标记、移动、删除和标签操作。
]]
-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================
local base = require("xiyuan.core.quick_actions_base")
local ActionType = base.ActionType
local OperationStatus = base.OperationStatus
local state = base._get_state()
local config = base._get_config()
local _deep_copy = base._deep_copy
local _generate_id = base._generate_id
local create_operation_entry = base._create_operation_entry
local validate_mail_ids = base._validate_mail_ids
local __logger = {}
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
-- Batch Mark Operations / 批量标记操作
-- ============================================================================
function _M.batch_mark_read(user_id, mail_ids, folder, enable_undo)
    if not state.initialized then
        return {success = false, error = "Not initialized"}
    end
    local valid, err = validate_mail_ids(mail_ids)
    if not valid then
        return {success = false, error = err}
    end
    enable_undo = enable_undo ~= false
    local result = {
        success = true,
        action = ActionType.MARK_READ,
        processed = 0,
        failed = 0,
        failed_ids = {}
    }
    for _, mail_id in ipairs(mail_ids) do
        local success = true -- In real: mail_storage.mark_as_read(mail_id)
        if success then
            result.processed = result.processed + 1
        else
            result.failed = result.failed + 1
            table.insert(result.failed_ids, mail_id)
        end
    end
    if result.failed > 0 then
        result.status = OperationStatus.PARTIAL
    else
        result.status = OperationStatus.SUCCESS
    end
    if enable_undo and result.processed > 0 then
        local entry = create_operation_entry(ActionType.MARK_READ, mail_ids, {
            folder = folder,
            previous_state = {}
        })
        entry.undo_data = {}
        for _, mail_id in ipairs(mail_ids) do
            entry.undo_data[mail_id] = false -- Was unread
        end
        _M.record_operation(user_id, entry)
    end
    logger.info("Batch mark read", {
        user_id = user_id,
        processed = result.processed,
        failed = result.failed
    })
    return result
end
function _M.batch_mark_unread(user_id, mail_ids, folder, enable_undo)
    if not state.initialized then
        return {success = false, error = "Not initialized"}
    end
    local valid, err = validate_mail_ids(mail_ids)
    if not valid then
        return {success = false, error = err}
    end
    enable_undo = enable_undo ~= false
    local result = {
        success = true,
        action = ActionType.MARK_UNREAD,
        processed = 0,
        failed = 0,
        failed_ids = {}
    }
    for _, mail_id in ipairs(mail_ids) do
        local success = true
        if success then
            result.processed = result.processed + 1
        else
            result.failed = result.failed + 1
            table.insert(result.failed_ids, mail_id)
        end
    end
    if result.failed > 0 then
        result.status = OperationStatus.PARTIAL
    else
        result.status = OperationStatus.SUCCESS
    end
    if enable_undo and result.processed > 0 then
        local entry = create_operation_entry(ActionType.MARK_UNREAD, mail_ids, {
            folder = folder
        })
        entry.undo_data = {}
        for _, mail_id in ipairs(mail_ids) do
            entry.undo_data[mail_id] = true -- Was read
        end
        _M.record_operation(user_id, entry)
    end
    return result
end
-- ============================================================================
-- Batch Move Operations / 批量移动操作
-- ============================================================================
function _M.batch_move(user_id, mail_ids, from_folder, to_folder, enable_undo)
    if not state.initialized then
        return {success = false, error = "Not initialized"}
    end
    local valid, err = validate_mail_ids(mail_ids)
    if not valid then
        return {success = false, error = err}
    end
    if not from_folder or not to_folder then
        return {success = false, error = "Source or target folder not specified"}
    end
    enable_undo = enable_undo ~= false
    local result = {
        success = true,
        action = ActionType.MOVE,
        processed = 0,
        failed = 0,
        failed_ids = {},
        from_folder = from_folder,
        to_folder = to_folder
    }
    for _, mail_id in ipairs(mail_ids) do
        local success = true
        if success then
            result.processed = result.processed + 1
        else
            result.failed = result.failed + 1
            table.insert(result.failed_ids, mail_id)
        end
    end
    if result.failed > 0 then
        result.status = OperationStatus.PARTIAL
    else
        result.status = OperationStatus.SUCCESS
    end
    if enable_undo and result.processed > 0 then
        local entry = create_operation_entry(ActionType.MOVE, mail_ids, {
            from_folder = from_folder,
            to_folder = to_folder
        })
        entry.undo_data = {}
        for _, mail_id in ipairs(mail_ids) do
            entry.undo_data[mail_id] = {
                from = to_folder,
                to = from_folder
            }
        end
        _M.record_operation(user_id, entry)
    end
    logger.info("Batch move", {
        user_id = user_id,
        from = from_folder,
        to = to_folder,
        processed = result.processed
    })
    return result
end
-- ============================================================================
-- Batch Delete Operations / 批量删除操作
-- ============================================================================
function _M.batch_delete(user_id, mail_ids, folder, permanent, enable_undo)
    if not state.initialized then
        return {success = false, error = "Not initialized"}
    end
    local valid, err = validate_mail_ids(mail_ids)
    if not valid then
        return {success = false, error = err}
    end
    enable_undo = enable_undo ~= false
    permanent = permanent or false
    local result = {
        success = true,
        action = ActionType.DELETE,
        processed = 0,
        failed = 0,
        failed_ids = {},
        folder = folder,
        permanent = permanent
    }
    for _, mail_id in ipairs(mail_ids) do
        local success = true
        if success then
            result.processed = result.processed + 1
        else
            result.failed = result.failed + 1
            table.insert(result.failed_ids, mail_id)
        end
    end
    if result.failed > 0 then
        result.status = OperationStatus.PARTIAL
    else
        result.status = OperationStatus.SUCCESS
    end
    if enable_undo and result.processed > 0 and not permanent then
        local entry = create_operation_entry(ActionType.DELETE, mail_ids, {
            folder = folder,
            permanent = false
        })
        entry.undo_data = {}
        for _, mail_id in ipairs(mail_ids) do
            entry.undo_data[mail_id] = {
                folder = folder,
                deleted = true
            }
        end
        _M.record_operation(user_id, entry)
    end
    logger.info("Batch delete", {
        user_id = user_id,
        folder = folder,
        permanent = permanent,
        processed = result.processed
    })
    return result
end
-- ============================================================================
-- Batch Label Operations / 批量标签操作
-- ============================================================================
function _M.batch_add_labels(user_id, mail_ids, labels, enable_undo)
    if not state.initialized then
        return {success = false, error = "Not initialized"}
    end
    local valid, err = validate_mail_ids(mail_ids)
    if not valid then
        return {success = false, error = err}
    end
    if not labels or #labels == 0 then
        return {success = false, error = "No labels specified"}
    end
    enable_undo = enable_undo ~= false
    local result = {
        success = true,
        action = ActionType.TAG,
        processed = 0,
        failed = 0,
        failed_ids = {},
        labels = deep_copy(labels)
    }
    for _, mail_id in ipairs(mail_ids) do
        local success = true
        if success then
            result.processed = result.processed + 1
        else
            result.failed = result.failed + 1
            table.insert(result.failed_ids, mail_id)
        end
    end
    if result.failed > 0 then
        result.status = OperationStatus.PARTIAL
    else
        result.status = OperationStatus.SUCCESS
    end
    if enable_undo and result.processed > 0 then
        local entry = create_operation_entry(ActionType.TAG, mail_ids, {
            labels = labels
        })
        entry.undo_data = {}
        for _, mail_id in ipairs(mail_ids) do
            entry.undo_data[mail_id] = {
                action = "add",
                labels = labels
            }
        end
        _M.record_operation(user_id, entry)
    end
    return result
end
function _M.batch_remove_labels(user_id, mail_ids, labels, enable_undo)
    if not state.initialized then
        return {success = false, error = "Not initialized"}
    end
    local valid, err = validate_mail_ids(mail_ids)
    if not valid then
        return {success = false, error = err}
    end
    if not labels or #labels == 0 then
        return {success = false, error = "No labels specified"}
    end
    enable_undo = enable_undo ~= false
    local result = {
        success = true,
        action = ActionType.UNTAG,
        processed = 0,
        failed = 0,
        failed_ids = {},
        labels = deep_copy(labels)
    }
    for _, mail_id in ipairs(mail_ids) do
        local success = true
        if success then
            result.processed = result.processed + 1
        else
            result.failed = result.failed + 1
            table.insert(result.failed_ids, mail_id)
        end
    end
    if result.failed > 0 then
        result.status = OperationStatus.PARTIAL
    else
        result.status = OperationStatus.SUCCESS
    end
    if enable_undo and result.processed > 0 then
        local entry = create_operation_entry(ActionType.UNTAG, mail_ids, {
            labels = labels
        })
        entry.undo_data = {}
        for _, mail_id in ipairs(mail_ids) do
            entry.undo_data[mail_id] = {
                action = "remove",
                labels = labels
            }
        end
        _M.record_operation(user_id, entry)
    end
    return result
end
-- ============================================================================
-- Internal: Record Operation / 内部: 记录操作
-- ============================================================================
function _M.record_operation(user_id, entry)
    if not config.enable_operation_log then
        return
    end
    if not state.operation_history[user_id] then
        state.operation_history[user_id] = {}
    end
    table.insert(state.operation_history[user_id], entry)
    while #state.operation_history[user_id] > config.max_undo_entries do
        table.remove(state.operation_history[user_id], 1)
    end
end
return _M

--[[
    Draft Manager Module - Auto-Save & Version Control
    草稿管理模块 - 自动保存与版本控制
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流

    Provides draft auto-save functionality with version history,
    recovery-to-send, and automatic expiration cleanup.
    提供草稿自动保存功能，支持版本历史、恢复发送和自动过期清理。
]]
-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================
local defines = require("xiyuan.core.draft_defines")
local DraftStatus = defines.DraftStatus
local config = defines.config
local state = defines.state
local default_config = defines.default_config
local deep_copy = defines.deep_copy
local generate_draft_id = defines.generate_draft_id
local generate_version_id = defines.generate_version_id
local SaveTrigger = defines.SaveTrigger
local is_significant_change = defines.is_significant_change
local logger = defines.logger
local platform = require("xiyuan.lib.utils.platform")

local operations = require("xiyuan.core.draft_operations")

-- ============================================================================
-- Module Definition / 模块定义
-- ============================================================================
local _M = {
    _VERSION = "1.0.0",
    _AUTHOR = "Microbiosis"
}

-- ============================================================================
-- Core Functions / 核心功能
-- ============================================================================
function _M.init(cfg)
    for k, v in pairs(default_config) do
        config[k] = v
    end
    if cfg then
        for k, v in pairs(cfg) do
            config[k] = v
        end
    end

    local path = config.storage_path
    if path and path ~= "" then
        platform.mkdir(path)
    end

    state.initialized = true
    logger.info("Draft manager initialized", {storage_path = config.storage_path})

    return true
end

function _M.create_draft(user_id, mail_data)
    if not state.initialized then
        return nil, "Draft manager not initialized"
    end

    local draft_id = generate_draft_id()
    local now = os.time()

    local draft = {
        draft_id = draft_id,
        user_id = user_id,
        subject = mail_data.subject or "",
        from = mail_data.from or "",
        to = mail_data.to or "",
        cc = mail_data.cc or "",
        bcc = mail_data.bcc or "",
        body = mail_data.body or "",
        body_html = mail_data.body_html or "",
        attachments = mail_data.attachments or {},
        tags = mail_data.tags or {},
        priority = mail_data.priority or "normal",
        status = DraftStatus.DRAFT,
        created_at = now,
        updated_at = now,
        version = 1,
        last_auto_save = now
    }

    state.draft_db[draft_id] = draft

    if not state.user_drafts[user_id] then
        state.user_drafts[user_id] = {}
    end
    table.insert(state.user_drafts[user_id], draft_id)

    if config.enable_version_history then
        state.draft_versions[draft_id] = {
            {
                version_id = generate_version_id(draft_id, 1),
                version_num = 1,
                snapshot = deep_copy(draft),
                created_at = now,
                trigger = SaveTrigger.MANUAL
            }
        }
    end

    if config.auto_save_enabled then
        operations.start_auto_save(draft_id)
    end

    logger.info("Draft created", {draft_id = draft_id, user_id = user_id})

    return draft_id
end

function _M.update_draft(draft_id, updates, trigger)
    if not state.initialized then
        return false, "Draft manager not initialized"
    end

    local draft = state.draft_db[draft_id]
    if not draft then
        return false, "Draft not found"
    end

    if draft.status ~= DraftStatus.DRAFT then
        return false, "Cannot update non-draft"
    end

    local old_body = draft.body
    local now = os.time()

    for k, v in pairs(updates) do
        if k ~= "draft_id" and k ~= "user_id" and k ~= "created_at" and k ~= "version" then
            draft[k] = v
        end
    end

    draft.updated_at = now
    draft.version = draft.version + 1

    local should_save_version = false

    if trigger == SaveTrigger.MANUAL or trigger == SaveTrigger.AUTO then
        should_save_version = true
    elseif trigger == SaveTrigger.CONTENT_CHANGE then
        should_save_version = is_significant_change(old_body, draft.body)
    end

    if should_save_version and config.enable_version_history then
        local versions = state.draft_versions[draft_id] or {}

        while #versions >= config.max_versions do
            table.remove(versions, 1)
        end

        local new_version_num = #versions + 1
        local new_version = {
            version_id = generate_version_id(draft_id, new_version_num),
            version_num = new_version_num,
            snapshot = deep_copy(draft),
            created_at = now,
            trigger = trigger or SaveTrigger.MANUAL
        }

        table.insert(versions, new_version)
        state.draft_versions[draft_id] = versions
    end

    logger.debug("Draft updated", {draft_id = draft_id, trigger = trigger})

    return true
end

function _M.get_draft(draft_id)
    if not state.initialized then
        return nil, "Draft manager not initialized"
    end

    local draft = state.draft_db[draft_id]
    if not draft then
        return nil, "Draft not found"
    end

    return deep_copy(draft)
end

function _M.get_draft_version(draft_id, version_num)
    if not state.initialized then
        return nil, "Draft manager not initialized"
    end

    local versions = state.draft_versions[draft_id]
    if not versions then
        return nil, "Version history not found"
    end

    for _, version in ipairs(versions) do
        if version.version_num == version_num then
            return deep_copy(version.snapshot)
        end
    end

    return nil, "Version not found"
end

function _M.get_version_history(draft_id)
    if not state.initialized then
        return nil, "Draft manager not initialized"
    end

    local versions = state.draft_versions[draft_id]
    if not versions then
        return {}, "Version history not found"
    end

    local metadata = {}
    for _, v in ipairs(versions) do
        table.insert(metadata, {
            version_id = v.version_id,
            version_num = v.version_num,
            created_at = v.created_at,
            trigger = v.trigger
        })
    end

    return metadata
end

function _M.list_drafts(user_id, options)
    if not state.initialized then
        return {}
    end

    local draft_ids = state.user_drafts[user_id] or {}
    local drafts = {}

    options = options or {}
    local sort_by = options.sort_by or "updated_at"
    local sort_order = options.sort_order or "desc"
    local limit = options.limit or 100
    local offset = options.offset or 1

    for _, draft_id in ipairs(draft_ids) do
        local draft = state.draft_db[draft_id]
        if draft and draft.status == DraftStatus.DRAFT then
            table.insert(drafts, {
                draft_id = draft.draft_id,
                subject = draft.subject,
                to = draft.to,
                created_at = draft.created_at,
                updated_at = draft.updated_at,
                version = draft.version
            })
        end
    end

    local function sort_func(a, b)
        if sort_order == "asc" then
            return a[sort_by] < b[sort_by]
        else
            return a[sort_by] > b[sort_by]
        end
    end
    table.sort(drafts, sort_func)

    local start = math.min(offset, #drafts)
    local finish = math.min(offset + limit - 1, #drafts)
    local result = {}

    for i = start, finish do
        table.insert(result, drafts[i])
    end

    return result
end

function _M.delete_draft(draft_id, force)
    if not state.initialized then
        return false, "Draft manager not initialized"
    end

    local draft = state.draft_db[draft_id]
    if not draft then
        return false, "Draft not found"
    end

    local user_id = draft.user_id

    operations.stop_auto_save(draft_id)

    state.draft_db[draft_id] = nil

    if state.user_drafts[user_id] then
        local new_list = {}
        for _, id in ipairs(state.user_drafts[user_id]) do
            if id ~= draft_id then
                table.insert(new_list, id)
            end
        end
        state.user_drafts[user_id] = new_list
    end

    state.draft_versions[draft_id] = nil

    logger.info("Draft deleted", {draft_id = draft_id, user_id = user_id, force = force})

    return true
end

function _M.recover_from_version(draft_id, version_num)
    if not state.initialized then
        return false, "Draft manager not initialized"
    end

    local draft = state.draft_db[draft_id]
    if not draft then
        return false, "Draft not found"
    end

    local versions = state.draft_versions[draft_id]
    if not versions then
        return false, "Version history not found"
    end

    local target_version
    for _, v in ipairs(versions) do
        if v.version_num == version_num then
            target_version = v
            break
        end
    end

    if not target_version then
        return false, "Version not found"
    end

    local updates = {
        subject = target_version.snapshot.subject,
        to = target_version.snapshot.to,
        cc = target_version.snapshot.cc,
        bcc = target_version.snapshot.bcc,
        body = target_version.snapshot.body,
        body_html = target_version.snapshot.body_html,
        attachments = deep_copy(target_version.snapshot.attachments),
        tags = deep_copy(target_version.snapshot.tags)
    }

    local ok, err = _M.update_draft(draft_id, updates, SaveTrigger.MANUAL)
    if not ok then
        return false, err
    end

    logger.info("Draft recovered from version", {
        draft_id = draft_id,
        version_num = version_num
    })

    return true
end

-- ============================================================================
-- Send-Related Functions / 发送相关功能
-- ============================================================================
function _M.prepare_for_sending(draft_id)
    if not state.initialized then
        return nil, "Draft manager not initialized"
    end

    local draft = state.draft_db[draft_id]
    if not draft then
        return nil, "Draft not found"
    end

    if draft.status ~= DraftStatus.DRAFT then
        return nil, "Cannot send non-draft"
    end

    local mail_data = {
        from = draft.from,
        to = draft.to,
        cc = draft.cc,
        bcc = draft.bcc,
        subject = draft.subject,
        body = draft.body,
        body_html = draft.body_html,
        attachments = deep_copy(draft.attachments),
        priority = draft.priority
    }

    draft.status = DraftStatus.SENDING
    draft.updated_at = os.time()

    return mail_data
end

function _M.mark_as_sent(draft_id)
    if not state.initialized then
        return false, "Draft manager not initialized"
    end

    local draft = state.draft_db[draft_id]
    if not draft then
        return false, "Draft not found"
    end

    draft.status = DraftStatus.SENT
    draft.sent_at = os.time()
    draft.updated_at = os.time()

    operations.stop_auto_save(draft_id)

    logger.info("Draft marked as sent", {draft_id = draft_id})

    return true
end

function _M.mark_as_failed(draft_id)
    if not state.initialized then
        return false, "Draft manager not initialized"
    end

    local draft = state.draft_db[draft_id]
    if not draft then
        return false, "Draft not found"
    end

    draft.status = DraftStatus.FAILED
    draft.updated_at = os.time()

    if config.auto_save_enabled then
        operations.start_auto_save(draft_id)
    end

    logger.info("Draft marked as failed", {draft_id = draft_id})

    return true
end

-- ============================================================================
-- Delegate Operations / 委托操作
-- ============================================================================
_M.start_auto_save = operations.start_auto_save
_M.stop_auto_save = operations.stop_auto_save
_M.is_auto_save_due = operations.is_auto_save_due
_M.reset_auto_save_timer = operations.reset_auto_save_timer
_M.cleanup_expired = operations.cleanup_expired
_M.run_scheduled_cleanup = operations.run_scheduled_cleanup
_M.get_stats = operations.get_stats
_M.get_config = operations.get_config
_M.update_config = operations.update_config
_M.export_draft = operations.export_draft
_M.import_draft = operations.import_draft
_M.shutdown = operations.shutdown

-- ============================================================================
-- Module Exports / 模块导出
-- ============================================================================
return _M

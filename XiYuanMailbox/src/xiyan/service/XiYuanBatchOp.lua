--[[
XiYuanBatchOp - 批量操作引擎

汐源邮箱 - 潮汐之源，连接无限

提供高效的批量邮件操作能力，支持选择、执行、回滚。
]]

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

local XiYuanBatchOp = {}
XiYuanBatchOp.__index = XiYuanBatchOp
XiYuanBatchOp.__name = "XiYuanBatchOp"

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- 操作类型
XiYuanBatchOp.OP = {
    MARK_READ = "mark_read",
    MARK_UNREAD = "mark_unread",
    MARK_FLAGGED = "mark_flagged",
    MARK_UNFLAGGED = "mark_unflagged",
    MOVE_TO_FOLDER = "move_to_folder",
    COPY_TO_FOLDER = "copy_to_folder",
    ADD_LABEL = "add_label",
    REMOVE_LABEL = "remove_label",
    DELETE = "delete",
    ARCHIVE = "archive",
    FORWARD = "forward",
    MARK_PRIORITY = "mark_priority",
    MARK_NORMAL = "mark_normal",
}

--- 选择类型
XiYuanBatchOp.SELECTION = {
    ALL = "all",
    NONE = "none",
    INVERTED = "inverted",
    RANGE = "range",
    FILTERED = "filtered",
}

--- 执行模式
XiYuanBatchOp.MODE = {
    NORMAL = "normal",
    PARALLEL = "parallel",
    TRANSACTED = "transacted",
}

--- 状态
XiYuanBatchOp.STATUS = {
    PENDING = "pending",
    RUNNING = "running",
    COMPLETED = "completed",
    FAILED = "failed",
    CANCELLED = "cancelled",
    PARTIAL = "partial",
}

--- 默认配置
XiYuanBatchOp.DEFAULTS = {
    mode = XiYuanBatchOp.MODE.NORMAL,
    max_batch_size = 1000,
    timeout = 60,
    stop_on_error = false,
    track_progress = true,
    enable_undo = true,
}

------------------------------------------------------------------------------
-- 类型定义
------------------------------------------------------------------------------

---@class MailItem
---@field id string 邮件 ID
---@field data table 邮件数据
---@field selected boolean 是否选中
---@field status string 状态

---@class BatchResult
---@field success number 成功数量
---@field failed number 失败数量
---@field skipped number 跳过数量
---@field errors table[] 错误列表
---@field duration number 执行耗时
---@field status string 状态

---@class BatchError
---@field mail_id string 邮件 ID
---@field operation string 操作类型
---@field error string 错误信息

------------------------------------------------------------------------------ @en Create new instance
-- 构造函数 @en Create new instance
------------------------------------------------------------------------------ @en Create new instance

--- 初始化批量操作 @en Initialize batch operation
function XiYuanBatchOp.new(options)
    local self = setmetatable({}, XiYuanBatchOp)

    self._options = {}
    for k, v in pairs(XiYuanBatchOp.DEFAULTS) do
        self._options[k] = options and options[k] or v
    end

    self._mails = {}
    self._selected_ids = {}
    self._history = {}
    self._result = nil

    self._callbacks = {
        on_progress = nil,
        on_item_complete = nil,
        on_batch_complete = nil,
        on_error = nil,
    }

    self._stats = {
        total_processed = 0,
        total_success = 0,
        total_failed = 0,
        start_time = 0,
        end_time = 0,
    }

    -- 操作处理器
    self._handlers = {}

    return self
end

------------------------------------------------------------------------------
-- 邮件管理
------------------------------------------------------------------------------

--- 添加邮件 @en Add mail
function XiYuanBatchOp:add_mail(mail)
    if not mail or not mail.id then
        return false
    end

    table.insert(self._mails, {
        id = mail.id,
        data = mail,
        selected = mail.selected or false,
        status = "pending",
    })

    return true
end

--- 添加多封邮件 @en Add multiple mails
function XiYuanBatchOp:add_mails(mails)
    local count = 0
    for _, mail in ipairs(mails) do
        if self:add_mail(mail) then
            count = count + 1
        end
    end
    return count
end

--- 清空邮件 @en Clear mails
function XiYuanBatchOp:clear_mails()
    self._mails = {}
    self._selected_ids = {}
end

--- 计数 @en Count mails
function XiYuanBatchOp:count()
    return #self._mails
end

--- 计数选中项 @en Count selected
function XiYuanBatchOp:count_selected()
    local count = 0
    for _, mail in ipairs(self._mails) do
        if mail.selected then
            count = count + 1
        end
    end
    return count
end

--- 获取邮件 @en Get mails
function XiYuanBatchOp:get_mails(selected_only)
    if selected_only then
        local result = {}
        for _, mail in ipairs(self._mails) do
            if mail.selected then
                table.insert(result, mail)
            end
        end
        return result
    end
    return self._mails
end

------------------------------------------------------------------------------
-- 选择操作
------------------------------------------------------------------------------

--- 全选 @en Select all
function XiYuanBatchOp:select_all()
    for _, mail in ipairs(self._mails) do
        mail.selected = true
    end
end

--- 取消全选 @en Select none
function XiYuanBatchOp:select_none()
    for _, mail in ipairs(self._mails) do
        mail.selected = false
    end
end

--- 反选 @en Invert selection
function XiYuanBatchOp:select_invert()
    for _, mail in ipairs(self._mails) do
        mail.selected = not mail.selected
    end
end

--- 范围选择 @en Select range
function XiYuanBatchOp:select_range(start_index, end_index)
    start_index = math.max(1, start_index)
    end_index = math.min(#self._mails, end_index)

    for i = start_index, end_index do
        self._mails[i].selected = true
    end
end

--- 按 ID 选择 @en Select by IDs
function XiYuanBatchOp:select_by_ids(ids)
    local id_set = {}
    for _, id in ipairs(ids) do
        id_set[id] = true
    end

    for _, mail in ipairs(self._mails) do
        mail.selected = id_set[mail.id] or false
    end
end

--- 按过滤器选择 @en Select by filter
function XiYuanBatchOp:select_by_filter(filter, description)
    for _, mail in ipairs(self._mails) do
        mail.selected = filter(mail.data)
    end
end

--- 按条件选择 @en Select by condition
function XiYuanBatchOp:select_by_condition(field, value, operator)
    operator = operator or "equals"

    self:select_by_filter(function(mail)
        local field_value = mail[field]
        if field_value == nil then
            return false
        end

        if operator == "equals" then
            if type(field_value) == "string" then
                return field_value:lower() == tostring(value):lower()
            end
            return field_value == value

        elseif operator == "contains" then
            return tostring(field_value):lower():find(tostring(value):lower(), 1, true) ~= nil

        elseif operator == "starts_with" then
            return tostring(field_value):lower():sub(1, #tostring(value)) == tostring(value):lower()

        elseif operator == "ends_with" then
            local cmp = tostring(value):lower()
            return tostring(field_value):lower():sub(-#cmp) == cmp

        elseif operator == "greater_than" then
            return tonumber(field_value) > tonumber(value)

        elseif operator == "less_than" then
            return tonumber(field_value) < tonumber(value)

        elseif operator == "in_list" then
            if type(value) ~= "table" then
                value = {value}
            end
            for _, v in ipairs(value) do
                if field_value == v then
                    return true
                end
            end
            return false

        elseif operator == "regex" then
            local ok = pcall(string.find, tostring(field_value), value)
            return ok
        end

        return false
    end, field .. " " .. operator .. " " .. tostring(value))
end

--- 移动选择 @en Move selection
function XiYuanBatchOp:move_selection(direction, count)
    count = count or 1

    local selected_indices = {}
    for i, mail in ipairs(self._mails) do
        if mail.selected then
            table.insert(selected_indices, i)
        end
    end

    if #selected_indices == 0 then
        return
    end

    local new_start = selected_indices[1] + (direction * count)
    local new_end = selected_indices[#selected_indices] + (direction * count)

    if new_start < 1 or new_end > #self._mails then
        return
    end

    for _, i in ipairs(selected_indices) do
        self._mails[i].selected = false
    end

    for i = new_start, new_end do
        self._mails[i].selected = true
    end
end

------------------------------------------------------------------------------ @en Execute
-- 操作执行 @en Execute
------------------------------------------------------------------------------ @en Execute

function XiYuanBatchOp:execute(action, progress_callback)
    local selected = self:get_mails(true)
    if #selected == 0 then
        return {
            success = 0,
            failed = 0,
            skipped = #self._mails,
            errors = {},
            duration = 0,
            status = XiYuanBatchOp.STATUS.COMPLETED,
            message = "No mail selected",
        }
    end

    if #selected > self._options.max_batch_size then
        return {
            success = 0,
            failed = 0,
            skipped = 0,
            errors = {{error = "Batch size exceeds limit"}},
            duration = 0,
            status = XiYuanBatchOp.STATUS.FAILED,
            message = "Batch too large",
        }
    end

    self._stats = {
        total_processed = 0,
        total_success = 0,
        total_failed = 0,
        start_time = os.clock(),
        end_time = 0,
    }

    if self._options.enable_undo then
        table.insert(self._history, {
            action = action,
            affected_mails = {},
            timestamp = os.time(),
        })
    end

    action = self:_normalize_action(action)

    local result = {
        success = 0,
        failed = 0,
        skipped = 0,
        errors = {},
        duration = 0,
        status = XiYuanBatchOp.STATUS.COMPLETED,
    }

    local current_history = self._history[#self._history]

    for i, mail_item in ipairs(selected) do
        local mail_result = self:_execute_on_mail(action, mail_item)

        if mail_result.success then
            result.success = result.success + 1
            self._stats.total_success = self._stats.total_success + 1

            if current_history then
                table.insert(current_history.affected_mails, {
                    mail_id = mail_item.id,
                    before_state = mail_item.data,
                })
            end
        else
            result.failed = result.failed + 1
            self._stats.total_failed = self._stats.total_failed + 1
            table.insert(result.errors, {
                mail_id = mail_item.id,
                operation = action.type,
                error = mail_result.error,
            })
        end

        self._stats.total_processed = self._stats.total_processed + 1
        mail_item.status = mail_result.success and "completed" or "failed"

        if progress_callback then
            progress_callback(self._stats.total_processed, #selected)
        end

        if not mail_result.success and self._options.stop_on_error then
            result.skipped = #selected - i
            break
        end
    end

    self._stats.end_time = os.clock()
    result.duration = self._stats.end_time - self._stats.start_time

    if result.success > 0 and result.failed > 0 then
        result.status = XiYuanBatchOp.STATUS.PARTIAL
    elseif result.failed > 0 then
        result.status = XiYuanBatchOp.STATUS.FAILED
    else
        result.status = XiYuanBatchOp.STATUS.COMPLETED
    end

    self._result = result
    return result
end

function XiYuanBatchOp:_execute_on_mail(action, mail_item)
    local result = {success = false, error = nil}

    local handler = self._handlers[action.type]

    if not handler then
        result.error = "Unknown operation: " .. tostring(action.type)
        return result
    end

    local ok, err = pcall(handler, mail_item.data, action.params)

    if ok then
        result.success = true
    else
        result.error = tostring(err)
    end

    return result
end

function XiYuanBatchOp:_normalize_action(action)
    if type(action) == "string" then
        action = {type = action}
    end

    if not action.type then
        action.type = "unknown"
    end

    action.params = action.params or {}

    return action
end

function XiYuanBatchOp:register_handler(op_type, handler)
    self._handlers[op_type] = handler
end

function XiYuanBatchOp:_has_label(mail, label)
    if not mail.labels then
        return false
    end
    for _, l in ipairs(mail.labels) do
        if l == label then
            return true
        end
    end
    return false
end

------------------------------------------------------------------------------
-- 快捷操作 @en Mark as read
------------------------------------------------------------------------------

function XiYuanBatchOp:mark_read(progress_callback)
    return self:execute({type = XiYuanBatchOp.OP.MARK_READ}, progress_callback)
end

function XiYuanBatchOp:mark_unread(progress_callback)
    return self:execute({type = XiYuanBatchOp.OP.MARK_UNREAD}, progress_callback)
end

function XiYuanBatchOp:mark_flagged(progress_callback)
    return self:execute({type = XiYuanBatchOp.OP.MARK_FLAGGED}, progress_callback)
end

function XiYuanBatchOp:move_to(folder, progress_callback)
    return self:execute({
        type = XiYuanBatchOp.OP.MOVE_TO_FOLDER,
        params = {folder = folder}
    }, progress_callback)
end

function XiYuanBatchOp:add_label(label, progress_callback)
    return self:execute({
        type = XiYuanBatchOp.OP.ADD_LABEL,
        params = {label = label}
    }, progress_callback)
end

function XiYuanBatchOp:delete(progress_callback)
    return self:execute({type = XiYuanBatchOp.OP.DELETE}, progress_callback)
end

function XiYuanBatchOp:archive(progress_callback)
    return self:execute({type = XiYuanBatchOp.OP.ARCHIVE}, progress_callback)
end

------------------------------------------------------------------------------
-- 撤销
------------------------------------------------------------------------------

function XiYuanBatchOp:undo()
    if #self._history == 0 then
        return {
            success = 0,
            failed = 0,
            errors = {},
            message = "Nothing to undo",
        }
    end

    local last_operation = table.remove(self._history)

    local result = {
        success = 0,
        failed = 0,
        errors = {},
    }

    local reverse_action = self:_get_reverse_action(last_operation.action)

    if reverse_action then
        for _, affected in ipairs(last_operation.affected_mails) do
            for _, mail_item in ipairs(self._mails) do
                if mail_item.id == affected.mail_id then
                    local ok = pcall(self._handlers[reverse_action.type], mail_item.data, reverse_action.params)
                    if ok then
                        result.success = result.success + 1
                    else
                        result.failed = result.failed + 1
                    end
                    break
                end
            end
        end
    else
        result.failed = #last_operation.affected_mails
        result.errors = {{error = "Reverse operation not available"}}
    end

    return result
end

function XiYuanBatchOp:_get_reverse_action(action)
    local reverse_map = {
        [XiYuanBatchOp.OP.MARK_READ] = XiYuanBatchOp.OP.MARK_UNREAD,
        [XiYuanBatchOp.OP.MARK_UNREAD] = XiYuanBatchOp.OP.MARK_READ,
        [XiYuanBatchOp.OP.MARK_FLAGGED] = XiYuanBatchOp.OP.MARK_UNFLAGGED,
        [XiYuanBatchOp.OP.MARK_UNFLAGGED] = XiYuanBatchOp.OP.MARK_FLAGGED,
        [XiYuanBatchOp.OP.ADD_LABEL] = {type = XiYuanBatchOp.OP.REMOVE_LABEL, params = action.params},
        [XiYuanBatchOp.OP.REMOVE_LABEL] = {type = XiYuanBatchOp.OP.ADD_LABEL, params = action.params},
        [XiYuanBatchOp.OP.MARK_PRIORITY] = {type = XiYuanBatchOp.OP.MARK_NORMAL, params = {}},
        [XiYuanBatchOp.OP.MARK_NORMAL] = {type = XiYuanBatchOp.OP.MARK_PRIORITY, params = {}},
    }

    return reverse_map[action.type]
end

function XiYuanBatchOp:clear_history()
    self._history = {}
end

function XiYuanBatchOp:can_undo()
    return #self._history > 0
end

------------------------------------------------------------------------------
-- 回调
------------------------------------------------------------------------------

function XiYuanBatchOp:on_progress(callback)
    self._callbacks.on_progress = callback
end

function XiYuanBatchOp:on_item_complete(callback)
    self._callbacks.on_item_complete = callback
end

function XiYuanBatchOp:on_batch_complete(callback)
    self._callbacks.on_batch_complete = callback
end

function XiYuanBatchOp:on_error(callback)
    self._callbacks.on_error = callback
end

------------------------------------------------------------------------------
-- 统计
------------------------------------------------------------------------------

function XiYuanBatchOp:get_stats()
    return {
        total_mails = self:count(),
        selected_mails = self:count_selected(),
        total_processed = self._stats.total_processed,
        total_success = self._stats.total_success,
        total_failed = self._stats.total_failed,
        history_count = #self._history,
    }
end

function XiYuanBatchOp:get_last_result()
    return self._result
end

------------------------------------------------------------------------------
-- 配置
------------------------------------------------------------------------------

function XiYuanBatchOp:set_option(key, value)
    self._options[key] = value
end

function XiYuanBatchOp:get_option(key)
    return self._options[key]
end

------------------------------------------------------------------------------
-- 便捷函数
------------------------------------------------------------------------------

function XiYuanBatchOp.filter_and_execute(mails, filter, action_type, action_params)
    local batch = XiYuanBatchOp.new()
    batch:add_mails(mails)
    batch:select_by_condition(filter.field, filter.value, filter.operator)
    return batch:execute({
        type = action_type,
        params = action_params,
    })
end

function XiYuanBatchOp.batch_mark_read(mails, progress_callback)
    local batch = XiYuanBatchOp.new()
    batch:add_mails(mails)
    batch:select_all()
    return batch:mark_read(progress_callback)
end

function XiYuanBatchOp.batch_move_to(mails, folder, progress_callback)
    local batch = XiYuanBatchOp.new()
    batch:add_mails(mails)
    batch:select_all()
    return batch:move_to(folder, progress_callback)
end

------------------------------------------------------------------------------
-- 初始化默认处理器
------------------------------------------------------------------------------

local default_batch = XiYuanBatchOp.new()

default_batch:register_handler("mark_read", function(mail)
    mail.is_read = true
    mail.read = true
    mail.seen = true
    return true
end)

default_batch:register_handler("mark_unread", function(mail)
    mail.is_read = false
    mail.read = false
    mail.seen = false
    return true
end)

default_batch:register_handler("mark_flagged", function(mail)
    mail.flagged = true
    mail.starred = true
    return true
end)

default_batch:register_handler("mark_unflagged", function(mail)
    mail.flagged = false
    mail.starred = false
    return true
end)

default_batch:register_handler("move_to_folder", function(mail, params)
    mail.folder = params.folder or "Archive"
    mail.moved_to = params.folder
    return true
end)

default_batch:register_handler("copy_to_folder", function(mail, params)
    mail.copied_to = mail.copied_to or {}
    table.insert(mail.copied_to, params.folder)
    return true
end)

default_batch:register_handler("add_label", function(mail, params)
    mail.labels = mail.labels or {}
    local label = params.label or params.tag_id
    if label and not default_batch:_has_label(mail, label) then
        table.insert(mail.labels, label)
    end
    return true
end)

default_batch:register_handler("remove_label", function(mail, params)
    local label = params.label or params.tag_id
    if label and mail.labels then
        for i, l in ipairs(mail.labels) do
            if l == label then
                table.remove(mail.labels, i)
                break
            end
        end
    end
    return true
end)

default_batch:register_handler("delete", function(mail)
    mail.deleted = true
    mail.folder = "Trash"
    return true
end)

default_batch:register_handler("archive", function(mail)
    mail.folder = "Archive"
    mail.archived = true
    return true
end)

default_batch:register_handler("mark_priority", function(mail)
    mail.priority = 1
    mail.importance = "high"
    return true
end)

default_batch:register_handler("mark_normal", function(mail)
    mail.priority = 3
    mail.importance = "normal"
    return true
end)

-- 复制默认处理器到类 @en Create new instance
XiYuanBatchOp._default_handlers = default_batch._handlers

-- 在 new 中复制默认处理器 @en Create new instance
local orig_new = XiYuanBatchOp.new
function XiYuanBatchOp.new(options)
    local self = orig_new(options)
    for k, v in pairs(XiYuanBatchOp._default_handlers) do
        self._handlers[k] = v
    end
    return self
end

return XiYuanBatchOp

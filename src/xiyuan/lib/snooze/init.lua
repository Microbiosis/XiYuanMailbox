--[[
    稍后处理模块 / Snooze Module

    标记邮件为稍后处理，设置提醒时间
    Mark emails for later processing with customizable reminder times

    @module xiyuan.lib.snooze
    @version 1.0
]]

local _M = {}

-- 模块版本 / Module version
_M._VERSION = "1.0"

--------------------------------------------------------------------------------
-- 常量定义 / Constants
--------------------------------------------------------------------------------

-- 稍后处理预设时间 / Snooze preset times
_M.PRESET = {
    {label = "Later today", label_zh = "今天晚些", minutes = 180},
    {label = "Tomorrow", label_zh = "明天", minutes = 1440},
    {label = "Next week", label_zh = "下周", minutes = 10080},
    {label = "Next month", label_zh = "下月", minutes = 43200},
    {label = "Someday", label_zh = "以后", minutes = 0}
}

-- 稍后处理状态 / Snooze status
_M.STATUS = {
    ACTIVE = "active",       -- 待处理 / Pending
    REMINDED = "reminded",   -- 已提醒 / Reminded
    DISMISSED = "dismissed", -- 已忽略 / Dismissed
    COMPLETED = "completed"  -- 已完成 / Completed
}

-- 提醒方式 / Reminder methods
_M.METHOD = {
    NOTIFICATION = "notification", -- 通知 / Notification
    EMAIL = "email",               -- 邮件 / Email
    POPUP = "popup"               -- 弹窗 / Popup
}

--------------------------------------------------------------------------------
-- 数据存储 / Data Storage
--------------------------------------------------------------------------------

-- 稍后处理列表 / Snooze list
local snoozes = {}

-- 待发送提醒队列 / Pending reminder queue
local reminder_queue = {}

--------------------------------------------------------------------------------
-- 工具函数 / Utility Functions
--------------------------------------------------------------------------------

--[[
    生成唯一 ID / Generate unique ID
    @return string 唯一标识 / Unique identifier
]]
local function generate_id()
    return string.format("snz_%s_%d", math.random(1000000, 9999999), os.time())
end

--[[
    深度拷贝 / Deep copy
    @param obj object 源对象 / Source object
    @return object 拷贝对象 / Copied object
]]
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

--[[
    添加到提醒队列 / Add to reminder queue
    @param snooze table 稍后处理对象 / Snooze object
]]
local function add_to_queue(snooze)
    table.insert(reminder_queue, {
        snooze_id = snooze.id,
        remind_at = snooze.remind_at,
        email_id = snooze.email_id,
        email_subject = snooze.email_subject
    })
end

--[[
    从队列移除 / Remove from queue
    @param snooze_id string 稍后处理ID / Snooze ID
]]
local function remove_from_queue(snooze_id)
    for i = #reminder_queue, 1, -1 do
        if reminder_queue[i].snooze_id == snooze_id then
            table.remove(reminder_queue, i)
        end
    end
end

--------------------------------------------------------------------------------
-- 核心功能 / Core Functions
--------------------------------------------------------------------------------

--[[
    创建稍后处理 / Create snooze
    @param options table 选项 / Options
        - email_id: string 邮件ID / Email ID
        - email_subject: string 邮件主题 / Email subject
        - email_from: string 发件人 / Sender
        - remind_at: number 提醒时间戳 / Reminder timestamp
        - minutes: number 多少分钟后 / Minutes from now
        - method: string 提醒方式 / Reminder method
        - notes: string 备注 / Notes
        - folder: string 移动到的文件夹 / Folder to move to
    @return string, nil 稍后处理ID或错误 / Snooze ID or error
]]
function _M.create(options)
    if not options then
        return nil, "Options required"
    end

    if not options.email_id then
        return nil, "Email ID required"
    end

    -- 计算提醒时间 / Calculate reminder time
    local remind_at
    if options.remind_at then
        remind_at = options.remind_at
    elseif options.minutes then
        if options.minutes == 0 then
            remind_at = 0  -- Someday / 以后
        else
            remind_at = os.time() + (options.minutes * 60)
        end
    else
        remind_at = os.time() + (options.minutes or 1440)  -- 默认明天 / Default tomorrow
    end

    local id = generate_id()

    local snooze = {
        id = id,
        email_id = options.email_id,
        email_subject = options.email_subject or "",
        email_from = options.email_from or "",
        email_to = options.email_to or "",
        status = _M.STATUS.ACTIVE,
        remind_at = remind_at,
        remind_method = options.method or _M.METHOD.NOTIFICATION,
        notes = options.notes or "",
        folder = options.folder or "Snoozed",
        original_folder = options.original_folder,
        created_at = os.time(),
        updated_at = os.time(),
        reminded_at = nil,
        completed_at = nil
    }

    snoozes[id] = snooze

    -- 添加到提醒队列 / Add to queue
    if remind_at > 0 then
        add_to_queue(snooze)
    end

    return id
end

--[[
    获取稍后处理 / Get snooze
    @param snooze_id string 稍后处理ID / Snooze ID
    @return table, nil 稍后处理或 nil / Snooze or nil
]]
function _M.get(snooze_id)
    return snoozes[snooze_id]
end

--[[
    获取邮件的稍后处理 / Get snooze for email
    @param email_id string 邮件ID / Email ID
    @return table, nil 稍后处理或 nil / Snooze or nil
]]
function _M.get_by_email(email_id)
    for _, snooze in pairs(snoozes) do
        if snooze.email_id == email_id then
            return snooze
        end
    end
    return nil
end

--[[
    获取所有活跃的稍后处理 / Get all active snoozes
    @param options table 查询选项 / Query options
        - before: number 仅返回此时间之前的 / Only return before this time
    @return table 稍后处理列表 / Snooze list
]]
function _M.get_active(options)
    options = options or {}
    local result = {}
    local now = os.time()

    for _, snooze in pairs(snoozes) do
        if snooze.status == _M.STATUS.ACTIVE then
            if options.before then
                if snooze.remind_at <= options.before then
                    table.insert(result, deep_copy(snooze))
                end
            else
                table.insert(result, deep_copy(snooze))
            end
        end
    end

    -- 按提醒时间排序 / Sort by reminder time
    table.sort(result, function(a, b)
        return a.remind_at < b.remind_at
    end)

    return result
end

--[[
    获取待提醒列表 / Get pending reminders
    @return table 待提醒列表 / Pending reminder list
]]
function _M.get_pending_reminders()
    local now = os.time()
    local result = {}

    for _, reminder in ipairs(reminder_queue) do
        if reminder.remind_at > 0 and reminder.remind_at <= now then
            local snooze = snoozes[reminder.snooze_id]
            if snooze and snooze.status == _M.STATUS.ACTIVE then
                table.insert(result, deep_copy(reminder))
            end
        end
    end

    return result
end

--[[
    更新稍后处理 / Update snooze
    @param snooze_id string 稍后处理ID / Snooze ID
    @param updates table 更新内容 / Update content
    @return boolean 是否成功 / Success
]]
function _M.update(snooze_id, updates)
    local snooze = snoozes[snooze_id]
    if not snooze then
        return false
    end

    -- 如果更新提醒时间 / If updating reminder time
    if updates.remind_at then
        remove_from_queue(snooze_id)
        snooze.remind_at = updates.remind_at
        if updates.remind_at > 0 then
            add_to_queue(snooze)
        end
    end

    if updates.remind_method then
        snooze.remind_method = updates.remind_method
    end

    if updates.notes then
        snooze.notes = updates.notes
    end

    if updates.status then
        snooze.status = updates.status
        if updates.status == _M.STATUS.COMPLETED then
            snooze.completed_at = os.time()
        end
    end

    snooze.updated_at = os.time()

    return true
end

--[[
    延后稍后处理 / Resnooze
    @param snooze_id string 稍后处理ID / Snooze ID
    @param minutes number 延后分钟数 / Minutes to delay
    @return boolean 是否成功 / Success
]]
function _M.resnooze(snooze_id, minutes)
    local snooze = snoozes[snooze_id]
    if not snooze then
        return false
    end

    local new_time = os.time() + (minutes * 60)
    return _M.update(snooze_id, {remind_at = new_time})
end

--[[
    标记为已完成 / Mark as completed
    @param snooze_id string 稍后处理ID / Snooze ID
    @return boolean 是否成功 / Success
]]
function _M.complete(snooze_id)
    return _M.update(snooze_id, {status = _M.STATUS.COMPLETED})
end

--[[
    忽略提醒 / Dismiss reminder
    @param snooze_id string 稍后处理ID / Snooze ID
    @param resnooze_minutes number 自动重新提醒分钟数 / Auto-resnooze minutes (可选)
    @return boolean 是否成功 / Success
]]
function _M.dismiss(snooze_id, resnooze_minutes)
    if resnooze_minutes then
        return _M.resnooze(snooze_id, resnooze_minutes)
    end
    return _M.update(snooze_id, {status = _M.STATUS.DISMISSED})
end

--[[
    删除稍后处理 / Delete snooze
    @param snooze_id string 稍后处理ID / Snooze ID
    @return boolean 是否成功 / Success
]]
function _M.delete(snooze_id)
    if snoozes[snooze_id] then
        remove_from_queue(snooze_id)
        snoozes[snooze_id] = nil
        return true
    end
    return false
end

--[[
    清理已完成的稍后处理 / Clean up completed snoozes
    @param before number 清理此时间之前的 / Clean records before this time
    @return number 清理数量 / Number of cleaned records
]]
function _M.cleanup(before)
    before = before or (os.time() - 86400 * 7)  -- 默认7天前 / Default 7 days ago
    local count = 0

    for id, snooze in pairs(snoozes) do
        if snooze.status == _M.STATUS.COMPLETED or
           snooze.status == _M.STATUS.DISMISSED then
            if snooze.updated_at < before then
                remove_from_queue(id)
                snoozes[id] = nil
                count = count + 1
            end
        end
    end

    return count
end

--------------------------------------------------------------------------------
-- 快捷功能 / Quick Functions
--------------------------------------------------------------------------------

--[[
    今天晚些提醒 / Remind later today
    @param email_id string 邮件ID / Email ID
    @param options table 其他选项 / Other options
    @return string, nil 稍后处理ID或错误 / Snooze ID or error
]]
function _M.later_today(email_id, options)
    options = options or {}
    options.email_id = email_id
    options.minutes = _M.PRESET[1].minutes
    return _M.create(options)
end

--[[
    明天提醒 / Remind tomorrow
    @param email_id string 邮件ID / Email ID
    @param options table 其他选项 / Other options
    @return string, nil 稍后处理ID或错误 / Snooze ID or error
]]
function _M.tomorrow(email_id, options)
    options = options or {}
    options.email_id = email_id
    options.minutes = _M.PRESET[2].minutes
    return _M.create(options)
end

--[[
    下周提醒 / Remind next week
    @param email_id string 邮件ID / Email ID
    @param options table 其他选项 / Other options
    @return string, nil 稍后处理ID或错误 / Snooze ID or error
]]
function _M.next_week(email_id, options)
    options = options or {}
    options.email_id = email_id
    options.minutes = _M.PRESET[3].minutes
    return _M.create(options)
end

--[[
    以后处理 / Someday (no reminder)
    @param email_id string 邮件ID / Email ID
    @param options table 其他选项 / Other options
    @return string, nil 稍后处理ID或错误 / Snooze ID or error
]]
function _M.someday(email_id, options)
    options = options or {}
    options.email_id = email_id
    options.minutes = _M.PRESET[5].minutes
    options.remind_at = 0
    return _M.create(options)
end

--[[
    自定义时间提醒 / Custom time reminder
    @param email_id string 邮件ID / Email ID
    @param timestamp number 提醒时间戳 / Reminder timestamp
    @param options table 其他选项 / Other options
    @return string, nil 稍后处理ID或错误 / Snooze ID or error
]]
function _M.at(email_id, timestamp, options)
    options = options or {}
    options.email_id = email_id
    options.remind_at = timestamp
    return _M.create(options)
end

--------------------------------------------------------------------------------
-- 统计 / Statistics
--------------------------------------------------------------------------------

--[[
    获取统计信息 / Get statistics
    @return table 统计信息 / Statistics
]]
function _M.get_stats()
    local stats = {
        total = 0,
        active = 0,
        reminded = 0,
        completed = 0,
        dismissed = 0,
        by_folder = {}
    }

    for _, snooze in pairs(snoozes) do
        stats.total = stats.total + 1

        if snooze.status == _M.STATUS.ACTIVE then
            stats.active = stats.active + 1
        elseif snooze.status == _M.STATUS.REMINDED then
            stats.reminded = stats.reminded + 1
        elseif snooze.status == _M.STATUS.COMPLETED then
            stats.completed = stats.completed + 1
        elseif snooze.status == _M.STATUS.DISMISSED then
            stats.dismissed = stats.dismissed + 1
        end

        stats.by_folder[snooze.folder] = (stats.by_folder[snooze.folder] or 0) + 1
    end

    return stats
end

--------------------------------------------------------------------------------
-- 获取预设列表 / Get Presets
--------------------------------------------------------------------------------

--[[
    获取预设时间列表 / Get preset time list
    @param lang string 语言 / Language
    @return table 预设列表 / Preset list
]]
function _M.get_presets(lang)
    lang = lang or "en"
    local result = {}

    for _, preset in ipairs(_M.PRESET) do
        if lang == "zh" then
            table.insert(result, {
                label = preset.label_zh,
                minutes = preset.minutes
            })
        else
            table.insert(result, {
                label = preset.label,
                minutes = preset.minutes
            })
        end
    end

    return result
end

--------------------------------------------------------------------------------
-- 模块导出 / Module Export
--------------------------------------------------------------------------------

return _M

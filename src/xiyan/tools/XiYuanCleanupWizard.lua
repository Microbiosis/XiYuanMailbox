--[[
XiYuanCleanupWizard - 邮箱清理向导

汐源邮箱 - 潮汐之源，连接无限

引导用户完成邮箱清理的交互式向导，提供清理建议和执行。
]]

------------------------------------------------------------------------------
-- 依赖模块 (延迟加载)
------------------------------------------------------------------------------

local function get_analyzer()
    return require("xiyan.tools.XiYuanAnalyzer")
end

local XiYuanQuota = require("xiyan.tools.XiYuanQuota")

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

local XiYuanCleanupWizard = {}
XiYuanCleanupWizard.__index = XiYuanCleanupWizard
XiYuanCleanupWizard.__name = "XiYuanCleanupWizard"

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- 向导步骤
XiYuanCleanupWizard.STEP = {
    WELCOME = "welcome",           -- 欢迎
    ANALYZING = "analyzing",      -- 分析中
    RESULTS = "results",          -- 显示结果
    SELECT_ITEMS = "select_items", -- 选择项目
    CONFIRM = "confirm",          -- 确认
    EXECUTING = "executing",      -- 执行中
    COMPLETE = "complete",        -- 完成
}

--- 清理类型
XiYuanCleanupWizard.CLEANUP_TYPE = {
    LARGE_FILES = "large_files",
    OLD_MAIL = "old_mail",
    DUPLICATES = "duplicates",
    NEWSLETTER = "newsletter",
    UNREAD = "unread",
    TRASH = "trash",
    SPAM = "spam",
    ARCHIVE = "archive",
    ALL = "all",
}

--- 清理操作
XiYuanCleanupWizard.ACTION = {
    DELETE = "delete",
    ARCHIVE = "archive",
    MARK_READ = "mark_read",
    MOVE_TO_FOLDER = "move_to_folder",
}

--- 清理场景预设
XiYuanCleanupWizard.PRESET = {
    QUICK_CLEAN = "quick_clean",     -- 快速清理
    WEEKLY_MAINTENANCE = "weekly",   -- 每周维护
    MONTHLY_MAINTENANCE = "monthly", -- 每月维护
    STORAGE_EMERGENCY = "emergency", -- 存储紧急
    CUSTOM = "custom",               -- 自定义
}

--- 默认配置
XiYuanCleanupWizard.DEFAULTS = {
    large_file_threshold = 10 * 1024 * 1024,  -- 10MB
    old_mail_days = 365,                       -- 1年前
    unread_days = 30,                          -- 30天未读
    newsletter_keep = 3,                       -- Newsletter保留最新3封
    auto_archive_enabled = true,
    auto_archive_days = 90,
}

------------------------------------------------------------------------------
-- 类型定义
------------------------------------------------------------------------------

---@class CleanupSession
---@field id string 会话 ID
---@field preset string 预设类型
---@field step string 当前步骤
---@field analysis AnalysisResult 分析结果
---@field selected_items string[] 选中的邮件 ID
---@field selected_types string[] 选中的清理类型
---@field action string 执行的操作
---@field result CleanupResult 执行结果
---@field started_at number 开始时间
---@field completed_at number 完成时间

---@class CleanupResult
---@field success boolean 是否成功
---@field deleted_count number 删除数量
---@field archived_count number 归档数量
---@field marked_count number 标记数量
---@field freed_space number 释放空间
---@field errors CleanupError[] 错误列表

---@class CleanupError
---@field mail_id string 邮件 ID
---@field error string 错误信息

---@class CleanupPreset
---@field name string 预设名称
---@field description string 描述
---@field types string[] 清理类型
---@field options table 配置选项

------------------------------------------------------------------------------ @en Create new instance
-- 构造函数 @en Create new instance
------------------------------------------------------------------------------ @en Create new instance

--- function XiYuanCleanupWizard.new @en Function XiYuanCleanupWizard.new
function XiYuanCleanupWizard.new(options)
    local self = setmetatable({}, XiYuanCleanupWizard)

    self._options = {}
    for k, v in pairs(XiYuanCleanupWizard.DEFAULTS) do
        self._options[k] = options and options[k] or v
    end

    -- 依赖模块
    self._analyzer = nil
    self._quota = nil
    self._batch_op = nil

    -- 当前会话
    self._session = nil

    -- 回调函数
    self._callbacks = {
        on_progress = nil,
        on_complete = nil,
        on_error = nil,
    }

    return self
end

------------------------------------------------------------------------------
-- 依赖注入
------------------------------------------------------------------------------

function XiYuanCleanupWizard:set_analyzer(analyzer)
    self._analyzer = analyzer
end

function XiYuanCleanupWizard:set_quota(quota)
    self._quota = quota
end

function XiYuanCleanupWizard:set_batch_operation(batch_op)
    self._batch_op = batch_op
end

------------------------------------------------------------------------------
-- 会话管理
------------------------------------------------------------------------------

function XiYuanCleanupWizard:start_session(preset)
    preset = preset or XiYuanCleanupWizard.PRESET.QUICK_CLEAN

    self._session = {
        id = self:_generate_id(),
        preset = preset,
        step = XiYuanCleanupWizard.STEP.WELCOME,
        analysis = nil,
        selected_items = {},
        selected_types = {},
        action = XiYuanCleanupWizard.ACTION.DELETE,
        result = nil,
        started_at = os.time(),
        completed_at = nil,
    }

    return self._session
end

function XiYuanCleanupWizard:get_session()
    return self._session
end

function XiYuanCleanupWizard:end_session()
    if self._session then
        self._session.completed_at = os.time()
    end
    local session = self._session
    self._session = nil
    return session
end

------------------------------------------------------------------------------
-- 清理预设
------------------------------------------------------------------------------

function XiYuanCleanupWizard:get_presets()
    return {
        {
            id = XiYuanCleanupWizard.PRESET.QUICK_CLEAN,
            name = "快速清理",
            description = "清理垃圾箱和大文件，快速释放空间",
            types = {
                XiYuanCleanupWizard.CLEANUP_TYPE.TRASH,
                XiYuanCleanupWizard.CLEANUP_TYPE.LARGE_FILES,
            },
        },
        {
            id = XiYuanCleanupWizard.PRESET.WEEKLY_MAINTENANCE,
            name = "每周维护",
            description = "清理未读邮件和旧 Newsletter",
            types = {
                XiYuanCleanupWizard.CLEANUP_TYPE.TRASH,
                XiYuanCleanupWizard.CLEANUP_TYPE.UNREAD,
                XiYuanCleanupWizard.CLEANUP_TYPE.NEWSLETTER,
            },
        },
        {
            id = XiYuanCleanupWizard.PRESET.MONTHLY_MAINTENANCE,
            name = "每月维护",
            description = "全面清理，包括旧邮件和重复附件",
            types = {
                XiYuanCleanupWizard.CLEANUP_TYPE.TRASH,
                XiYuanCleanupWizard.CLEANUP_TYPE.OLD_MAIL,
                XiYuanCleanupWizard.CLEANUP_TYPE.LARGE_FILES,
                XiYuanCleanupWizard.CLEANUP_TYPE.DUPLICATES,
                XiYuanCleanupWizard.CLEANUP_TYPE.NEWSLETTER,
            },
        },
        {
            id = XiYuanCleanupWizard.PRESET.STORAGE_EMERGENCY,
            name = "存储紧急",
            description = "尽可能释放存储空间",
            types = {
                XiYuanCleanupWizard.CLEANUP_TYPE.TRASH,
                XiYuanCleanupWizard.CLEANUP_TYPE.SPAM,
                XiYuanCleanupWizard.CLEANUP_TYPE.OLD_MAIL,
                XiYuanCleanupWizard.CLEANUP_TYPE.DUPLICATES,
            },
        },
        {
            id = XiYuanCleanupWizard.PRESET.CUSTOM,
            name = "自定义",
            description = "选择要清理的内容",
            types = {},
        },
    }
end

function XiYuanCleanupWizard:get_cleanup_types()
    return {
        {
            id = XiYuanCleanupWizard.CLEANUP_TYPE.TRASH,
            name = "垃圾箱",
            icon = "🗑️",
            description = "清空垃圾箱，永久删除邮件",
            impact = "high",
        },
        {
            id = XiYuanCleanupWizard.CLEANUP_TYPE.SPAM,
            name = "垃圾邮件",
            icon = "🚫",
            description = "删除垃圾邮件文件夹中的邮件",
            impact = "medium",
        },
        {
            id = XiYuanCleanupWizard.CLEANUP_TYPE.LARGE_FILES,
            name = "大文件附件",
            icon = "📎",
            description = string.format("清理超过 %s 的附件", 
                XiYuanQuota.format_size(self._options.large_file_threshold)),
            impact = "high",
        },
        {
            id = XiYuanCleanupWizard.CLEANUP_TYPE.OLD_MAIL,
            name = "旧邮件",
            icon = "📅",
            description = string.format("归档超过 %d 天的邮件", self._options.old_mail_days),
            impact = "medium",
        },
        {
            id = XiYuanCleanupWizard.CLEANUP_TYPE.DUPLICATES,
            name = "重复附件",
            icon = "📋",
            description = "查找并删除重复的附件",
            impact = "medium",
        },
        {
            id = XiYuanCleanupWizard.CLEANUP_TYPE.NEWSLETTER,
            name = "订阅邮件",
            icon = "📬",
            description = "清理未读的订阅邮件",
            impact = "low",
        },
        {
            id = XiYuanCleanupWizard.CLEANUP_TYPE.UNREAD,
            name = "长期未读",
            icon = "📧",
            description = string.format("清理 %d 天以上未读的邮件", self._options.unread_days),
            impact = "low",
        },
        {
            id = XiYuanCleanupWizard.CLEANUP_TYPE.ARCHIVE,
            name = "归档邮件",
            icon = "📦",
            description = "将旧邮件移至归档文件夹",
            impact = "low",
        },
    }
end

------------------------------------------------------------------------------
-- 分析流程
------------------------------------------------------------------------------

function XiYuanCleanupWizard:run_analysis(mails)
    if not self._session then
        self:start_session()
    end

    self._session.step = XiYuanCleanupWizard.STEP.ANALYZING

    -- 确保有分析器
    if not self._analyzer then
        local XiYuanAnalyzer = get_analyzer()
        self._analyzer = XiYuanAnalyzer.new({
            large_file_threshold = self._options.large_file_threshold,
            old_mail_days = self._options.old_mail_days,
            unread_threshold_days = self._options.unread_days,
        })
    end

    -- 添加邮件数据
    self._analyzer:clear()
    self._analyzer:add_mails(mails)

    -- 触发进度回调
    self:_notify_progress("analyzing", 0.1)

    -- 执行分析
    local analysis = self._analyzer:analyze_all()

    self:_notify_progress("analyzing", 0.5)

    -- 获取配额信息
    local quota_info = nil
    if self._quota then
        quota_info = self._quota:get_status()
    end

    self:_notify_progress("analyzing", 0.9)

    self._session.analysis = {
        storage = analysis.storage,
        results = analysis,
        quota = quota_info,
        analyzed_at = os.time(),
    }

    self._session.step = XiYuanCleanupWizard.STEP.RESULTS

    self:_notify_progress("analyzing", 1.0)

    return self._session.analysis
end

------------------------------------------------------------------------------
-- 项目选择
------------------------------------------------------------------------------

function XiYuanCleanupWizard:select_types(types)
    if not self._session then
        return false
    end

    self._session.selected_types = types or {}
    self._session.step = XiYuanCleanupWizard.STEP.SELECT_ITEMS

    return true
end

function XiYuanCleanupWizard:select_items(item_ids)
    if not self._session then
        return false
    end

    self._session.selected_items = item_ids or {}
    return true
end

function XiYuanCleanupWizard:toggle_item(item_id)
    if not self._session then
        return false
    end

    local items = self._session.selected_items
    for i, id in ipairs(items) do
        if id == item_id then
            table.remove(items, i)
            return false  -- 取消选中
        end
    end

    table.insert(items, item_id)
    return true  -- 选中
end

function XiYuanCleanupWizard:select_all_of_type(cleanup_type)
    if not self._session or not self._session.analysis then
        return 0
    end

    local results = self._session.analysis.results
    local items = {}

    local type_map = {
        [XiYuanCleanupWizard.CLEANUP_TYPE.LARGE_FILES] = results.large_files,
        [XiYuanCleanupWizard.CLEANUP_TYPE.OLD_MAIL] = results.old_mail,
        [XiYuanCleanupWizard.CLEANUP_TYPE.DUPLICATES] = results.duplicates,
        [XiYuanCleanupWizard.CLEANUP_TYPE.UNREAD] = results.unread_long,
        [XiYuanCleanupWizard.CLEANUP_TYPE.NEWSLETTER] = results.newsletter,
        [XiYuanCleanupWizard.CLEANUP_TYPE.ARCHIVE] = results.archive_candidates,
    }

    local analysis_items = type_map[cleanup_type]
    if analysis_items and analysis_items.items then
        for _, item in ipairs(analysis_items.items) do
            table.insert(items, item.id)
        end
    end

    -- 添加到选中列表
    for _, id in ipairs(items) do
        local found = false
        for _, existing in ipairs(self._session.selected_items) do
            if existing == id then
                found = true
                break
            end
        end
        if not found then
            table.insert(self._session.selected_items, id)
        end
    end

    return #items
end

function XiYuanCleanupWizard:deselect_all_of_type(cleanup_type)
    if not self._session then
        return 0
    end

    local results = self._session.analysis and self._session.analysis.results or {}
    local type_map = {
        [XiYuanCleanupWizard.CLEANUP_TYPE.LARGE_FILES] = results.large_files,
        [XiYuanCleanupWizard.CLEANUP_TYPE.OLD_MAIL] = results.old_mail,
        [XiYuanCleanupWizard.CLEANUP_TYPE.DUPLICATES] = results.duplicates,
        [XiYuanCleanupWizard.CLEANUP_TYPE.UNREAD] = results.unread_long,
        [XiYuanCleanupWizard.CLEANUP_TYPE.NEWSLETTER] = results.newsletter,
        [XiYuanCleanupWizard.CLEANUP_TYPE.ARCHIVE] = results.archive_candidates,
    }

    local removed = 0
    local analysis_items = type_map[cleanup_type]
    if analysis_items and analysis_items.items then
        for _, item in ipairs(analysis_items.items) do
            for i = #self._session.selected_items, 1, -1 do
                if self._session.selected_items[i] == item.id then
                    table.remove(self._session.selected_items, i)
                    removed = removed + 1
                    break
                end
            end
        end
    end

    return removed
end

function XiYuanCleanupWizard:get_selected_items()
    if not self._session then
        return {}
    end
    return self._session.selected_items
end

function XiYuanCleanupWizard:get_selected_summary()
    if not self._session then
        return nil
    end

    local analysis = self._session.analysis
    if not analysis then
        return nil
    end

    local selected_ids = {}
    for _, id in ipairs(self._session.selected_items) do
        selected_ids[id] = true
    end

    local summary = {
        total_count = 0,
        total_size = 0,
        by_type = {},
    }

    local type_map = {
        [XiYuanCleanupWizard.CLEANUP_TYPE.LARGE_FILES] = "large_files",
        [XiYuanCleanupWizard.CLEANUP_TYPE.OLD_MAIL] = "old_mail",
        [XiYuanCleanupWizard.CLEANUP_TYPE.DUPLICATES] = "duplicates",
        [XiYuanCleanupWizard.CLEANUP_TYPE.UNREAD] = "unread_long",
        [XiYuanCleanupWizard.CLEANUP_TYPE.NEWSLETTER] = "newsletter",
        [XiYuanCleanupWizard.CLEANUP_TYPE.ARCHIVE] = "archive_candidates",
    }

    for cleanup_type, result_key in pairs(type_map) do
        local result = analysis.results[result_key]
        if result and result.items then
            local count = 0
            local size = 0
            for _, item in ipairs(result.items) do
                if selected_ids[item.id] then
                    count = count + 1
                    size = size + (item.size or 0)
                end
            end
            if count > 0 then
                summary.by_type[cleanup_type] = {
                    count = count,
                    size = size,
                }
                summary.total_count = summary.total_count + count
                summary.total_size = summary.total_size + size
            end
        end
    end

    return summary
end

------------------------------------------------------------------------------
-- 操作确认与执行
------------------------------------------------------------------------------

function XiYuanCleanupWizard:set_action(action)
    if not self._session then
        return false
    end

    if action == XiYuanCleanupWizard.ACTION.DELETE or
       action == XiYuanCleanupWizard.ACTION.ARCHIVE or
       action == XiYuanCleanupWizard.ACTION.MARK_READ or
       action == XiYuanCleanupWizard.ACTION.MOVE_TO_FOLDER then
        self._session.action = action
        return true
    end

    return false
end

function XiYuanCleanupWizard:get_confirmation_message()
    if not self._session then
        return nil
    end

    local summary = self:get_selected_summary()
    if not summary or summary.total_count == 0 then
        return "没有选中任何邮件"
    end

    local action_desc = {
        [XiYuanCleanupWizard.ACTION.DELETE] = "删除",
        [XiYuanCleanupWizard.ACTION.ARCHIVE] = "归档",
        [XiYuanCleanupWizard.ACTION.MARK_READ] = "标记为已读",
        [XiYuanCleanupWizard.ACTION.MOVE_TO_FOLDER] = "移动到文件夹",
    }

    local action = action_desc[self._session.action] or "处理"

    return string.format(
        "确认%s %d 封邮件 (%.2f MB)?",
        action,
        summary.total_count,
        summary.total_size / 1024 / 1024
    )
end

function XiYuanCleanupWizard:confirm()
    if not self._session then
        return false
    end

    local summary = self:get_selected_summary()
    if not summary or summary.total_count == 0 then
        return false
    end

    self._session.step = XiYuanCleanupWizard.STEP.CONFIRM
    return true
end

function XiYuanCleanupWizard:_make_error(message)
    local result = { success = false, errors = {{ error = message }} }
    if self._session then
        self._session.result = result
        self._session.step = XiYuanCleanupWizard.STEP.COMPLETE
    end
    return result
end

function XiYuanCleanupWizard:execute(mail_lookup_callback)
    if not self._session then
        return nil
    end

    self._session.step = XiYuanCleanupWizard.STEP.EXECUTING

    local result = {
        success = true,
        deleted_count = 0,
        archived_count = 0,
        marked_count = 0,
        moved_count = 0,
        freed_space = 0,
        errors = {},
    }

    local selected_ids = {}
    for _, id in ipairs(self._session.selected_items) do
        selected_ids[id] = true
    end

    -- 获取邮件数据
    local mails_to_process = {}
    for _, id in ipairs(self._session.selected_items) do
        local mail = nil
        if mail_lookup_callback then
            mail = mail_lookup_callback(id)
        end
        if mail then
            table.insert(mails_to_process, mail)
        end
    end

    self:_notify_progress("executing", 0.1)

    if #mails_to_process == 0 then
        result.success = false
        result.errors = {{error = "No mails found"}}
        self._session.result = result
        return result
    end

    -- 批量操作模块必须通过 set_batch_operation() 注入
    if not self._batch_op then
        return self:_make_error("Batch operation not set. Call set_batch_operation() first.")
    end

    self._batch_op:clear_mails()
    self._batch_op:add_mails(mails_to_process)
    self._batch_op:select_all()

    self:_notify_progress("executing", 0.3)

    -- 执行操作
    local action = self._session.action
    local batch_result

    if action == XiYuanCleanupWizard.ACTION.DELETE then
        batch_result = self._batch_op:delete()
        result.deleted_count = batch_result.success
        result.freed_space = self:_sum_mail_sizes(mails_to_process)

    elseif action == XiYuanCleanupWizard.ACTION.ARCHIVE then
        batch_result = self._batch_op:archive()
        result.archived_count = batch_result.success
        -- 归档不释放空间，只是移动

    elseif action == XiYuanCleanupWizard.ACTION.MARK_READ then
        batch_result = self._batch_op:mark_read()
        result.marked_count = batch_result.success

    elseif action == XiYuanCleanupWizard.ACTION.MOVE_TO_FOLDER then
        -- 默认移动到 Archive
        batch_result = self._batch_op:move_to("Archive")
        result.moved_count = batch_result.success
    end

    -- 处理错误
    if batch_result.errors then
        for _, err in ipairs(batch_result.errors) do
            table.insert(result.errors, err)
        end
    end

    if batch_result.failed > 0 then
        result.success = false
    end

    self:_notify_progress("executing", 0.9)

    -- 更新配额
    if self._quota and result.freed_space > 0 then
        self._quota:remove_usage(result.freed_space, result.deleted_count)
    end

    self._session.result = result
    self._session.step = XiYuanCleanupWizard.STEP.COMPLETE

    self:_notify_progress("executing", 1.0)

    -- 触发完成回调
    if self._callbacks.on_complete then
        self._callbacks.on_complete(result)
    end

    return result
end

------------------------------------------------------------------------------
-- 自动归档
------------------------------------------------------------------------------

function XiYuanCleanupWizard:setup_auto_archive(scheduler, options)
    if not self._options.auto_archive_enabled then
        return false
    end

    if not scheduler then
        return false
    end

    options = options or {}

    local days = options.days or self._options.auto_archive_days

    scheduler:schedule_cleanup({
        name = "自动归档旧邮件",
        description = string.format("自动归档 %d 天前的已读邮件", days),
        schedule = {
            type = XiYuanCleanupWizard.RECURRING_TYPE.WEEKLY,
        },
        params = {
            action = "archive",
            min_age_days = days,
            read_only = true,
        },
    })

    return true
end

------------------------------------------------------------------------------
-- 辅助方法
------------------------------------------------------------------------------

function XiYuanCleanupWizard:_generate_id()
    return "cleanup_" .. os.time() .. "_" .. math.random(1000, 9999)
end

function XiYuanCleanupWizard:_notify_progress(stage, progress)
    if self._callbacks.on_progress then
        self._callbacks.on_progress(stage, progress)
    end
end

function XiYuanCleanupWizard:_sum_mail_sizes(mails)
    local total = 0
    for _, mail in ipairs(mails) do
        total = total + (mail.size or mail.body_size or 0)
    end
    return total
end

------------------------------------------------------------------------------
-- 回调
------------------------------------------------------------------------------

function XiYuanCleanupWizard:on_progress(callback)
    self._callbacks.on_progress = callback
end

function XiYuanCleanupWizard:on_complete(callback)
    self._callbacks.on_complete = callback
end

function XiYuanCleanupWizard:on_error(callback)
    self._callbacks.on_error = callback
end

------------------------------------------------------------------------------
-- 配置
------------------------------------------------------------------------------

function XiYuanCleanupWizard:set_option(key, value)
    self._options[key] = value
end

function XiYuanCleanupWizard:get_option(key)
    return self._options[key]
end

------------------------------------------------------------------------------
-- 便捷函数
------------------------------------------------------------------------------

function XiYuanCleanupWizard.quick_cleanup(mails, options, mail_lookup_callback)
    local wizard = XiYuanCleanupWizard.new(options)
    wizard:start_session(XiYuanCleanupWizard.PRESET.QUICK_CLEAN)
    wizard:run_analysis(mails)

    -- 选择垃圾箱和大文件
    wizard:select_all_of_type(XiYuanCleanupWizard.CLEANUP_TYPE.TRASH)
    wizard:select_all_of_type(XiYuanCleanupWizard.CLEANUP_TYPE.LARGE_FILES)

    wizard:confirm()
    return wizard:execute(mail_lookup_callback)
end

function XiYuanCleanupWizard.get_cleanup_recommendations(mails, options)
    local wizard = XiYuanCleanupWizard.new(options)
    local analysis = nil

    -- 使用分析器获取分析结果
    local XiYuanAnalyzer = get_analyzer()
    local analyzer = XiYuanAnalyzer.new(options)
    analyzer:add_mails(mails)
    analysis = analyzer:analyze_all()

    -- 汇总建议
    local recommendations = {}

    -- 检查存储使用
    local storage = analysis.storage
    if storage.total_size > 5 * 1024 * 1024 * 1024 then  -- > 5GB
        table.insert(recommendations, {
            priority = "high",
            title = "存储空间接近配额",
            description = string.format("已使用 %.2f GB", storage.total_size / 1024 / 1024 / 1024),
            action = "quick_clean",
        })
    end

    -- 检查旧邮件
    if analysis.old_mail.count > 100 then
        table.insert(recommendations, {
            priority = "medium",
            title = "发现大量旧邮件",
            description = string.format("%d 封旧邮件可归档 (%.2f MB)",
                analysis.old_mail.count, analysis.old_mail.total_size / 1024 / 1024),
            action = "archive_old",
        })
    end

    -- 检查大文件
    if analysis.large_files.count > 0 then
        table.insert(recommendations, {
            priority = "medium",
            title = "发现大文件附件",
            description = string.format("%d 个大文件 (%.2f MB)",
                analysis.large_files.count, analysis.large_files.total_size / 1024 / 1024),
            action = "clean_large",
        })
    end

    -- 检查重复附件
    if analysis.duplicates.count > 0 then
        table.insert(recommendations, {
            priority = "low",
            title = "发现重复附件",
            description = string.format("%d 组重复附件浪费 %.2f MB",
                analysis.duplicates.count, analysis.duplicates.total_size / 1024 / 1024),
            action = "clean_duplicates",
        })
    end

    return recommendations
end

return XiYuanCleanupWizard

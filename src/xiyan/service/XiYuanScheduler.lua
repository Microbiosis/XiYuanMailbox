--[[
XiYuanScheduler - 定时任务调度器

汐源邮箱 - 潮汐之源，连接无限

提供邮件定时发送、定时提醒、定时操作等能力。
]]

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

local setmetatable = setmetatable
local Strings = require("xiyan.core.XiYuanStrings")
local generate_id = Strings.generate_id
local merge_defaults = Strings.merge_defaults
local XiYuanScheduler = {}
XiYuanScheduler.__index = XiYuanScheduler
XiYuanScheduler.__name = "XiYuanScheduler"

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- 调度类型
XiYuanScheduler.TYPE = {
    ONCE = "once",           -- 单次执行
    RECURRING = "recurring", -- 重复执行
    CRON = "cron",           -- Cron 表达式
    INTERVAL = "interval",   -- 间隔执行
}

--- 时间单位
XiYuanScheduler.UNIT = {
    MINUTE = "minute",
    HOUR = "hour",
    DAY = "day",
    WEEK = "week",
    MONTH = "month",
}

--- 状态
XiYuanScheduler.STATUS = {
    SCHEDULED = "scheduled",
    RUNNING = "running",
    COMPLETED = "completed",
    CANCELLED = "cancelled",
    FAILED = "failed",
    PAUSED = "paused",
}

--- 默认配置
XiYuanScheduler.DEFAULTS = {
    timezone = "local",
    max_concurrent = 5,
    check_interval = 1,
    persist_queue = true,
    enable_notifications = true,
}

------------------------------------------------------------------------------
-- 类型定义
------------------------------------------------------------------------------

---@class ScheduledTask
---@field id string 任务 ID
---@field type string 调度类型
---@field name string 任务名称
---@field description string 描述
---@field task_type string 任务类型 (send_mail, reminder, cleanup 等)
---@field params table 任务参数
---@field schedule table 调度配置
---@field status string 状态
---@field created_at number 创建时间
---@field updated_at number 更新时间
---@field next_run_at number 下次执行时间
---@field last_run_at number 上次执行时间
---@field run_count number 执行次数
---@field max_runs number 最大执行次数 (0 = 无限)
---@field enabled boolean 是否启用

---@class TaskResult
---@field task_id string 任务 ID
---@field success boolean 是否成功
---@field result any 执行结果
---@field error string|null 错误信息
---@field duration number 执行耗时
---@field timestamp number 执行时间

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------ @en Create new instance

--- 创建调度器 @en Create new instance
-- @tparam[opt] table options 配置 @en Create new instance
-- @treturn XiYuanScheduler 调度器实例 @en Create new instance
--- 初始化调度器 @en Initialize scheduler
function XiYuanScheduler.new(options)
    local self = setmetatable({}, XiYuanScheduler)

    merge_defaults(self, XiYuanScheduler.DEFAULTS, options)

    -- 任务存储
    self._tasks = {}

    -- 任务处理器
    self._handlers = {}

    -- 回调函数
    self._callbacks = {
        on_task_start = nil,
        on_task_complete = nil,
        on_task_error = nil,
        on_task_scheduled = nil,
    }

    -- 统计
    self._stats = {
        total_scheduled = 0,
        total_completed = 0,
        total_failed = 0,
        last_check_at = 0,
    }

    -- 运行状态
    self._running = false

    -- 注册默认处理器
    self:_register_default_handlers()

    return self
end

------------------------------------------------------------------------------
-- 任务管理
------------------------------------------------------------------------------

--- 创建定时任务
-- @tparam table options 任务配置
-- @treturn string|nil 任务 ID
--- 创建任务 @en Create task
function XiYuanScheduler:create_task(options)
    local task = {
        id = options.id or self:_generate_id(),
        type = options.type or XiYuanScheduler.TYPE.ONCE,
        name = options.name or "未命名任务",
        description = options.description or "",
        task_type = options.task_type or "generic",
        params = options.params or {},
        schedule = options.schedule or {},
        status = XiYuanScheduler.STATUS.SCHEDULED,
        created_at = os.time(),
        updated_at = os.time(),
        next_run_at = options.next_run_at or self:_calculate_next_run(options.schedule),
        last_run_at = 0,
        run_count = 0,
        max_runs = options.max_runs or 0,
        enabled = options.enabled ~= false,
    }

    -- 验证任务类型
    if not self._handlers[task.task_type] then
        return nil, "Unknown task type: " .. task.task_type
    end

    self._tasks[task.id] = task
    self._stats.total_scheduled = self._stats.total_scheduled + 1

    -- 回调
    if self._callbacks.on_task_scheduled then
        self._callbacks.on_task_scheduled(task)
    end

    return task.id
end

--- 创建单次任务（定时发送邮件）
-- @tparam table options 任务配置
-- @treturn string|nil 任务 ID
--- 计划发送 @en Schedule send
function XiYuanScheduler:schedule_send(options)
    return self:create_task({
        name = options.name or "定时发送",
        task_type = "send_mail",
        type = XiYuanScheduler.TYPE.ONCE,
        params = {
            to = options.to,
            cc = options.cc,
            bcc = options.bcc,
            subject = options.subject,
            body = options.body,
            attachments = options.attachments,
        },
        schedule = {
            execute_at = options.execute_at or options.send_at,
        },
        next_run_at = options.execute_at or options.send_at,
    })
end

--- 创建定时提醒
-- @tparam table options 提醒配置
-- @treturn string|nil 任务 ID
--- 计划提醒 @en Schedule reminder
function XiYuanScheduler:schedule_reminder(options)
    return self:create_task({
        name = options.name or "提醒",
        task_type = "reminder",
        type = XiYuanScheduler.TYPE.ONCE,
        params = {
            mail_id = options.mail_id,
            message = options.message,
            priority = options.priority,
        },
        schedule = {
            execute_at = options.remind_at,
        },
        next_run_at = options.remind_at,
    })
end

--- 创建定期清理任务
-- @tparam table options 清理配置
-- @treturn string|nil 任务 ID
--- 计划清理 @en Schedule cleanup
function XiYuanScheduler:schedule_cleanup(options)
    return self:create_task({
        name = options.name or "定期清理",
        task_type = "cleanup",
        type = XiYuanScheduler.TYPE.RECURRING,
        params = {
            folder = options.folder,
            older_than_days = options.older_than_days,
            keep_starred = options.keep_starred,
            action = options.action or "archive",
        },
        schedule = {
            unit = options.unit or XiYuanScheduler.UNIT.WEEK,
            interval = options.interval or 1,
            day_of_week = options.day_of_week,
            time_of_day = options.time_of_day,
        },
        max_runs = 0, -- 无限重复
    })
end

--- 创建间隔任务
-- @tparam table options 任务配置
-- @treturn string|nil 任务 ID
--- 创建间隔任务 @en Create interval task
function XiYuanScheduler:create_interval_task(options)
    return self:create_task({
        name = options.name or "间隔任务",
        task_type = options.task_type,
        type = XiYuanScheduler.TYPE.INTERVAL,
        params = options.params,
        schedule = {
            interval = options.interval or 60,
        },
        max_runs = options.max_runs or 0,
    })
end

--- 获取任务
-- @tparam string task_id 任务 ID
-- @treturn ScheduledTask|nil 任务
--- 获取任务 @en Get task
function XiYuanScheduler:get_task(task_id)
    return self._tasks[task_id]
end

--- 获取所有任务
-- @tparam[opt] table filter 过滤条件
-- @treturn ScheduledTask[] 任务列表
--- 获取任务列表 @en Get tasks
function XiYuanScheduler:get_tasks(filter)
    filter = filter or {}

    local tasks = {}
    for _, task in pairs(self._tasks) do
        if self:_task_matches_filter(task, filter) then
            table.insert(tasks, task)
        end
    end

    -- 按下次执行时间排序
    table.sort(tasks, function(a, b)
        return a.next_run_at < b.next_run_at
    end)

    return tasks
end

--- 检查过滤器匹配 @en Check filter match
function XiYuanScheduler:_task_matches_filter(task, filter)
    if filter.status and task.status ~= filter.status then
        return false
    end

    if filter.task_type and task.task_type ~= filter.task_type then
        return false
    end

    if filter.enabled ~= nil and task.enabled ~= filter.enabled then
        return false
    end

    if filter.upcoming then
        if task.next_run_at == 0 or task.next_run_at > os.time() + filter.upcoming then
            return false
        end
    end

    return true
end

--- 更新任务
-- @tparam string task_id 任务 ID
-- @tparam table updates 更新内容
-- @treturn boolean 是否成功
--- 更新任务 @en Update task
function XiYuanScheduler:update_task(task_id, updates)
    local task = self._tasks[task_id]

    if not task then
        return false, "Task not found"
    end

    -- 更新字段
    if updates.name ~= nil then task.name = updates.name end
    if updates.description ~= nil then task.description = updates.description end
    if updates.params ~= nil then task.params = updates.params end
    if updates.schedule ~= nil then task.schedule = updates.schedule end
    if updates.enabled ~= nil then task.enabled = updates.enabled end
    if updates.max_runs ~= nil then task.max_runs = updates.max_runs end

    if updates.next_run_at ~= nil then
        task.next_run_at = updates.next_run_at
    elseif updates.schedule then
        task.next_run_at = self:_calculate_next_run(updates.schedule)
    end

    task.updated_at = os.time()

    return true
end

--- 删除任务
-- @tparam string task_id 任务 ID
-- @treturn boolean 是否成功
--- 删除任务 @en Delete task
function XiYuanScheduler:delete_task(task_id)
    if self._tasks[task_id] then
        self._tasks[task_id] = nil
        return true
    end
    return false
end

--- 取消任务
-- @tparam string task_id 任务 ID
-- @treturn boolean 是否成功
--- 取消任务 @en Cancel task
function XiYuanScheduler:cancel_task(task_id)
    local task = self._tasks[task_id]

    if not task then
        return false, "Task not found"
    end

    task.status = XiYuanScheduler.STATUS.CANCELLED
    task.enabled = false
    task.updated_at = os.time()

    return true
end

--- 暂停任务
-- @tparam string task_id 任务 ID
-- @treturn boolean 是否成功
--- 暂停任务 @en Pause task
function XiYuanScheduler:pause_task(task_id)
    local task = self._tasks[task_id]

    if not task then
        return false, "Task not found"
    end

    task.status = XiYuanScheduler.STATUS.PAUSED
    task.updated_at = os.time()

    return true
end

--- 恢复任务
-- @tparam string task_id 任务 ID
-- @treturn boolean 是否成功
--- 恢复任务 @en Resume task
function XiYuanScheduler:resume_task(task_id)
    local task = self._tasks[task_id]

    if not task then
        return false, "Task not found"
    end

    task.status = XiYuanScheduler.STATUS.SCHEDULED
    task.next_run_at = self:_calculate_next_run(task.schedule)
    task.updated_at = os.time()

    return true
end

--- 立即执行任务
-- @tparam string task_id 任务 ID
-- @treturn TaskResult 执行结果
--- 立即运行任务 @en Run task now
function XiYuanScheduler:run_task_now(task_id)
    local task = self._tasks[task_id]

    if not task then
        return {success = false, error = "Task not found"}
    end

    return self:_execute_task(task)
end

------------------------------------------------------------------------------
-- 调度执行
------------------------------------------------------------------------------

--- 检查并执行到期任务
-- @tparam[opt] number current_time 当前时间
-- @treturn TaskResult[] 执行结果
function XiYuanScheduler:check_and_execute(current_time)
    current_time = current_time or os.time()
    self._stats.last_check_at = current_time

    local results = {}
    local tasks = self:get_tasks({
        enabled = true,
        status = XiYuanScheduler.STATUS.SCHEDULED,
    })

    for _, task in ipairs(tasks) do
        if task.next_run_at <= current_time then
            local result = self:_execute_task(task)
            table.insert(results, result)

            -- 更新下次执行时间（如果是重复任务）
            if task.type ~= XiYuanScheduler.TYPE.ONCE then
                local next_time = self:_calculate_next_run(task.schedule)
                task.next_run_at = next_time
            end
        end
    end

    return results
end

--- 执行任务
-- @tparam ScheduledTask task 任务
-- @treturn TaskResult 结果
function XiYuanScheduler:_execute_task(task)
    local start_time = os.clock()

    -- 更新任务状态
    task.status = XiYuanScheduler.STATUS.RUNNING
    task.updated_at = os.time()

    -- 获取处理器
    local handler = self._handlers[task.task_type]

    if not handler then
        task.status = XiYuanScheduler.STATUS.FAILED
        task.updated_at = os.time()
        task.run_count = task.run_count + 1

        return {
            task_id = task.id,
            success = false,
            error = "No handler for task type: " .. task.task_type,
            duration = os.clock() - start_time,
            timestamp = os.time(),
        }
    end

    -- 执行处理函数
    local ok, result = pcall(handler, task.params)

    local task_result = {
        task_id = task.id,
        success = false,
        result = nil,
        error = nil,
        duration = os.clock() - start_time,
        timestamp = os.time(),
    }

    if ok then
        task_result.success = true
        task_result.result = result
        task.status = XiYuanScheduler.STATUS.COMPLETED
        self._stats.total_completed = self._stats.total_completed + 1

        -- 回调
        if self._callbacks.on_task_complete then
            self._callbacks.on_task_complete(task, task_result)
        end
    else
        task_result.error = tostring(result)
        task.status = XiYuanScheduler.STATUS.FAILED
        self._stats.total_failed = self._stats.total_failed + 1

        -- 回调
        if self._callbacks.on_task_error then
            self._callbacks.on_task_error(task, task_result)
        end
    end

    task.run_count = task.run_count + 1
    task.last_run_at = os.time()
    task.updated_at = os.time()

    -- 检查是否达到最大执行次数
    if task.max_runs > 0 and task.run_count >= task.max_runs then
        task.enabled = false
        task.status = XiYuanScheduler.STATUS.CANCELLED
    end

    return task_result
end

--- 计算下次执行时间
-- @tparam table schedule 调度配置
-- @treturn number 时间戳
function XiYuanScheduler:_calculate_next_run(schedule)
    if not schedule then
        return 0
    end

    local now = os.time()

    -- 定时执行
    if schedule.execute_at then
        if schedule.execute_at > now then
            return schedule.execute_at
        end
        -- 如果已过期，返回 0 表示不再执行
        return 0
    end

    -- 间隔执行
    if schedule.interval then
        return now + schedule.interval
    end

    -- 重复执行
    if schedule.unit and schedule.interval then
        local next_time = now
        local interval_seconds = self:_unit_to_seconds(schedule.unit) * schedule.interval

        -- 调整到指定时间
        if schedule.time_of_day then
            local hour, min, sec = schedule.time_of_day:match("(%d+):(%d+):?(%d*)")
            hour = tonumber(hour) or 0
            min = tonumber(min) or 0
            sec = tonumber(sec) or 0

            -- 计算今天的指定时间
            local now_table = os.date("*t", now)
            local target_time = os.time({
                year = now_table.year,
                month = now_table.month,
                day = now_table.day,
                hour = hour,
                min = min,
                sec = sec,
            })

            if target_time <= now then
                target_time = target_time + interval_seconds
            end

            return target_time
        end

        return now + interval_seconds
    end

    return 0
end

--- 单位转换为秒
function XiYuanScheduler:_unit_to_seconds(unit)
    if unit == XiYuanScheduler.UNIT.MINUTE then
        return 60
    elseif unit == XiYuanScheduler.UNIT.HOUR then
        return 3600
    elseif unit == XiYuanScheduler.UNIT.DAY then
        return 86400
    elseif unit == XiYuanScheduler.UNIT.WEEK then
        return 604800
    elseif unit == XiYuanScheduler.UNIT.MONTH then
        return 2592000 -- 近似 30 天
    end
    return 0
end

--- 生成任务 ID
function XiYuanScheduler:_generate_id()
    return generate_id("task_")
end

------------------------------------------------------------------------------
-- 任务处理器
------------------------------------------------------------------------------

--- 注册任务处理器
-- @tparam string task_type 任务类型
-- @tparam function handler 处理函数
function XiYuanScheduler:register_handler(task_type, handler)
    self._handlers[task_type] = handler
end

--- 注册默认处理器
function XiYuanScheduler:_register_default_handlers()
    -- 通用任务
    self:register_handler("generic", function(params)
        return {
            success = true,
            timestamp = os.time(),
        }
    end)

    -- 发送邮件
    self:register_handler("send_mail", function(params)
        -- 实际发送逻辑由邮件服务处理
        return {
            sent = true,
            to = params.to,
            subject = params.subject,
            timestamp = os.time(),
        }
    end)

    -- 提醒
    self:register_handler("reminder", function(params)
        -- 实际提醒逻辑由通知系统处理
        return {
            reminded = true,
            message = params.message,
            timestamp = os.time(),
        }
    end)

    -- 清理
    self:register_handler("cleanup", function(params)
        -- 实际清理逻辑由批量操作处理
        return {
            cleaned = true,
            folder = params.folder,
            timestamp = os.time(),
        }
    end)
end

------------------------------------------------------------------------------
-- 回调
------------------------------------------------------------------------------

function XiYuanScheduler:on_task_start(callback)
    self._callbacks.on_task_start = callback
end

function XiYuanScheduler:on_task_complete(callback)
    self._callbacks.on_task_complete = callback
end

function XiYuanScheduler:on_task_error(callback)
    self._callbacks.on_task_error = callback
end

function XiYuanScheduler:on_task_scheduled(callback)
    self._callbacks.on_task_scheduled = callback
end

------------------------------------------------------------------------------
-- 统计
------------------------------------------------------------------------------

function XiYuanScheduler:get_stats()
    local by_status = {}
    for _, task in pairs(self._tasks) do
        by_status[task.status] = (by_status[task.status] or 0) + 1
    end

    return {
        total_tasks = #self:get_tasks(),
        enabled_tasks = #self:get_tasks({enabled = true}),
        scheduled_tasks = #self:get_tasks({status = XiYuanScheduler.STATUS.SCHEDULED}),
        total_scheduled = self._stats.total_scheduled,
        total_completed = self._stats.total_completed,
        total_failed = self._stats.total_failed,
        by_status = by_status,
        last_check_at = self._stats.last_check_at,
    }
end

------------------------------------------------------------------------------
-- 查询
------------------------------------------------------------------------------

--- 获取即将执行的任务
-- @tparam number within_seconds 秒数内
-- @treturn ScheduledTask[] 任务列表
function XiYuanScheduler:get_upcoming_tasks(within_seconds)
    within_seconds = within_seconds or 3600
    local deadline = os.time() + within_seconds

    local tasks = self:get_tasks({
        enabled = true,
        status = XiYuanScheduler.STATUS.SCHEDULED,
    })

    local result = {}
    for _, task in ipairs(tasks) do
        if task.next_run_at > 0 and task.next_run_at <= deadline then
            table.insert(result, task)
        end
    end

    return result
end

--- 获取任务执行历史
-- @tparam string task_id 任务 ID
-- @tparam[opt] number limit 限制数量
-- @treturn table[] 历史记录
function XiYuanScheduler:get_task_history(task_id, limit)
    -- 简化实现，实际应该从存储中获取
    return {}
end

------------------------------------------------------------------------------
-- 配置
------------------------------------------------------------------------------

function XiYuanScheduler:set_option(key, value)
    self._options[key] = value
end

function XiYuanScheduler:get_option(key)
    return self._options[key]
end

------------------------------------------------------------------------------ @en Reset
-- 重置 @en Reset
------------------------------------------------------------------------------ @en Reset

function XiYuanScheduler:reset()
    self._tasks = {}
    self._stats = {
        total_scheduled = 0,
        total_completed = 0,
        total_failed = 0,
        last_check_at = 0,
    }
end

------------------------------------------------------------------------------ @en Serialize
-- 序列化 @en Serialize
------------------------------------------------------------------------------ @en Serialize

function XiYuanScheduler:serialize()
    local tasks = {}
    for _, task in pairs(self._tasks) do
        table.insert(tasks, task)
    end

    return {
        options = self._options,
        tasks = tasks,
        stats = self:get_stats(),
    }
end

------------------------------------------------------------------------------
-- 便捷函数
------------------------------------------------------------------------------

--- 创建定时提醒的便捷方法
-- @tparam string mail_id 邮件 ID
-- @tparam string message 提醒消息
-- @tparam number remind_at 提醒时间
-- @treturn string|nil 任务 ID
function XiYuanScheduler.remind(mail_id, message, remind_at)
    local scheduler = XiYuanScheduler.new()
    return scheduler:schedule_reminder({
        mail_id = mail_id,
        message = message,
        remind_at = remind_at,
    })
end

--- 创建定时发送的便捷方法
-- @tparam table mail 邮件内容 @en Schedule task
-- @tparam number send_at 发送时间
-- @treturn string|nil 任务 ID
function XiYuanScheduler.schedule(mail, send_at)
    local scheduler = XiYuanScheduler.new()
    return scheduler:schedule_send({
        to = mail.to,
        cc = mail.cc,
        subject = mail.subject,
        body = mail.body,
        attachments = mail.attachments,
        send_at = send_at,
    })
end

return XiYuanScheduler

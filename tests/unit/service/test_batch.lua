--[[
test_batch.lua - 批量操作与调度系统测试

汐源邮箱 - 潮汐之源，连接无限
]]

-- 设置 LUA_PATH
package.path = "./src/?.lua;./src/?/init.lua;" .. package.path

local Test = require("xiyan.test.XiYuanTest")
local XiYuanBatchOp = require("xiyan.service.XiYuanBatchOp")
local XiYuanScheduler = require("xiyan.service.XiYuanScheduler")
local XiYuanQueue = require("xiyan.service.XiYuanQueue")

--=========================================================================
-- XiYuanBatchOp 测试
--=========================================================================

Test:suite("XiYuanBatchOp", function()

    local batch

    Test:before_each(function()
        batch = XiYuanBatchOp.new()
    end)

    ------------------------------------------------------------------------------
    -- 邮件管理测试
    ------------------------------------------------------------------------------

    Test:test("add_mail adds single mail", function(env)
        local ok = batch:add_mail({id = "mail1", subject = "Test"})
        env.assert_true(ok)
        env.assert_eq(batch:count(), 1)
    end)

    Test:test("add_mails adds multiple mails", function(env)
        local count = batch:add_mails({
            {id = "mail1", subject = "Test 1"},
            {id = "mail2", subject = "Test 2"},
            {id = "mail3", subject = "Test 3"},
        })
        env.assert_eq(count, 3)
        env.assert_eq(batch:count(), 3)
    end)

    Test:test("add_mail rejects mail without id", function(env)
        local ok = batch:add_mail({subject = "No ID"})
        env.assert_false(ok)
    end)

    Test:test("clear_mails removes all mails", function(env)
        batch:add_mails({
            {id = "mail1"}, {id = "mail2"}, {id = "mail3"}
        })
        batch:clear_mails()
        env.assert_eq(batch:count(), 0)
    end)

    Test:test("get_mails returns all mails", function(env)
        batch:add_mails({
            {id = "mail1"}, {id = "mail2"}
        })
        local mails = batch:get_mails()
        env.assert_eq(#mails, 2)
    end)

    ------------------------------------------------------------------------------
    -- 选择操作测试
    ------------------------------------------------------------------------------

    Test:test("select_all selects all mails", function(env)
        batch:add_mails({
            {id = "mail1"}, {id = "mail2"}, {id = "mail3"}
        })
        batch:select_all()
        env.assert_eq(batch:count_selected(), 3)
    end)

    Test:test("select_none deselects all mails", function(env)
        batch:add_mails({
            {id = "mail1", selected = true},
            {id = "mail2", selected = true},
            {id = "mail3", selected = true}
        })
        batch:select_none()
        env.assert_eq(batch:count_selected(), 0)
    end)

    Test:test("select_invert inverts selection", function(env)
        batch:add_mails({
            {id = "mail1"}, {id = "mail2"}, {id = "mail3"}
        })
        batch._mails[1].selected = true
        batch:select_invert()
        env.assert_eq(batch:count_selected(), 2)
    end)

    Test:test("select_range selects range", function(env)
        batch:add_mails({
            {id = "mail1"}, {id = "mail2"}, {id = "mail3"}, {id = "mail4"}
        })
        batch:select_range(2, 3)
        env.assert_eq(batch:count_selected(), 2)
    end)

    Test:test("select_by_ids selects specified ids", function(env)
        batch:add_mails({
            {id = "mail1"}, {id = "mail2"}, {id = "mail3"}
        })
        batch:select_by_ids({"mail1", "mail3"})
        env.assert_eq(batch:count_selected(), 2)
    end)

    Test:test("select_by_condition filters mails", function(env)
        batch:add_mails({
            {id = "mail1", subject = "Hello"},
            {id = "mail2", subject = "World"},
            {id = "mail3", subject = "Hello World"}
        })
        batch:select_by_condition("subject", "Hello", "contains")
        env.assert_eq(batch:count_selected(), 2)
    end)

    ------------------------------------------------------------------------------
    -- 批量操作测试
    ------------------------------------------------------------------------------

    Test:test("mark_read marks selected as read", function(env)
        batch:add_mails({
            {id = "mail1", is_read = false},
            {id = "mail2", is_read = false},
        })
        batch:select_all()

        local result = batch:mark_read()
        env.assert_true(result.success >= 2)
    end)

    Test:test("mark_unread marks selected as unread", function(env)
        batch:add_mails({
            {id = "mail1", is_read = true},
            {id = "mail2", is_read = true},
        })
        batch:select_all()

        local result = batch:mark_unread()
        env.assert_true(result.success >= 2)
    end)

    Test:test("mark_flagged marks selected as flagged", function(env)
        batch:add_mails({
            {id = "mail1", flagged = false},
            {id = "mail2", flagged = false},
        })
        batch:select_all()

        local result = batch:mark_flagged()
        env.assert_true(result.success >= 2)
    end)

    Test:test("move_to moves selected to folder", function(env)
        batch:add_mails({
            {id = "mail1", folder = "INBOX"},
            {id = "mail2", folder = "INBOX"},
        })
        batch:select_all()

        local result = batch:move_to("Archive")
        env.assert_true(result.success >= 2)
    end)

    Test:test("add_label adds label to selected", function(env)
        batch:add_mails({
            {id = "mail1", labels = {}},
            {id = "mail2", labels = {}},
        })
        batch:select_all()

        local result = batch:add_label("important")
        env.assert_true(result.success >= 2)
    end)

    Test:test("delete marks selected as deleted", function(env)
        batch:add_mails({
            {id = "mail1"},
            {id = "mail2"},
        })
        batch:select_all()

        local result = batch:delete()
        env.assert_true(result.success >= 2)
    end)

    Test:test("archive moves selected to archive", function(env)
        batch:add_mails({
            {id = "mail1", folder = "INBOX"},
            {id = "mail2", folder = "INBOX"},
        })
        batch:select_all()

        local result = batch:archive()
        env.assert_true(result.success >= 2)
    end)

    ------------------------------------------------------------------------------
    -- 结果测试
    ------------------------------------------------------------------------------

    Test:test("execute with no selection returns zero success", function(env)
        batch:add_mails({
            {id = "mail1"},
        })
        -- 不选择任何邮件

        local result = batch:execute({type = XiYuanBatchOp.OP.MARK_READ})
        env.assert_eq(result.success, 0)
    end)

    Test:test("get_stats returns correct stats", function(env)
        batch:add_mails({
            {id = "mail1"},
            {id = "mail2"},
        })
        batch:select_all()
        batch:mark_read()

        local stats = batch:get_stats()
        env.assert_true(stats.total_mails >= 2)
        env.assert_true(stats.selected_mails >= 2)
    end)

    ------------------------------------------------------------------------------
    -- 撤销测试
    ------------------------------------------------------------------------------

    Test:test("undo reverts last operation", function(env)
        batch:add_mails({
            {id = "mail1", is_read = false},
        })
        batch:select_all()
        batch:mark_read()

        env.assert_true(batch:can_undo())
        local undo_result = batch:undo()
        env.assert_true(undo_result.success >= 0)
    end)

    Test:test("can_undo returns false when no history", function(env)
        batch:add_mails({
            {id = "mail1"},
        })
        batch:select_all()

        env.assert_false(batch:can_undo())
    end)

end)

--=========================================================================
-- XiYuanScheduler 测试
--=========================================================================

Test:suite("XiYuanScheduler", function()

    local scheduler

    Test:before_each(function()
        scheduler = XiYuanScheduler.new()
    end)

    ------------------------------------------------------------------------------
    -- 任务管理测试
    ------------------------------------------------------------------------------

    Test:test("create_task creates a task", function(env)
        local task_id = scheduler:create_task({
            name = "测试任务",
            task_type = "generic",
            schedule = {interval = 60},
        })

        env.assert_not_nil(task_id)
        local task = scheduler:get_task(task_id)
        env.assert_not_nil(task)
        env.assert_eq(task.name, "测试任务")
    end)

    Test:test("create_task rejects unknown task type", function(env)
        local task_id, err = scheduler:create_task({
            name = "测试",
            task_type = "unknown_type",
        })

        env.assert_nil(task_id)
        env.assert_not_nil(err)
    end)

    Test:test("get_task returns existing task", function(env)
        local task_id = scheduler:create_task({
            name = "测试",
            task_type = "send_mail",
            schedule = {interval = 60},
        })

        local task = scheduler:get_task(task_id)
        env.assert_not_nil(task)
        env.assert_eq(task.id, task_id)
    end)

    Test:test("get_task returns nil for non-existent", function(env)
        local task = scheduler:get_task("non_existent")
        env.assert_nil(task)
    end)

    Test:test("get_tasks returns all tasks", function(env)
        scheduler:create_task({
            name = "任务1",
            task_type = "send_mail",
            schedule = {interval = 60},
        })
        scheduler:create_task({
            name = "任务2",
            task_type = "reminder",
            schedule = {interval = 120},
        })

        local tasks = scheduler:get_tasks()
        env.assert_true(#tasks >= 2)
    end)

    Test:test("get_tasks filters by task_type", function(env)
        scheduler:create_task({
            name = "任务1",
            task_type = "send_mail",
            schedule = {interval = 60},
        })
        scheduler:create_task({
            name = "任务2",
            task_type = "reminder",
            schedule = {interval = 60},
        })

        local tasks = scheduler:get_tasks({task_type = "send_mail"})
        env.assert_true(#tasks >= 1)
    end)

    Test:test("update_task updates properties", function(env)
        local task_id = scheduler:create_task({
            name = "原始名称",
            task_type = "send_mail",
            schedule = {interval = 60},
        })

        local ok = scheduler:update_task(task_id, {name = "新名称"})
        env.assert_true(ok)

        local task = scheduler:get_task(task_id)
        env.assert_eq(task.name, "新名称")
    end)

    Test:test("delete_task removes task", function(env)
        local task_id = scheduler:create_task({
            name = "测试",
            task_type = "send_mail",
            schedule = {interval = 60},
        })

        local ok = scheduler:delete_task(task_id)
        env.assert_true(ok)

        local task = scheduler:get_task(task_id)
        env.assert_nil(task)
    end)

    ------------------------------------------------------------------------------
    -- 便捷方法测试
    ------------------------------------------------------------------------------

    Test:test("schedule_send creates send task", function(env)
        local task_id = scheduler:schedule_send({
            name = "发送测试",
            to = "test@example.com",
            subject = "Test",
            body = "Hello",
            send_at = os.time() + 3600,
        })

        env.assert_not_nil(task_id)
        local task = scheduler:get_task(task_id)
        env.assert_eq(task.task_type, "send_mail")
    end)

    Test:test("schedule_reminder creates reminder task", function(env)
        local task_id = scheduler:schedule_reminder({
            name = "提醒测试",
            mail_id = "mail123",
            message = "记得回复",
            remind_at = os.time() + 3600,
        })

        env.assert_not_nil(task_id)
        local task = scheduler:get_task(task_id)
        env.assert_eq(task.task_type, "reminder")
    end)

    Test:test("schedule_cleanup creates recurring cleanup task", function(env)
        local task_id = scheduler:schedule_cleanup({
            name = "清理任务",
            folder = "Trash",
            older_than_days = 30,
            unit = XiYuanScheduler.UNIT.WEEK,
            interval = 1,
        })

        env.assert_not_nil(task_id)
        local task = scheduler:get_task(task_id)
        env.assert_eq(task.type, XiYuanScheduler.TYPE.RECURRING)
    end)

    ------------------------------------------------------------------------------
    -- 暂停/恢复测试
    ------------------------------------------------------------------------------

    Test:test("pause_task pauses task", function(env)
        local task_id = scheduler:create_task({
            name = "测试",
            task_type = "send_mail",
            schedule = {interval = 60},
        })

        local ok = scheduler:pause_task(task_id)
        env.assert_true(ok)

        local task = scheduler:get_task(task_id)
        env.assert_eq(task.status, XiYuanScheduler.STATUS.PAUSED)
    end)

    Test:test("resume_task resumes task", function(env)
        local task_id = scheduler:create_task({
            name = "测试",
            task_type = "send_mail",
            schedule = {interval = 60},
        })

        scheduler:pause_task(task_id)
        local ok = scheduler:resume_task(task_id)
        env.assert_true(ok)

        local task = scheduler:get_task(task_id)
        env.assert_eq(task.status, XiYuanScheduler.STATUS.SCHEDULED)
    end)

    Test:test("cancel_task cancels task", function(env)
        local task_id = scheduler:create_task({
            name = "测试",
            task_type = "send_mail",
            schedule = {interval = 60},
        })

        local ok = scheduler:cancel_task(task_id)
        env.assert_true(ok)

        local task = scheduler:get_task(task_id)
        env.assert_eq(task.status, XiYuanScheduler.STATUS.CANCELLED)
        env.assert_false(task.enabled)
    end)

    ------------------------------------------------------------------------------
    -- 统计测试
    ------------------------------------------------------------------------------

    Test:test("get_stats returns correct stats", function(env)
        scheduler:create_task({
            name = "任务1",
            task_type = "send_mail",
            schedule = {interval = 60},
        })
        scheduler:create_task({
            name = "任务2",
            task_type = "reminder",
            schedule = {interval = 60},
        })

        local stats = scheduler:get_stats()
        env.assert_true(stats.total_tasks >= 2)
        env.assert_true(stats.enabled_tasks >= 2)
    end)

    ------------------------------------------------------------------------------
    -- 执行测试
    ------------------------------------------------------------------------------

    Test:test("run_task_now executes task immediately", function(env)
        local task_id = scheduler:create_task({
            name = "立即执行",
            task_type = "send_mail",
            schedule = {interval = 60},
        })

        local result = scheduler:run_task_now(task_id)
        env.assert_not_nil(result)
        env.assert_true(result.success)
    end)

    Test:test("check_and_execute runs due tasks", function(env)
        -- 创建一个立即执行的任务
        local task_id = scheduler:create_task({
            name = "立即",
            task_type = "send_mail",
            schedule = {execute_at = os.time() - 1}, -- 已过期
        })

        local results = scheduler:check_and_execute()
        env.assert_true(#results >= 1)
    end)

end)

--=========================================================================
-- XiYuanQueue 测试
--=========================================================================

Test:suite("XiYuanQueue", function()

    local queue

    Test:before_each(function()
        queue = XiYuanQueue.new()
    end)

    ------------------------------------------------------------------------------
    -- 项目管理测试
    ------------------------------------------------------------------------------

    Test:test("add creates queue item", function(env)
        local item_id = queue:add({
            to = "test@example.com",
            subject = "Test",
            body = "Hello",
        })

        env.assert_not_nil(item_id)
        local item = queue:get(item_id)
        env.assert_not_nil(item)
        env.assert_eq(item.mail.to, "test@example.com")
    end)

    Test:test("add to draft queue creates draft item", function(env)
        local item_id = queue:add({
            to = "test@example.com",
            subject = "Draft",
        }, XiYuanQueue.TYPE.DRAFT)

        env.assert_not_nil(item_id)
        local item = queue:get(item_id)
        env.assert_eq(item.status, XiYuanQueue.STATUS.DRAFT)
    end)

    Test:test("get returns existing item", function(env)
        local item_id = queue:add({
            to = "test@example.com",
            subject = "Test",
        })

        local item = queue:get(item_id)
        env.assert_not_nil(item)
        env.assert_eq(item.id, item_id)
    end)

    Test:test("get returns nil for non-existent", function(env)
        local item = queue:get("non_existent")
        env.assert_nil(item)
    end)

    Test:test("get_queue returns all items of type", function(env)
        queue:add({to = "a@test.com"}, XiYuanQueue.TYPE.OUTBOX)
        queue:add({to = "b@test.com"}, XiYuanQueue.TYPE.OUTBOX)
        queue:add({to = "c@test.com"}, XiYuanQueue.TYPE.DRAFT)

        local outbox = queue:get_queue(XiYuanQueue.TYPE.OUTBOX)
        env.assert_eq(#outbox, 2)
    end)

    Test:test("update modifies item", function(env)
        local item_id = queue:add({
            to = "test@example.com",
            subject = "Original",
        })

        local ok = queue:update(item_id, {
            mail = {subject = "Updated"},
        })
        env.assert_true(ok)

        local item = queue:get(item_id)
        env.assert_eq(item.mail.subject, "Updated")
    end)

    Test:test("remove deletes item", function(env)
        local item_id = queue:add({
            to = "test@example.com",
        })

        local ok = queue:remove(item_id)
        env.assert_true(ok)

        local item = queue:get(item_id)
        env.assert_nil(item)
    end)

    ------------------------------------------------------------------------------
    -- 发送测试
    ------------------------------------------------------------------------------

    Test:test("send with no sender returns error", function(env)
        local item_id = queue:add({
            to = "test@example.com",
        })

        local result = queue:send(item_id)
        env.assert_false(result.success)
        env.assert_not_nil(result.error)
    end)

    Test:test("send with sender succeeds", function(env)
        queue:set_sender(function(mail)
            return {message_id = "msg_123"}
        end)

        local item_id = queue:add({
            to = "test@example.com",
            subject = "Test",
        })

        local result = queue:send(item_id)
        env.assert_true(result.success)
        env.assert_eq(result.message_id, "msg_123")
    end)

    Test:test("cancel prevents sending", function(env)
        queue:set_sender(function(mail)
            return {message_id = "msg_123"}
        end)

        local item_id = queue:add({
            to = "test@example.com",
        })

        queue:cancel(item_id)
        local result = queue:send(item_id)
        env.assert_false(result.success)
    end)

    ------------------------------------------------------------------------------
    -- 草稿测试
    ------------------------------------------------------------------------------

    Test:test("save_draft creates draft", function(env)
        local item_id = queue:save_draft({
            to = "test@example.com",
            subject = "Draft Subject",
        })

        env.assert_not_nil(item_id)
        local item = queue:get(item_id)
        env.assert_eq(item.status, XiYuanQueue.STATUS.DRAFT)
        env.assert_eq(item.queue_type, XiYuanQueue.TYPE.DRAFT)
    end)

    Test:test("update_draft modifies draft", function(env)
        local item_id = queue:save_draft({
            to = "test@example.com",
            subject = "Original",
        })

        local ok = queue:update_draft(item_id, {subject = "Updated"})
        env.assert_true(ok)

        local item = queue:get(item_id)
        env.assert_eq(item.mail.subject, "Updated")
    end)

    ------------------------------------------------------------------------------
    -- 定时发送测试
    ------------------------------------------------------------------------------

    Test:test("schedule_send creates scheduled item", function(env)
        local future_time = os.time() + 3600
        local item_id = queue:schedule_send({
            to = "test@example.com",
            subject = "Scheduled",
        }, future_time)

        env.assert_not_nil(item_id)
        local item = queue:get(item_id)
        env.assert_eq(item.queue_type, XiYuanQueue.TYPE.SCHEDULED)
        env.assert_true(item.scheduled_at > os.time())
    end)

    ------------------------------------------------------------------------------
    -- 批量处理测试
    ------------------------------------------------------------------------------

    Test:test("process_pending processes queued items", function(env)
        queue:set_sender(function(mail)
            return {message_id = "msg_" .. os.time()}
        end)

        queue:add({to = "a@test.com"}, XiYuanQueue.TYPE.OUTBOX)
        queue:add({to = "b@test.com"}, XiYuanQueue.TYPE.OUTBOX)

        local result = queue:process_pending()
        env.assert_true(result.succeeded >= 2)
    end)

    ------------------------------------------------------------------------------
    -- 统计测试
    ------------------------------------------------------------------------------

    Test:test("get_stats returns correct stats", function(env)
        queue:add({to = "a@test.com"}, XiYuanQueue.TYPE.OUTBOX)
        queue:add({to = "b@test.com"}, XiYuanQueue.TYPE.DRAFT)

        local stats = queue:get_stats()
        env.assert_true(stats.queues.outbox.total >= 1)
        env.assert_true(stats.queues.draft.total >= 1)
    end)

    Test:test("size returns queue size", function(env)
        queue:add({to = "a@test.com"}, XiYuanQueue.TYPE.OUTBOX)
        queue:add({to = "b@test.com"}, XiYuanQueue.TYPE.OUTBOX)

        env.assert_eq(queue:size(XiYuanQueue.TYPE.OUTBOX), 2)
        env.assert_eq(queue:size(XiYuanQueue.TYPE.DRAFT), 0)
    end)

    Test:test("is_empty checks queue status", function(env)
        queue:add({to = "a@test.com"}, XiYuanQueue.TYPE.OUTBOX)

        env.assert_false(queue:is_empty(XiYuanQueue.TYPE.OUTBOX))
        env.assert_true(queue:is_empty(XiYuanQueue.TYPE.DRAFT))
    end)

end)

-- 运行测试
Test:run()

return Test

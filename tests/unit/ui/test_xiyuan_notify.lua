--[[
    test_xiyuan_notify.lua - XiYuanNotify 测试
    XiYuan Mailbox V3.3.0
]]

-- 测试桩
local TestRunner = {}
TestRunner.__index = TestRunner

function TestRunner.new()
    local self = setmetatable({}, TestRunner)
    self.tests = {}
    self.passed = 0
    self.failed = 0
    self.skipped = 0
    return self
end

function TestRunner:test(name, fn)
    table.insert(self.tests, {name = name, fn = fn})
end

function TestRunner:skip(name, fn)
    table.insert(self.tests, {name = name, fn = fn, skip = true})
end

function TestRunner:run()
    print("\n========================================")
    print("   XiYuanNotify 测试")
    print("========================================\n")

    for _, test in ipairs(self.tests) do
        if test.skip then
            self.skipped = self.skipped + 1
            print("  [SKIP] " .. test.name)
        else
            local success, err = pcall(test.fn)
            if success then
                self.passed = self.passed + 1
                print("  [PASS] " .. test.name)
            else
                self.failed = self.failed + 1
                print("  [FAIL] " .. test.name)
                print("         错误: " .. tostring(err))
            end
        end
    end

    print("\n----------------------------------------")
    print(string.format("  通过: %d/%d", self.passed, self.passed + self.failed + self.skipped))
    print(string.format("  失败: %d/%d", self.failed, self.passed + self.failed + self.skipped))
    print(string.format("  跳过: %d/%d", self.skipped, self.passed + self.failed + self.skipped))
    print("----------------------------------------\n")

    return self.failed == 0
end

local function assert_equal(actual, expected, msg)
    if actual ~= expected then
        error((msg or "断言失败") .. ": 期望 " .. tostring(expected) .. "，实际 " .. tostring(actual))
    end
end

local function assert_true(value, msg)
    if not value then
        error(msg or "期望 true，实际 " .. tostring(value))
    end
end

local function assert_not_nil(value, msg)
    if value == nil then
        error(msg or "期望非 nil，实际为 nil")
    end
end

-- 加载模块
local src_path = os.getenv("XIYUAN_SRC_PATH") or "/workspace/projects/XiYuanMailbox/src"
package.path = package.path .. ";" .. src_path .. "/?.lua;" .. src_path .. "/xiyan/?.lua;" .. src_path .. "/xiyan/ui/?.lua"

local M = require("xiyan.ui.notify.XiYuanNotify")

-- 创建通知实例的工厂函数
local function new_notify(options)
    return M.new(options)
end

local runner = TestRunner.new()

--[[
    基础测试
]]

runner:test("XiYuanNotify - 创建实例", function()
    local notify = new_notify()
    assert_true(notify ~= nil, "实例不应为空")
end)

runner:test("XiYuanNotify - 发送基本通知", function()
    local notify = new_notify()
    local id = notify:notify({
        type = M.TYPE.INFO,
        title = "测试",
        body = "测试内容",
    })
    assert_true(id ~= nil, "应返回通知ID")
    assert_equal(notify:get_unread_count(), 1, "未读数应为1")
end)

runner:test("XiYuanNotify - 获取通知", function()
    local notify = new_notify()
    local id = notify:notify({
        type = M.TYPE.INFO,
        title = "测试",
        body = "测试内容",
    })
    local notif = notify:get_notification(id)
    assert_not_nil(notif, "应能获取通知")
    assert_equal(notif.title, "测试", "标题应匹配")
end)

runner:test("XiYuanNotify - 标记已读", function()
    local notify = new_notify()
    local id = notify:notify({
        type = M.TYPE.INFO,
        title = "测试",
        body = "测试内容",
    })
    notify:mark_read(id)
    assert_equal(notify:get_unread_count(), 0, "未读数应为0")
end)

runner:test("XiYuanNotify - 忽略通知", function()
    local notify = new_notify()
    local id = notify:notify({
        type = M.TYPE.INFO,
        title = "测试",
        body = "测试内容",
    })
    notify:dismiss(id)
    assert_equal(notify:get_unread_count(), 0, "未读数应为0")
end)

runner:test("XiYuanNotify - 清空通知", function()
    local notify = new_notify()
    notify:notify({type = M.TYPE.INFO, title = "1", body = ""})
    notify:notify({type = M.TYPE.INFO, title = "2", body = ""})
    notify:clear_all()
    assert_equal(notify:get_unread_count(), 0, "未读数应为0")
end)

--[[
    邮件通知测试
]]

runner:test("XiYuanNotify - 新邮件通知", function()
    local notify = new_notify()
    local id = notify:notify_new_mail({
        from = "test@example.com",
        from_name = "测试用户",
        subject = "测试主题",
        uid = "123",
        thread_id = "456",
    })
    assert_true(id ~= nil, "应返回通知ID")
end)

runner:test("XiYuanNotify - 紧急邮件通知", function()
    local notify = new_notify()
    local id = notify:notify_new_mail({
        from = "boss@company.com",
        subject = "紧急任务",
        uid = "urgent_1",
        flags = {urgent = true},
    })
    local notif = notify:get_notification(id)
    assert_equal(notif.type, M.TYPE.NEW_MAIL, "类型应匹配")
end)

runner:test("XiYuanNotify - 快捷方法 - notify_success", function()
    local notify = new_notify()
    local id = notify:notify_success("操作成功")
    assert_true(id ~= nil, "应返回通知ID")
end)

runner:test("XiYuanNotify - 快捷方法 - notify_error", function()
    local notify = new_notify()
    local id = notify:notify_error("操作失败")
    assert_true(id ~= nil, "应返回通知ID")
end)

runner:test("XiYuanNotify - 快捷方法 - notify_sync_complete", function()
    local notify = new_notify()
    local id = notify:notify_sync_complete(25)
    assert_true(id ~= nil, "应返回通知ID")
end)

runner:test("XiYuanNotify - 快捷方法 - notify_quota_warning", function()
    local notify = new_notify()
    local id = notify:notify_quota_warning(8500000000, 10000000000)
    assert_true(id ~= nil, "应返回通知ID")
end)

--[[
    模板测试
]]

runner:test("XiYuanNotify - 从模板创建", function()
    local data = M.from_template(
        "new_mail",
        {sender = "test@example.com", subject = "测试主题"}
    )
    assert_true(data ~= nil, "应返回模板数据")
end)

--[[
    联系人测试
]]

runner:test("XiYuanNotify - 添加联系人", function()
    local notify = new_notify()
    notify:add_contact({email = "new@example.com", name = "新朋友"})
    assert_true(notify:is_contact("new@example.com"), "应识别新添加的联系人")
    assert_true(not notify:is_contact("unknown@example.com"), "应识别未知联系人")
end)

--[[
    免打扰测试
]]

runner:test("XiYuanNotify - 设置免打扰 - 睡眠模式", function()
    local notify = new_notify()
    notify:set_dnd(M.DND_PRESET.SLEEP)
    local config = notify:get_config()
    assert_true(config.config.quiet_hours_enabled, "免打扰应启用")
    assert_equal(config.config.quiet_hours_start, 22, "开始时间应为22")
    assert_equal(config.config.quiet_hours_end, 8, "结束时间应为8")
end)

runner:test("XiYuanNotify - 设置免打扰 - 关闭", function()
    local notify = new_notify()
    notify:set_dnd(M.DND_PRESET.OFF)
    local config = notify:get_config()
    assert_true(not config.config.quiet_hours_enabled, "免打扰应关闭")
end)

runner:test("XiYuanNotify - 设置免打扰 - 自定义", function()
    local notify = new_notify()
    notify:set_dnd(M.DND_PRESET.CUSTOM, 14, 18)
    local config = notify:get_config()
    assert_equal(config.config.quiet_hours_start, 14, "开始时间应为14")
    assert_equal(config.config.quiet_hours_end, 18, "结束时间应为18")
end)

--[[
    聚合测试
]]

runner:test("XiYuanNotify - 聚合通知", function()
    local notify = new_notify()
    notify:flush_aggregations()

    -- 发送多个通知
    notify:notify({
        type = M.TYPE.NEW_MAIL,
        title = "邮件1",
        body = "来自 sender 的邮件",
        metadata = {sender_email = "sender@example.com"},
    })

    notify:notify({
        type = M.TYPE.NEW_MAIL,
        title = "邮件2",
        body = "来自 sender 的邮件",
        metadata = {sender_email = "sender@example.com"},
    })

    -- 获取通知列表
    local list = notify:get_notifications()
    assert_true(#list >= 1, "应有通知")
end)

--[[
    渠道测试
]]

runner:test("XiYuanNotify - 启用/禁用渠道", function()
    local notify = new_notify()
    notify:disable_channel(M.CHANNEL.DESKTOP)
    local status = notify:get_channel_status(M.CHANNEL.DESKTOP)
    assert_not_nil(status, "应有渠道状态")
    assert_true(not status.enabled, "渠道应已禁用")
end)

runner:test("XiYuanNotify - 列出渠道", function()
    local notify = new_notify()
    local channels = notify:list_channels()
    assert_true(#channels > 0, "应有渠道列表")
end)

--[[
    统计测试
]]

runner:test("XiYuanNotify - 获取统计", function()
    local notify = new_notify()
    notify:notify({type = M.TYPE.INFO, title = "测试", body = ""})
    local stats = notify:get_stats()
    assert_true(stats.total_received >= 1, "应有接收统计")
    assert_true(stats.unread_count >= 0, "应有未读统计")
end)

--[[
    配置测试
]]

runner:test("XiYuanNotify - 更新配置", function()
    local notify = new_notify()
    notify:update_config({
        config = {
            max_notifications = 100,
        }
    })
    local config = notify:get_config()
    assert_equal(config.config.max_notifications, 100, "配置应更新")
end)

runner:test("XiYuanNotify - 启用/禁用通知", function()
    local notify = new_notify()
    notify:set_enabled(false)
    local id = notify:notify({type = M.TYPE.INFO, title = "测试", body = ""})
    assert_true(id == nil, "禁用后应不发送通知")
    notify:set_enabled(true)
end)

--[[
    事件测试
]]

runner:test("XiYuanNotify - 事件回调", function()
    local notify = new_notify()
    local called = false
    notify:on("notification_sent", function(n)
        called = true
    end)
    notify:notify({type = M.TYPE.INFO, title = "测试", body = ""})
    assert_true(called, "回调应被调用")
end)

--[[
    列表测试
]]

runner:test("XiYuanNotify - 按类型筛选", function()
    local notify = new_notify()
    notify:clear_all()
    -- 禁用聚合，避免通知被合并
    notify:update_config({
        aggregation = {
            enabled = false,
        }
    })
    notify:notify({type = M.TYPE.INFO, title = "info", body = ""})
    notify:notify_error("error")

    local info_list = notify:get_notifications({type = M.TYPE.INFO})
    local error_list = notify:get_notifications({type = M.TYPE.ERROR})

    assert_true(#info_list >= 1, "应有 info 类型通知")
    assert_true(#error_list >= 1, "应有 error 类型通知")
end)

runner:test("XiYuanNotify - 标记全部已读", function()
    local notify = new_notify()
    notify:clear_all()
    notify:notify({type = M.TYPE.INFO, title = "1", body = ""})
    notify:notify({type = M.TYPE.INFO, title = "2", body = ""})
    notify:mark_all_read()
    assert_equal(notify:get_unread_count(), 0, "未读数应为0")
end)

--[[
    桌面后端测试
]]

runner:test("XiYuanNotify - 获取桌面后端", function()
    local notify = new_notify()
    local backend = notify:get_desktop_backend()
    assert_true(backend.backend ~= nil, "应有后端信息")
end)

--[[
    运行状态测试
]]

runner:test("XiYuanNotify - 启动/停止", function()
    local notify = new_notify()
    notify:start()
    assert_true(notify:is_running(), "应处于运行状态")
    notify:stop()
    assert_true(not notify:is_running(), "应处于停止状态")
end)

--[[
    常量测试
]]

runner:test("XiYuanNotify - 类型常量", function()
    assert_true(M.TYPE.INFO ~= nil, "TYPE.INFO 应存在")
    assert_true(M.TYPE.NEW_MAIL ~= nil, "TYPE.NEW_MAIL 应存在")
    assert_true(M.TYPE.ERROR ~= nil, "TYPE.ERROR 应存在")
end)

runner:test("XiYuanNotify - 优先级常量", function()
    assert_true(M.PRIORITY.LOW ~= nil, "PRIORITY.LOW 应存在")
    assert_true(M.PRIORITY.NORMAL ~= nil, "PRIORITY.NORMAL 应存在")
    assert_true(M.PRIORITY.HIGH ~= nil, "PRIORITY.HIGH 应存在")
    assert_true(M.PRIORITY.URGENT ~= nil, "PRIORITY.URGENT 应存在")
end)

runner:test("XiYuanNotify - 渠道常量", function()
    assert_true(M.CHANNEL.DESKTOP ~= nil, "CHANNEL.DESKTOP 应存在")
    assert_true(M.CHANNEL.SOUND ~= nil, "CHANNEL.SOUND 应存在")
end)

runner:test("XiYuanNotify - 后端常量", function()
    assert_true(M.BACKEND.TERMINAL ~= nil, "BACKEND.TERMINAL 应存在")
end)

-- 运行测试
local success = runner:run()
os.exit(success and 0 or 1)

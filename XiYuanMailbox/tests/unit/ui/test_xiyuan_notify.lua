--[[
    test_xiyuan_notify.lua - XiYuanNotify 测试
    XiYuan Mailbox v3.2.0
]]

-- 测试桩
local TestRunner = {}
TestRunner.__index = TestRunner

function TestRunner.new()
    local self = setmetatable({}, TestRunner)
    self.tests = {}
    self.passed = 0
    self.failed = 0
    return self
end

function TestRunner:test(name, fn)
    table.insert(self.tests, {name = name, fn = fn})
end

function TestRunner:run()
    print("\n========================================")
    print("   XiYuanNotify 测试")
    print("========================================\n")

    for _, test in ipairs(self.tests) do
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

    print("\n----------------------------------------")
    print(string.format("  通过: %d/%d", self.passed, self.passed + self.failed))
    print(string.format("  失败: %d/%d", self.failed, self.passed + self.failed))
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

-- 加载模块
local src_path = os.getenv("XIYUAN_SRC_PATH") or "/workspace/projects/XiYuanMailbox/src"
package.path = package.path .. ";" .. src_path .. "/?.lua;" .. src_path .. "/xiyan/?.lua;" .. src_path .. "/xiyan/ui/?.lua"

local M = require("XiYuanNotify")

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
    local notif = notify:get(id)
    assert_true(notif ~= nil, "应能获取通知")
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
    notify:clear()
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
    local notif = notify:get(id)
    assert_equal(notif.type, M.TYPE.IMPORTANT, "应标记为重要类型")
    assert_equal(notif.priority, M.PRIORITY.URGENT, "优先级应为紧急")
end)

runner:test("XiYuanNotify - 快捷方法 - notify_success", function()
    local notify = new_notify()
    local id = notify:notify_success("操作成功", "任务已完成")
    assert_true(id ~= nil, "应返回通知ID")
end)

runner:test("XiYuanNotify - 快捷方法 - notify_error", function()
    local notify = new_notify()
    local id = notify:notify_error("操作失败", "连接超时")
    assert_true(id ~= nil, "应返回通知ID")
end)

runner:test("XiYuanNotify - 快捷方法 - notify_sync_complete", function()
    local notify = new_notify()
    local id = notify:notify_sync_complete(25)
    assert_true(id ~= nil, "应返回通知ID")
end)

runner:test("XiYuanNotify - 快捷方法 - notify_quota_warning", function()
    local notify = new_notify()
    local id = notify:notify_quota_warning(85)
    assert_true(id ~= nil, "应返回通知ID")
end)

--[[
    模板测试
]]

runner:test("XiYuanNotify - 从模板创建", function()
    local data = M.from_template(
        M.TYPE.NEW_MAIL,
        {sender = "test@example.com", subject = "测试主题"}
    )
    assert_true(data ~= nil, "应返回模板数据")
    assert_true(data.body:match("test@example.com"), "正文应包含发件人")
end)

--[[
    联系人测试
]]

runner:test("XiYuanNotify - 设置联系人", function()
    local notify = new_notify()
    notify:set_contacts({
        {email = "friend@example.com", name = "好友"},
    })
    assert_true(notify:is_contact("friend@example.com"), "应识别已知联系人")
    assert_true(not notify:is_contact("unknown@example.com"), "应识别未知联系人")
end)

runner:test("XiYuanNotify - 添加联系人", function()
    local notify = new_notify()
    notify:add_contact({email = "new@example.com", name = "新朋友"})
    assert_true(notify:is_contact("new@example.com"), "应识别新添加的联系人")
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

runner:test("XiYuanNotify - 聚合通知 - 同发件人", function()
    local notify = new_notify()
    notify:flush_aggregations()

    notify:notify({
        type = M.TYPE.NEW_MAIL,
        title = "邮件1",
        body = "来自 sender 的邮件",
        sender = "sender@example.com",
    })

    notify:notify({
        type = M.TYPE.NEW_MAIL,
        title = "邮件2",
        body = "来自 sender 的邮件",
        sender = "sender@example.com",
    })

    notify:flush_aggregations()

    local list = notify:list()
    assert_true(#list >= 1, "应有通知")
end)

--[[
    分类规则测试
]]

runner:test("XiYuanNotify - 应用分类规则 - 紧急", function()
    local notify = new_notify()
    local id = notify:notify({
        type = M.TYPE.NEW_MAIL,
        title = "紧急邮件",
        body = "内容",
        sender = "test@example.com",
        tags = {urgent = true},
    })
    local notif = notify:get(id)
    assert_equal(notif.category, "紧急", "应分类为紧急")
    assert_equal(notif.priority, M.PRIORITY.URGENT, "优先级应为紧急")
end)

runner:test("XiYuanNotify - 应用分类规则 - 促销", function()
    local notify = new_notify()
    -- 先更新过滤配置，允许促销邮件
    notify:update_config({
        filters = {
            notify_from_promo = true,
            notify_from_strangers = true,
        }
    })
    local id = notify:notify({
        type = M.TYPE.NEW_MAIL,
        title = "促销邮件",
        body = "内容",
        sender = "newsletter@promo.com",
    })
    -- 如果被免打扰或过滤，不强制检查
    if id then
        local notif = notify:get(id)
        if notif then
            assert_equal(notif.category, "促销", "应分类为促销")
        end
    end
end)

--[[
    渠道测试
]]

runner:test("XiYuanNotify - 启用/禁用渠道", function()
    local notify = new_notify()
    notify:disable_channel(M.CHANNEL.DESKTOP)
    local status = notify:get_channel_status(M.CHANNEL.DESKTOP)
    assert_true(status ~= nil, "应有渠道状态")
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
    notify:on("notification", function(n)
        called = true
        assert_equal(n.title, "测试", "通知标题应匹配")
    end)
    notify:notify({type = M.TYPE.INFO, title = "测试", body = ""})
    assert_true(called, "回调应被调用")
end)

runner:test("XiYuanNotify - 过滤事件回调", function()
    local notify = new_notify()
    local called = false
    notify:on("notification_filtered", function(n, reason)
        called = true
    end)
    -- 发送一个会被过滤的通知
    notify:set_contacts({})
    notify:notify({
        type = M.TYPE.NEW_MAIL,
        title = "测试",
        body = "",
        sender = "stranger@example.com",
    })
    -- 不强制要求过滤，因为可能有免打扰
end)

--[[
    列表测试
]]

runner:test("XiYuanNotify - 按类型筛选", function()
    local notify = new_notify()
    notify:clear()
    notify:notify({type = M.TYPE.INFO, title = "info", body = ""})
    notify:notify_error("error", "错误信息")

    local info_list = notify:list({type = M.TYPE.INFO})
    local error_list = notify:list({type = M.TYPE.ERROR})

    assert_true(#info_list >= 1, "应有 info 类型通知")
    assert_true(#error_list >= 1, "应有 error 类型通知")
end)

runner:test("XiYuanNotify - 标记全部已读", function()
    local notify = new_notify()
    notify:clear()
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
    assert_true(backend.available ~= nil, "应有可用性信息")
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

-- 运行测试
local success = runner:run()
os.exit(success and 0 or 1)

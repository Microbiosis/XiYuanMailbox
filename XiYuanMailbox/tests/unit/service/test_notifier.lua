--[[
    test_notifier.lua - 通知系统测试
    XiYuan Mailbox v3.2.0
]]

-- 测试桩：简单的测试框架
local TestRunner = {}
TestRunner.__index = TestRunner

function TestRunner.new()
    local self = setmetatable({}, TestRunner)
    self.tests = {}
    self.passed = 0
    self.failed = 0
    self.current = nil
    return self
end

function TestRunner:test(name, fn)
    table.insert(self.tests, {name = name, fn = fn})
end

function TestRunner:run()
    print("\n========================================")
    print("   XiYuan Mailbox 通知系统测试")
    print("========================================\n")

    for _, test in ipairs(self.tests) do
        self.current = test.name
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

-- 断言辅助函数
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

local function assert_table_equal(actual, expected, msg)
    for k, v in pairs(expected) do
        if actual[k] ~= v then
            error((msg or "表断言失败") .. ": 键 '" .. tostring(k) .. "' 期望 " .. tostring(v) .. "，实际 " .. tostring(actual[k]))
        end
    end
end

local function assert_array_equal(actual, expected, msg)
    if #actual ~= #expected then
        error((msg or "数组长度断言失败") .. ": 期望 " .. #expected .. "，实际 " .. #actual)
    end
    for i, v in ipairs(expected) do
        if actual[i] ~= v then
            error((msg or "数组断言失败") .. ": 索引 " .. i .. " 期望 " .. tostring(v) .. "，实际 " .. tostring(actual[i]))
        end
    end
end

-- 加载模块
local src_path = os.getenv("XIYUAN_SRC_PATH") or "/workspace/projects/XiYuanMailbox/src"
package.path = package.path .. ";" .. src_path .. "/?.lua;" .. src_path .. "/xiyan/?.lua;" .. src_path .. "/xiyan/service/?.lua"

local XiYuanNotification = require("XiYuanNotification")
local XiYuanNotifier = require("XiYuanNotifier")
local XiYuanDesktopNotify = require("XiYuanDesktopNotify")

-- 创建测试运行器
local runner = TestRunner.new()

--[[
    XiYuanNotification 测试
]]

runner:test("XiYuanNotification - 创建基础通知", function()
    local notification = XiYuanNotification.new({
        type = XiYuanNotification.TYPE.NEW_MAIL,
        title = "测试通知",
        body = "这是一条测试通知"
    })

    assert_true(notification ~= nil, "通知对象不应为空")
    assert_equal(notification.type, XiYuanNotification.TYPE.NEW_MAIL)
    assert_equal(notification.title, "测试通知")
    assert_equal(notification.body, "这是一条测试通知")
    assert_equal(notification.status, XiYuanNotification.STATUS.PENDING)
end)

runner:test("XiYuanNotification - 生成唯一ID", function()
    local id1 = XiYuanNotification.generate_id()
    local id2 = XiYuanNotification.generate_id()

    assert_true(id1 ~= id2, "每次生成的ID应该不同")
    assert_true(id1:match("^notif_"), "ID应该以 'notif_' 开头")
end)

runner:test("XiYuanNotification - 从模板创建", function()
    local notification = XiYuanNotification.from_template(
        XiYuanNotification.TYPE.NEW_MAIL,
        {sender = "test@example.com", subject = "测试主题"}
    )

    assert_true(notification ~= nil, "通知不应为空")
    assert_equal(notification.type, XiYuanNotification.TYPE.NEW_MAIL)
    assert_true(notification.title ~= nil, "标题不应为空")
    assert_true(notification.body:match("test@example.com"), "正文应包含发件人")
    assert_true(notification.body:match("测试主题"), "正文应包含主题")
end)

runner:test("XiYuanNotification - 创建新邮件通知", function()
    local mail = {
        id = "mail_123",
        thread_id = "thread_456",
        from = "sender@example.com",
        subject = "测试邮件",
        snippet = "这是邮件摘要"
    }

    local notification = XiYuanNotification.new_mail(mail)

    assert_equal(notification.type, XiYuanNotification.TYPE.NEW_MAIL)
    assert_equal(notification.mail_id, "mail_123")
    assert_equal(notification.thread_id, "thread_456")
    assert_equal(notification.sender, "sender@example.com")
    assert_equal(notification.subject, "测试邮件")
end)

runner:test("XiYuanNotification - 紧急邮件通知", function()
    local mail = {
        id = "urgent_123",
        from = "boss@company.com",
        subject = "紧急任务",
        flags = {urgent = true}
    }

    local notification = XiYuanNotification.new_mail(mail)

    assert_equal(notification.type, XiYuanNotification.TYPE.IMPORTANT, "紧急邮件应标记为重要类型")
    assert_equal(notification.priority, XiYuanNotification.PRIORITY.URGENT)
end)

runner:test("XiYuanNotification - 标记为重要", function()
    local mail = {
        id = "flagged_123",
        from = "friend@example.com",
        subject = "星标邮件",
        flags = {flagged = true}
    }

    local notification = XiYuanNotification.new_mail(mail)

    assert_equal(notification.priority, XiYuanNotification.PRIORITY.HIGH)
end)

runner:test("XiYuanNotification - 免打扰预设 - 睡眠模式", function()
    local dnd = XiYuanNotification.set_dnd_preset(XiYuanNotification.DND_PRESET.SLEEP)

    assert_equal(dnd.preset, XiYuanNotification.DND_PRESET.SLEEP)
    assert_equal(dnd.start_hour, 22)
    assert_equal(dnd.end_hour, 8)
    assert_true(dnd.allow_urgent, "睡眠模式应允许紧急通知")
end)

runner:test("XiYuanNotification - 免打扰预设 - 自定义", function()
    local dnd = XiYuanNotification.set_dnd_preset(
        XiYuanNotification.DND_PRESET.CUSTOM,
        14,
        16
    )

    assert_equal(dnd.preset, XiYuanNotification.DND_PRESET.CUSTOM)
    assert_equal(dnd.start_hour, 14)
    assert_equal(dnd.end_hour, 16)
    assert_true(not dnd.allow_urgent, "自定义模式默认不允许紧急通知")
end)

runner:test("XiYuanNotification - 免打扰检查 - 同天", function()
    local dnd = {
        preset = XiYuanNotification.DND_PRESET.CUSTOM,
        start_hour = 9,
        end_hour = 17,
        allow_urgent = false
    }

    -- 注意：此测试依赖当前时间，实际结果可能不同
    local result = XiYuanNotification.is_in_dnd(dnd)
    assert_true(type(result) == "boolean", "应返回布尔值")
end)

runner:test("XiYuanNotification - 应用分类规则 - 紧急", function()
    local notification = XiYuanNotification.new({
        type = XiYuanNotification.TYPE.NEW_MAIL,
        sender = "test@example.com",
        tags = {urgent = true}
    })

    local result = XiYuanNotification.apply_category_rules(notification)

    assert_equal(result.category, "紧急")
    assert_equal(result.priority, XiYuanNotification.PRIORITY.URGENT)
end)

runner:test("XiYuanNotification - 应用分类规则 - 促销", function()
    local notification = XiYuanNotification.new({
        type = XiYuanNotification.TYPE.NEW_MAIL,
        sender = "newsletter@promo.com",
        tags = {}
    })

    local result = XiYuanNotification.apply_category_rules(notification)

    assert_equal(result.category, "促销")
end)

runner:test("XiYuanNotification - 序列化/反序列化", function()
    local original = XiYuanNotification.new({
        type = XiYuanNotification.TYPE.NEW_MAIL,
        title = "测试",
        body = "测试内容",
        sender = "test@example.com"
    })
    original:mark_shown()

    local data = original:serialize()
    local restored = XiYuanNotification.deserialize(data)

    assert_equal(restored.id, original.id)
    assert_equal(restored.type, original.type)
    assert_equal(restored.title, original.title)
    assert_equal(restored.body, original.body)
    assert_equal(restored.status, XiYuanNotification.STATUS.SHOWN)
end)

runner:test("XiYuanNotification - 获取摘要", function()
    local notification = XiYuanNotification.new({
        type = XiYuanNotification.TYPE.NEW_MAIL,
        title = "测试摘要",
        body = "摘要内容",
        sender = "test@example.com",
        group_count = 5
    })

    local summary = notification:get_summary()

    assert_equal(summary.id, notification.id)
    assert_equal(summary.title, "测试摘要")
    assert_equal(summary.group_count, 5)
    assert_true(summary.body ~= nil)
end)

--[[
    XiYuanNotifier 测试
]]

runner:test("XiYuanNotifier - 创建实例", function()
    local notifier = XiYuanNotifier.new()

    assert_true(notifier ~= nil, "notifier不应为空")
    assert_true(notifier:is_running() == false, "初始状态应未启动")
end)

runner:test("XiYuanNotifier - 启动/停止", function()
    local notifier = XiYuanNotifier.new()

    notifier:start()
    assert_true(notifier:is_running(), "启动后应处于运行状态")

    notifier:stop()
    assert_true(notifier:is_running() == false, "停止后应处于停止状态")
end)

runner:test("XiYuanNotifier - 发送通知", function()
    local notifier = XiYuanNotifier.new()
    notifier:start()

    local notification = XiYuanNotification.new({
        type = XiYuanNotification.TYPE.NEW_MAIL,
        title = "新邮件",
        body = "测试邮件"
    })

    local success, result = notifier:notify(notification)

    assert_true(success, "通知应发送成功")
end)

runner:test("XiYuanNotifier - 禁用通知", function()
    local notifier = XiYuanNotifier.new()
    notifier:start()
    notifier:set_enabled(false)

    local notification = XiYuanNotification.new({
        type = XiYuanNotification.TYPE.NEW_MAIL,
        title = "测试",
        body = "测试"
    })

    local success, reason = notifier:notify(notification)

    assert_true(not success, "禁用后通知应失败")
    assert_true(reason:match("disabled"), "应返回禁用原因")
end)

runner:test("XiYuanNotifier - 设置联系人", function()
    local notifier = XiYuanNotifier.new()

    notifier:set_contacts({
        {email = "friend@example.com", name = "好友"},
        {email = "colleague@company.com", name = "同事"}
    })

    assert_true(notifier:is_contact("friend@example.com"), "应识别已知联系人")
    assert_true(notifier:is_contact("colleague@company.com"), "应识别已知联系人")
    assert_true(notifier:is_contact("unknown@example.com") == false, "应识别未知联系人")
end)

runner:test("XiYuanNotifier - 添加联系人", function()
    local notifier = XiYuanNotifier.new()

    notifier:add_contact({email = "new@example.com", name = "新朋友"})
    assert_true(notifier:is_contact("new@example.com"), "应识别新添加的联系人")
end)

runner:test("XiYuanNotifier - 免打扰模式过滤", function()
    local notifier = XiYuanNotifier.new()
    notifier:start()

    -- 设置免打扰
    notifier:set_dnd(XiYuanNotification.DND_PRESET.SLEEP)

    local notification = XiYuanNotification.new({
        type = XiYuanNotification.TYPE.NEW_MAIL,
        title = "测试",
        body = "测试",
        priority = XiYuanNotification.PRIORITY.NORMAL
    })

    -- 注意：实际过滤取决于当前时间
    local success, reason = notifier:notify(notification)

    -- 如果当前在睡眠时段应被过滤，否则正常
    if XiYuanNotification.is_in_dnd(notifier:get_config().dnd) then
        assert_true(not success, "睡眠时段普通通知应被过滤")
    end
end)

runner:test("XiYuanNotifier - 紧急通知在免打扰时通过", function()
    local notifier = XiYuanNotifier.new()
    notifier:start()

    -- 设置免打扰但允许紧急
    notifier:set_dnd(XiYuanNotification.DND_PRESET.SLEEP)

    local notification = XiYuanNotification.new({
        type = XiYuanNotification.TYPE.IMPORTANT,
        title = "紧急",
        body = "紧急测试",
        priority = XiYuanNotification.PRIORITY.URGENT
    })

    local success, reason = notifier:notify(notification)

    -- 睡眠模式允许紧急通知
    assert_true(success, "紧急通知应在免打扰时通过")
end)

runner:test("XiYuanNotifier - 获取未读数", function()
    local notifier = XiYuanNotifier.new()
    notifier:start()

    assert_equal(notifier:get_unread_count(), 0, "初始未读应为0")

    notifier:notify(XiYuanNotification.new({
        type = XiYuanNotification.TYPE.NEW_MAIL,
        title = "测试",
        body = "测试"
    }))

    notifier:process_queue()
    assert_true(notifier:get_unread_count() >= 0, "应能获取未读数")
end)

runner:test("XiYuanNotifier - 标记已操作", function()
    local notifier = XiYuanNotifier.new()
    notifier:start()

    local notification = XiYuanNotification.new({
        type = XiYuanNotification.TYPE.NEW_MAIL,
        title = "测试",
        body = "测试"
    })

    notifier:notify(notification)
    notifier:process_queue()

    local marked = notifier:mark_actioned(notification.id)
    assert_true(marked, "应能标记通知为已操作")
end)

runner:test("XiYuanNotifier - 标记所有已读", function()
    local notifier = XiYuanNotifier.new()
    notifier:start()

    notifier:notify(XiYuanNotification.new({
        type = XiYuanNotification.TYPE.NEW_MAIL,
        title = "测试1",
        body = "测试1"
    }))
    notifier:notify(XiYuanNotification.new({
        type = XiYuanNotification.TYPE.NEW_MAIL,
        title = "测试2",
        body = "测试2"
    }))

    notifier:process_queue()
    notifier:mark_all_read()

    -- 所有通知应已标记为已读
    local unread = notifier:get_unread_count()
    assert_equal(unread, 0, "标记所有已读后未读应为0")
end)

runner:test("XiYuanNotifier - 获取统计信息", function()
    local notifier = XiYuanNotifier.new()
    notifier:start()

    local stats = notifier:get_stats()

    assert_true(stats.total_received ~= nil, "应有接收统计")
    assert_true(stats.total_shown ~= nil, "应有展示统计")
    assert_true(stats.by_type ~= nil, "应有类型统计")
    assert_true(stats.by_priority ~= nil, "应有优先级统计")
end)

runner:test("XiYuanNotifier - 更新配置", function()
    local notifier = XiYuanNotifier.new()

    notifier:update_config({
        enabled = false,
        limits = {max_notifications = 100}
    })

    local config = notifier:get_config()
    assert_true(not config.enabled, "配置更新后应禁用")
    assert_equal(config.limits.max_notifications, 100, "配置应更新")
end)

runner:test("XiYuanNotifier - 聚合通知 - 按发件人", function()
    local notifier = XiYuanNotifier.new()
    notifier:start()

    notifier:update_config({
        aggregation = {
            enabled = true,
            strategy = XiYuanNotification.AGGREGATION.SENDER,
            time_window = 300
        }
    })

    -- 发送多封同发件人的邮件
    for i = 1, 3 do
        notifier:notify(XiYuanNotification.new({
            type = XiYuanNotification.TYPE.NEW_MAIL,
            title = "邮件 " .. i,
            body = "来自 sender 的邮件",
            sender = "sender@example.com"
        }))
    end

    notifier:process_queue()

    local notifications = notifier:get_notifications()
    -- 应该有聚合后的通知
    assert_true(#notifications >= 1, "应有通知")
end)

runner:test("XiYuanNotifier - 清除历史", function()
    local notifier = XiYuanNotifier.new()
    notifier:start()

    notifier:notify(XiYuanNotification.new({
        type = XiYuanNotification.TYPE.NEW_MAIL,
        title = "测试",
        body = "测试"
    }))

    notifier:process_queue()
    notifier:clear_history()

    assert_equal(#notifier:get_notifications(), 0, "清除后应无通知")
end)

runner:test("XiYuanNotifier - 渠道启用控制", function()
    local notifier = XiYuanNotifier.new()
    notifier:start()

    notifier:set_channel_enabled(XiYuanNotification.CHANNEL.DESKTOP, false)
    notifier:set_channel_enabled(XiYuanNotification.CHANNEL.SOUND, false)

    local config = notifier:get_config()
    assert_true(not config.enabled_channels[XiYuanNotification.CHANNEL.DESKTOP], "桌面通知应已禁用")
    assert_true(not config.enabled_channels[XiYuanNotification.CHANNEL.SOUND], "声音应已禁用")
end)

runner:test("XiYuanNotifier - 注册处理器", function()
    local notifier = XiYuanNotifier.new()

    local called = false
    local mock_handler = {
        show = function(self, n)
            called = true
        end
    }

    local success, err = notifier:register_handler(XiYuanNotification.CHANNEL.DESKTOP, mock_handler)
    assert_true(success, "应能注册处理器")
end)

runner:test("XiYuanNotifier - 注册回调", function()
    local notifier = XiYuanNotifier.new()

    local called = false
    local function on_notification(n)
        called = true
    end

    local success, err = notifier:on("on_notification", on_notification)
    assert_true(success, "应能注册回调")
end)

--[[
    XiYuanDesktopNotify 测试
]]

runner:test("XiYuanDesktopNotify - 创建实例", function()
    local desktop_notify = XiYuanDesktopNotify.new()

    assert_true(desktop_notify ~= nil, "实例不应为空")
    assert_true(desktop_notify:get_backend() ~= nil, "应检测到后端")
end)

runner:test("XiYuanDesktopNotify - 获取版本信息", function()
    local desktop_notify = XiYuanDesktopNotify.new()

    local version = desktop_notify:get_version()

    assert_true(version.backend ~= nil, "应有后端信息")
    assert_true(version.version ~= nil, "应有权本信息")
    assert_true(version.available ~= nil, "应有可用性信息")
end)

runner:test("XiYuanDesktopNotify - 获取支持特性", function()
    local desktop_notify = XiYuanDesktopNotify.new()

    local caps = desktop_notify:get_capabilities()

    assert_true(caps.sounds ~= nil, "应有声音支持信息")
    assert_true(caps.actions ~= nil, "应有操作支持信息")
    assert_true(caps.progress ~= nil, "应有进度支持信息")
end)

runner:test("XiYuanDesktopNotify - 检查可用性", function()
    local desktop_notify = XiYuanDesktopNotify.new()

    local available = desktop_notify:is_available()
    assert_true(type(available) == "boolean", "应返回布尔值")
end)

runner:test("XiYuanDesktopNotify - 设置声音启用状态", function()
    local desktop_notify = XiYuanDesktopNotify.new()

    desktop_notify:set_sound_enabled(false)
    desktop_notify:set_sound_enabled(true)

    -- 设置应不报错
    assert_true(true, "设置声音启用状态应成功")
end)

runner:test("XiYuanDesktopNotify - 设置超时", function()
    local desktop_notify = XiYuanDesktopNotify.new()

    desktop_notify:set_timeout(10000)

    -- 设置应不报错
    assert_true(true, "设置超时应成功")
end)

runner:test("XiYuanDesktopNotify - 通知图标常量", function()
    assert_true(XiYuanDesktopNotify.ICON.MAIL ~= nil, "应有邮件图标")
    assert_true(XiYuanDesktopNotify.ICON.IMPORTANT ~= nil, "应有重要图标")
    assert_true(XiYuanDesktopNotify.ICON.ERROR ~= nil, "应有错误图标")
end)

runner:test("XiYuanDesktopNotify - 通知声音常量", function()
    assert_true(XiYuanDesktopNotify.SOUND.NEW_MAIL ~= nil, "应有新邮件声音")
    assert_true(XiYuanDesktopNotify.SOUND.IMPORTANT ~= nil, "应有重要声音")
    assert_true(XiYuanDesktopNotify.SOUND.ERROR ~= nil, "应有错误声音")
end)

runner:test("XiYuanDesktopNotify - 后端常量", function()
    assert_true(XiYuanDesktopNotify.BACKEND.LIBNOTIFY ~= nil, "应有 libnotify 后端")
    assert_true(XiYuanDesktopNotify.BACKEND.MACOS ~= nil, "应有 macOS 后端")
    assert_true(XiYuanDesktopNotify.BACKEND.WINDOWS ~= nil, "应有 Windows 后端")
    assert_true(XiYuanDesktopNotify.BACKEND.TERMINAL ~= nil, "应有终端后端")
end)

-- 运行所有测试
local success = runner:run()

-- 输出退出码
os.exit(success and 0 or 1)

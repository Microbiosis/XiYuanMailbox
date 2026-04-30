--[[
  test_desktop_mail.lua - 邮件桌面应用单元测试

  测试新创建的邮件桌面组件：
  - MailWindow (邮件主窗口)
  - MailApp (邮件桌面应用)
  - ComposeDialog (写邮件对话框)
]]

-- 测试框架
local TestRunner = {}
TestRunner.__index = TestRunner

function TestRunner.new()
    local self = setmetatable({
        tests = {},
        passed = 0,
        failed = 0,
    }, TestRunner)
    return self
end

function TestRunner:add_test(name, fn)
    table.insert(self.tests, {name = name, fn = fn})
end

function TestRunner:run()
    print("\nXiYuan Mailbox Desktop Mail Tests")
    print("=" .. string.rep("=", 52))

    for _, test in ipairs(self.tests) do
        local ok, err = pcall(test.fn)
        if ok then
            print("  [PASS] " .. test.name)
            self.passed = self.passed + 1
        else
            print("  [FAIL] " .. test.name .. ": " .. tostring(err))
            self.failed = self.failed + 1
        end
    end

    print(string.rep("=", 54))
    print(string.format("Results: %d passed, %d failed\n", self.passed, self.failed))

    if self.failed > 0 then
        os.exit(1)
    end
end

-- 创建测试运行器
local runner = TestRunner.new()

-- 设置包路径
package.path = "/workspace/projects/src/?.lua;/workspace/projects/src/?/init.lua;" .. package.path
package.path = "/workspace/projects/src/tui/?.lua;/workspace/projects/src/tui/?/init.lua;" .. package.path
package.path = "/workspace/projects/src/tui/desktop/?.lua;/workspace/projects/src/tui/desktop/?/init.lua;" .. package.path

-- ============================================
-- MailWindow 测试
-- ============================================

-- 测试 1: MailWindow 模块加载
runner:add_test("MailWindow module loads", function()
    local MailWindow = require("tui.desktop.xiyuan_desktop.xiyuan_mail_window")
    assert(MailWindow ~= nil, "MailWindow should not be nil")
    assert(MailWindow.new ~= nil, "MailWindow.new should be a function")
end)

-- 测试 2: MailWindow 创建
runner:add_test("MailWindow creation", function()
    local MailWindow = require("tui.desktop.xiyuan_desktop.xiyuan_mail_window")

    local window = MailWindow.new({
        title = "测试邮件",
        width = 1000,
        height = 600,
    })

    assert(window ~= nil, "MailWindow instance should not be nil")
    assert(window.title == "测试邮件", "Title should match")
end)

-- 测试 3: MailWindow 视图模式
runner:add_test("MailWindow view modes defined", function()
    local MailWindow = require("tui.desktop.xiyuan_desktop.xiyuan_mail_window")

    assert(MailWindow.VIEW_MODE.THREE_PANE ~= nil, "THREE_PANE should be defined")
    assert(MailWindow.VIEW_MODE.LIST_ONLY ~= nil, "LIST_ONLY should be defined")
    assert(MailWindow.VIEW_MODE.READING ~= nil, "READING should be defined")
end)

-- 测试 4: MailWindow 初始化
runner:add_test("MailWindow initialization", function()
    local MailWindow = require("tui.desktop.xiyuan_desktop.xiyuan_mail_window")

    local window = MailWindow.new()
    window:initialize()

    assert(window.folder_list ~= nil, "folder_list should be created")
    assert(window.mail_list ~= nil, "mail_list should be created")
    assert(window.mail_view ~= nil, "mail_view should be created")
end)

-- 测试 5: MailWindow 切换文件夹
runner:add_test("MailWindow folder switching", function()
    local MailWindow = require("tui.desktop.xiyuan_desktop.xiyuan_mail_window")

    local window = MailWindow.new()
    window:initialize()

    window:switch_folder("sent")
    local folder = window.folder_list:get_selected_folder()
    assert(folder ~= nil, "Should have selected folder")
    assert(folder.id == "sent", "Selected folder should be sent")

    window:switch_folder("drafts")
    folder = window.folder_list:get_selected_folder()
    assert(folder.id == "drafts", "Selected folder should be drafts")
end)

-- 测试 6: MailWindow 显示邮件
runner:add_test("MailWindow show message", function()
    local MailWindow = require("tui.desktop.xiyuan_desktop.xiyuan_mail_window")

    local window = MailWindow.new()
    window:initialize()

    local message = {
        id = "test_1",
        from = "test@example.com",
        subject = "测试邮件",
        body_plain = "这是测试内容",
    }

    window:show_message(message)
    assert(window.selected_message ~= nil, "Selected message should be set")
    assert(window.selected_message.id == "test_1", "Selected message ID should match")
end)

-- 测试 7: MailWindow 设置邮件列表
runner:add_test("MailWindow set messages", function()
    local MailWindow = require("tui.desktop.xiyuan_desktop.xiyuan_mail_window")

    local window = MailWindow.new()
    window:initialize()

    local messages = {
        {id = "1", from = "a@example.com", subject = "邮件1"},
        {id = "2", from = "b@example.com", subject = "邮件2"},
    }

    window:set_messages(messages)
    local count = window.mail_list:get_count()
    assert(count == 2, "Should have 2 messages, got " .. count)
end)

-- 测试 8: MailWindow 添加邮件
runner:add_test("MailWindow add message", function()
    local MailWindow = require("tui.desktop.xiyuan_desktop.xiyuan_mail_window")

    local window = MailWindow.new()
    window:initialize()

    window:add_message({id = "new_1", subject = "新邮件"})
    local count = window.mail_list:get_count()
    assert(count == 1, "Should have 1 message after add")
end)

-- 测试 9: MailWindow 移除邮件
runner:add_test("MailWindow remove message", function()
    local MailWindow = require("tui.desktop.xiyuan_desktop.xiyuan_mail_window")

    local window = MailWindow.new()
    window:initialize()

    window:add_message({id = "remove_1", subject = "待删除"})
    assert(window.mail_list:get_count() == 1, "Should have 1 message before remove")

    window:remove_message("remove_1")
    assert(window.mail_list:get_count() == 0, "Should have 0 messages after remove")
end)

-- ============================================
-- ComposeDialog 测试
-- ============================================

-- 测试 10: ComposeDialog 模块加载
runner:add_test("ComposeDialog module loads", function()
    local ComposeDialog = require("tui.desktop.xiyuan_desktop.xiyuan_compose_dialog")
    assert(ComposeDialog ~= nil, "ComposeDialog should not be nil")
    assert(ComposeDialog.new ~= nil, "ComposeDialog.new should be a function")
end)

-- 测试 11: ComposeDialog 创建
runner:add_test("ComposeDialog creation", function()
    local ComposeDialog = require("tui.desktop.xiyuan_desktop.xiyuan_compose_dialog")

    local dialog = ComposeDialog.new({
        title = "测试写邮件",
        to = "test@example.com",
        subject = "测试主题",
    })

    assert(dialog ~= nil, "ComposeDialog instance should not be nil")
    assert(dialog.to == "test@example.com", "To should match initial value")
end)

-- 测试 12: ComposeDialog 编辑模式
runner:add_test("ComposeDialog mode constants", function()
    local ComposeDialog = require("tui.desktop.xiyuan_desktop.xiyuan_compose_dialog")

    assert(ComposeDialog.MODE.COMPOSE ~= nil, "MODE.COMPOSE should be defined")
    assert(ComposeDialog.MODE.REPLY ~= nil, "MODE.REPLY should be defined")
    assert(ComposeDialog.MODE.FORWARD ~= nil, "MODE.FORWARD should be defined")
    assert(ComposeDialog.MODE.DRAFT ~= nil, "MODE.DRAFT should be defined")
end)

-- 测试 13: ComposeDialog 回复模式
runner:add_test("ComposeDialog reply mode", function()
    local ComposeDialog = require("tui.desktop.xiyuan_desktop.xiyuan_compose_dialog")

    local original = {
        from = "Original Sender",
        from_email = "sender@example.com",
        subject = "原邮件主题",
        body_plain = "原邮件内容",
        date = os.time() - 3600,
    }

    local dialog = ComposeDialog.new({
        mode = ComposeDialog.MODE.REPLY,
        original_message = original,
    })

    -- 检查回复主题是否添加了 Re:
    local subject = dialog:_get_reply_subject(original.subject)
    assert(subject == "Re: 原邮件主题", "Reply subject should have Re: prefix")
end)

-- 测试 14: ComposeDialog 转发模式
runner:add_test("ComposeDialog forward mode", function()
    local ComposeDialog = require("tui.desktop.xiyuan_desktop.xiyuan_compose_dialog")

    local original = {
        from = "Original Sender",
        from_email = "sender@example.com",
        subject = "原邮件主题",
        body_plain = "原邮件内容",
        date = os.time() - 3600,
    }

    local dialog = ComposeDialog.new({
        mode = ComposeDialog.MODE.FORWARD,
        original_message = original,
    })

    -- 检查转发主题是否添加了 Fwd:
    local subject = dialog:_get_forward_subject(original.subject)
    assert(subject == "Fwd: 原邮件主题", "Forward subject should have Fwd: prefix")
end)

-- 测试 15: ComposeDialog 获取邮件数据
runner:add_test("ComposeDialog get mail data", function()
    local ComposeDialog = require("tui.desktop.xiyuan_desktop.xiyuan_compose_dialog")

    local dialog = ComposeDialog.new({
        to = "to@example.com",
        cc = "cc@example.com",
        subject = "Test Subject",
        body = "Test Body",
    })

    local mail = dialog:get_mail_data()
    assert(mail.to == "to@example.com", "To should match")
    assert(mail.cc == "cc@example.com", "CC should match")
    assert(mail.subject == "Test Subject", "Subject should match")
    assert(mail.body == "Test Body", "Body should match")
end)

-- 测试 16: ComposeDialog 添加附件
runner:add_test("ComposeDialog add attachment", function()
    local ComposeDialog = require("tui.desktop.xiyuan_desktop.xiyuan_compose_dialog")

    local dialog = ComposeDialog.new({})

    dialog:add_attachment({name = "test.pdf", size = 1024})
    assert(#dialog.attachments == 1, "Should have 1 attachment")
    assert(dialog.attachments[1].name == "test.pdf", "Attachment name should match")
end)

-- 测试 17: ComposeDialog 移除附件
runner:add_test("ComposeDialog remove attachment", function()
    local ComposeDialog = require("tui.desktop.xiyuan_desktop.xiyuan_compose_dialog")

    local dialog = ComposeDialog.new({})

    dialog:add_attachment({name = "test1.pdf", size = 1024})
    dialog:add_attachment({name = "test2.pdf", size = 2048})
    assert(#dialog.attachments == 2, "Should have 2 attachments")

    dialog:remove_attachment(1)
    assert(#dialog.attachments == 1, "Should have 1 attachment after remove")
    assert(dialog.attachments[1].name == "test2.pdf", "Remaining attachment should be test2.pdf")
end)

-- ============================================
-- MailApp 测试
-- ============================================

-- 测试 18: MailApp 模块加载
runner:add_test("MailApp module loads", function()
    local MailApp = require("tui.desktop.xiyuan_desktop.xiyuan_mail_app")
    assert(MailApp ~= nil, "MailApp should not be nil")
    assert(MailApp.new ~= nil, "MailApp.new should be a function")
end)

-- 测试 19: MailApp 创建
runner:add_test("MailApp creation", function()
    local MailApp = require("tui.desktop.xiyuan_desktop.xiyuan_mail_app")

    local app = MailApp.new({
        name = "测试邮件应用",
        version = "2.0.0",
    })

    assert(app ~= nil, "MailApp instance should not be nil")
    assert(app.name == "测试邮件应用", "Name should match")
end)

-- 测试 20: MailApp 初始化
runner:add_test("MailApp initialization", function()
    local MailApp = require("tui.desktop.xiyuan_desktop.xiyuan_mail_app")

    local app = MailApp.new()

    local ok, err = app:initialize()
    assert(ok, "Initialization should succeed: " .. tostring(err))
    assert(app.mail_window ~= nil, "mail_window should be created")
end)

-- 测试 21: MailApp 获取选中邮件
runner:add_test("MailApp get selected message", function()
    local MailApp = require("tui.desktop.xiyuan_desktop.xiyuan_mail_app")

    local app = MailApp.new()
    app:initialize()

    local selected = app.mail_window:get_selected_message()
    assert(selected == nil, "Should be nil initially")

    app.mail_window:set_messages({
        {id = "msg_1", subject = "Test"}
    })
    app.mail_window:show_message({id = "msg_1", subject = "Test"})

    selected = app.mail_window:get_selected_message()
    assert(selected ~= nil, "Should have selected message")
    assert(selected.id == "msg_1", "Selected ID should match")
end)

-- 测试 22: MailApp 加载文件夹邮件
runner:add_test("MailApp load folder messages", function()
    local MailApp = require("tui.desktop.xiyuan_desktop.xiyuan_mail_app")

    local app = MailApp.new()
    app:initialize()

    app:load_folder_messages("inbox")
    local count = app.mail_window.mail_list:get_count()
    assert(count > 0, "Should have loaded messages for inbox")
end)

-- 测试 23: MailApp 获取当前文件夹
runner:add_test("MailApp get current folder", function()
    local MailApp = require("tui.desktop.xiyuan_desktop.xiyuan_mail_app")

    local app = MailApp.new()
    app:initialize()

    app.mail_window:switch_folder("sent")
    local folder_id = app.mail_window:get_current_folder_id()
    assert(folder_id == "sent", "Current folder should be sent")
end)

-- 测试 24: MailApp 更新文件夹计数
runner:add_test("MailApp update folder counts", function()
    local MailApp = require("tui.desktop.xiyuan_desktop.xiyuan_mail_app")

    local app = MailApp.new()
    app:initialize()

    local counts = {
        inbox = {unread = 10, total = 100},
        sent = {unread = 0, total = 50},
    }

    app.mail_window:update_folder_counts(counts)

    local inbox = app.mail_window.folder_list:get_folder_by_id("inbox")
    assert(inbox.unread_count == 10, "Inbox unread count should be 10")
end)

-- 运行测试
runner:run()

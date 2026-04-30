--[[
  test_ui_widget.lua - GUI Widget 单元测试

  测试新创建的邮件组件：
  - MailList (邮件列表)
  - MailView (邮件阅读器)
  - FolderList (文件夹列表)
]]

-- 测试框架
local TestRunner = {}

function TestRunner.new()
    local self = setmetatable({
        tests = {},
        passed = 0,
        failed = 0,
    }, {__index = TestRunner})
    return self
end

function TestRunner:add_test(name, fn)
    table.insert(self.tests, {name = name, fn = fn})
end

function TestRunner:run()
    print("\nXiYuan Mailbox GUI Widget Tests")
    print("=" .. string.rep("=", 50))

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

    print(string.rep("=", 52))
    print(string.format("Results: %d passed, %d failed\n", self.passed, self.failed))

    if self.failed > 0 then
        os.exit(1)
    end
end

-- 创建测试运行器
local runner = TestRunner.new()

-- ============================================
-- MailList 测试
-- ============================================

-- 测试 1: MailList 模块加载
runner:add_test("MailList module loads", function()
    local MailList = require("src.ui.xiyuan_widget.maillist")
    assert(MailList ~= nil, "MailList should not be nil")
    assert(MailList.new ~= nil, "MailList.new should be a function")
end)

-- 测试 2: MailList 创建
runner:add_test("MailList creation", function()
    package.path = "/workspace/projects/src/?.lua;/workspace/projects/src/?/init.lua;" .. package.path
    local MailList = require("src.ui.xiyuan_widget.maillist")

    local list = MailList.new({
        messages = {},
        sort_option = MailList.SORT.DATE_DESC,
    })

    assert(list ~= nil, "MailList instance should not be nil")
    assert(list.get_count ~= nil, "get_count should be a function")
    assert(list.set_messages ~= nil, "set_messages should be a function")
end)

-- 测试 3: MailList 排序选项
runner:add_test("MailList sort options defined", function()
    local MailList = require("src.ui.xiyuan_widget.maillist")

    assert(MailList.SORT.DATE_DESC ~= nil, "DATE_DESC should be defined")
    assert(MailList.SORT.DATE_ASC ~= nil, "DATE_ASC should be defined")
    assert(MailList.SORT.SUBJECT_ASC ~= nil, "SUBJECT_ASC should be defined")
    assert(MailList.SORT.FROM_ASC ~= nil, "FROM_ASC should be defined")
end)

-- 测试 4: MailList 邮件排序
runner:add_test("MailList message sorting", function()
    package.path = "/workspace/projects/src/?.lua;/workspace/projects/src/?/init.lua;" .. package.path
    local MailList = require("src.ui.xiyuan_widget.maillist")

    local list = MailList.new()

    local messages = {
        {id = "1", subject = "ZZZ", date = 1000},
        {id = "2", subject = "AAA", date = 2000},
        {id = "3", subject = "MMM", date = 1500},
    }

    list:set_messages(messages)

    -- 设置为按主题升序排序
    list:set_sort_option(MailList.SORT.SUBJECT_ASC)

    -- 验证排序
    local first = list.messages[1]
    assert(first.subject == "AAA", "First should be AAA after sorting")
end)

-- 测试 5: MailList 选中状态
runner:add_test("MailList selection", function()
    package.path = "/workspace/projects/src/?.lua;/workspace/projects/src/?/init.lua;" .. package.path
    local MailList = require("src.ui.xiyuan_widget.maillist")

    local list = MailList.new()

    local messages = {
        {id = "1", subject = "Test 1"},
        {id = "2", subject = "Test 2"},
        {id = "3", subject = "Test 3"},
    }

    list:set_messages(messages)
    list:set_selected_index(2)

    local selected = list:get_selected_message()
    assert(selected ~= nil, "Selected message should not be nil")
    assert(selected.id == "2", "Selected message should be id=2")
end)

-- 测试 6: MailList 未读计数
runner:add_test("MailList unread count", function()
    package.path = "/workspace/projects/src/?.lua;/workspace/projects/src/?/init.lua;" .. package.path
    local MailList = require("src.ui.xiyuan_widget.maillist")

    local list = MailList.new()

    local messages = {
        {id = "1", unread = true},
        {id = "2", unread = false},
        {id = "3", unread = true},
        {id = "4", unread = false},
    }

    list:set_messages(messages)

    local unread = list:get_unread_count()
    assert(unread == 2, "Unread count should be 2, got " .. unread)
end)

-- 测试 7: MailList 星标切换
runner:add_test("MailList star toggle", function()
    package.path = "/workspace/projects/src/?.lua;/workspace/projects/src/?/init.lua;" .. package.path
    local MailList = require("src.ui.xiyuan_widget.maillist")

    local list = MailList.new()

    local messages = {
        {id = "1", starred = false},
    }

    list:set_messages(messages)

    local result = list:toggle_star("1")
    assert(result == true, "Toggle should return true")

    local msg = list.messages[1]
    assert(msg.starred == true, "Message should be starred after toggle")

    -- 再次切换
    list:toggle_star("1")
    assert(msg.starred == false, "Message should be unstarred after second toggle")
end)

-- ============================================
-- MailView 测试
-- ============================================

-- 测试 8: MailView 模块加载
runner:add_test("MailView module loads", function()
    local MailView = require("src.ui.xiyuan_widget.mailview")
    assert(MailView ~= nil, "MailView should not be nil")
    assert(MailView.new ~= nil, "MailView.new should be a function")
end)

-- 测试 9: MailView 创建
runner:add_test("MailView creation", function()
    package.path = "/workspace/projects/src/?.lua;/workspace/projects/src/?/init.lua;" .. package.path
    local MailView = require("src.ui.xiyuan_widget.mailview")

    local view = MailView.new({
        message = nil,
        mode = MailView.MODE.PLAIN,
    })

    assert(view ~= nil, "MailView instance should not be nil")
    assert(view.set_message ~= nil, "set_message should be a function")
    assert(view.get_encrypt_state ~= nil, "get_encrypt_state should be a function")
end)

-- 测试 10: MailView 显示模式
runner:add_test("MailView mode constants", function()
    local MailView = require("src.ui.xiyuan_widget.mailview")

    assert(MailView.MODE.PLAIN ~= nil, "MODE.PLAIN should be defined")
    assert(MailView.MODE.HTML ~= nil, "MODE.HTML should be defined")
    assert(MailView.MODE.RAW ~= nil, "MODE.RAW should be defined")
end)

-- 测试 11: MailView 加密状态
runner:add_test("MailView encrypt state", function()
    package.path = "/workspace/projects/src/?.lua;/workspace/projects/src/?/init.lua;" .. package.path
    local MailView = require("src.ui.xiyuan_widget.mailview")

    local view = MailView.new()

    -- 无邮件时
    local state = view:get_encrypt_state()
    assert(state == MailView.ENCRYPT_STATE.NONE, "State should be NONE with no message")

    -- 设置普通邮件
    view:set_message({id = "1", body_plain = "Hello"})
    state = view:get_encrypt_state()
    assert(state == MailView.ENCRYPT_STATE.NONE, "State should be NONE for non-encrypted email")

    -- 设置加密邮件
    view:set_message({id = "2", encrypted = true, body = "..."})
    state = view:get_encrypt_state()
    assert(state == MailView.ENCRYPT_STATE.LOCKED, "State should be LOCKED for encrypted email")
end)

-- 测试 12: MailView 附件图标
runner:add_test("MailView attachment icons", function()
    package.path = "/workspace/projects/src/?.lua;/workspace/projects/src/?/init.lua;" .. package.path
    local MailView = require("src.ui.xiyuan_widget.mailview")

    local view = MailView.new()

    assert(view:get_attachment_icon("image/png") == "🖼️", "Should return image icon")
    assert(view:get_attachment_icon("video/mp4") == "🎬", "Should return video icon")
    assert(view:get_attachment_icon("audio/mpeg") == "🎵", "Should return audio icon")
    assert(view:get_attachment_icon("application/pdf") == "📄", "Should return PDF icon")
    assert(view:get_attachment_icon("application/zip") == "📦", "Should return archive icon")
    assert(view:get_attachment_icon("text/plain") == "📃", "Should return text icon")
    assert(view:get_attachment_icon("unknown/type") == "📎", "Should return default icon")
end)

-- ============================================
-- FolderList 测试
-- ============================================

-- 测试 13: FolderList 模块加载
runner:add_test("FolderList module loads", function()
    local FolderList = require("src.ui.xiyuan_widget.folderlist")
    assert(FolderList ~= nil, "FolderList should not be nil")
    assert(FolderList.new ~= nil, "FolderList.new should be a function")
end)

-- 测试 14: FolderList 创建
runner:add_test("FolderList creation", function()
    package.path = "/workspace/projects/src/?.lua;/workspace/projects/src/?/init.lua;" .. package.path
    local FolderList = require("src.ui.xiyuan_widget.folderlist")

    local list = FolderList.new({
        selected_id = "inbox",
        folders = {},
    })

    assert(list ~= nil, "FolderList instance should not be nil")
    assert(list.get_selected_folder ~= nil, "get_selected_folder should be a function")
    assert(list.set_selected_id ~= nil, "set_selected_id should be a function")
end)

-- 测试 15: FolderList 文件夹类型
runner:add_test("FolderList folder types", function()
    local FolderList = require("src.ui.xiyuan_widget.folderlist")

    assert(FolderList.FOLDER_TYPE.INBOX ~= nil, "FOLDER_TYPE.INBOX should be defined")
    assert(FolderList.FOLDER_TYPE.SENT ~= nil, "FOLDER_TYPE.SENT should be defined")
    assert(FolderList.FOLDER_TYPE.DRAFTS ~= nil, "FOLDER_TYPE.DRAFTS should be defined")
    assert(FolderList.FOLDER_TYPE.TRASH ~= nil, "FOLDER_TYPE.TRASH should be defined")
    assert(FolderList.FOLDER_TYPE.SPAM ~= nil, "FOLDER_TYPE.SPAM should be defined")
end)

-- 测试 16: FolderList 默认文件夹
runner:add_test("FolderList default folders", function()
    package.path = "/workspace/projects/src/?.lua;/workspace/projects/src/?/init.lua;" .. package.path
    local FolderList = require("src.ui.xiyuan_widget.folderlist")

    local list = FolderList.new()
    local folders = list.folders

    assert(#folders > 0, "Should have default folders")

    -- 验证收件箱存在
    local inbox = list:get_folder_by_id("inbox")
    assert(inbox ~= nil, "Inbox folder should exist")
    assert(inbox.name == "收件箱", "Inbox should be named 收件箱")
end)

-- 测试 17: FolderList 选择切换
runner:add_test("FolderList selection switching", function()
    package.path = "/workspace/projects/src/?.lua;/workspace/projects/src/?/init.lua;" .. package.path
    local FolderList = require("src.ui.xiyuan_widget.folderlist")

    local list = FolderList.new()

    -- 默认选择收件箱
    local selected = list:get_selected_folder()
    assert(selected ~= nil, "Should have a selected folder")
    assert(selected.id == "inbox", "Default selection should be inbox")

    -- 切换到已发送
    list:set_selected_id("sent")
    selected = list:get_selected_folder()
    assert(selected.id == "sent", "Selection should be sent after change")
end)

-- 测试 18: FolderList 更新计数
runner:add_test("FolderList count update", function()
    package.path = "/workspace/projects/src/?.lua;/workspace/projects/src/?/init.lua;" .. package.path
    local FolderList = require("src.ui.xiyuan_widget.folderlist")

    local list = FolderList.new()

    list:update_folder_count("inbox", 5, 10)
    local inbox = list:get_folder_by_id("inbox")

    assert(inbox.unread_count == 5, "Unread count should be 5")
    assert(inbox.total_count == 10, "Total count should be 10")
end)

-- 测试 19: FolderList 总未读数
runner:add_test("FolderList total unread count", function()
    package.path = "/workspace/projects/src/?.lua;/workspace/projects/src/?/init.lua;" .. package.path
    local FolderList = require("src.ui.xiyuan_widget.folderlist")

    local list = FolderList.new()

    list:update_folder_count("inbox", 5, 10)
    list:update_folder_count("sent", 2, 8)
    list:update_folder_count("drafts", 0, 2)

    local total = list:get_total_unread_count()
    assert(total == 7, "Total unread should be 7 (5 + 2), got " .. total)
end)

-- 测试 20: FolderList 自定义文件夹
runner:add_test("FolderList custom folders", function()
    package.path = "/workspace/projects/src/?.lua;/workspace/projects/src/?/init.lua;" .. package.path
    local FolderList = require("src.ui.xiyuan_widget.folderlist")

    local list = FolderList.new()

    -- 添加自定义文件夹
    list:add_folder({
        id = "work",
        name = "工作",
        type = FolderList.FOLDER_TYPE.CUSTOM,
        icon = "📁",
    })

    local work = list:get_folder_by_id("work")
    assert(work ~= nil, "Custom folder should exist")
    assert(work.name == "工作", "Custom folder should be named 工作")

    -- 移除自定义文件夹
    local removed = list:remove_folder("work")
    assert(removed == true, "Should be able to remove custom folder")

    work = list:get_folder_by_id("work")
    assert(work == nil, "Custom folder should be removed")
end)

-- 运行测试
runner:run()

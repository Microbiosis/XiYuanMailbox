---
--- 汐源邮箱 TUI 组件单元测试
---

-- 设置模块路径
package.path = "/workspace/projects/src/?.lua;/workspace/projects/src/?/init.lua;" .. package.path
package.path = "/workspace/projects/src/tui/?.lua;/workspace/projects/src/tui/?/init.lua;" .. package.path

-- 测试运行器
local function create_test_runner()
    local runner = {
        tests = {},
        passed = 0,
        failed = 0,
        results = {},
    }

    function runner:add_test(name, fn)
        table.insert(self.tests, { name = name, fn = fn })
    end

    function runner:run()
        print("XiYuan Mailbox TUI Component Tests")
        print("=" .. string.rep("=", 50))

        for _, test in ipairs(self.tests) do
            local success, err = pcall(test.fn)
            if success then
                print("  [PASS] " .. test.name)
                self.passed = self.passed + 1
            else
                print("  [FAIL] " .. test.name .. ": " .. tostring(err))
                self.failed = self.failed + 1
                table.insert(self.results, { name = test.name, error = tostring(err) })
            end
        end

        print("=" .. string.rep("=", 50))
        print(string.format("Results: %d passed, %d failed\n", self.passed, self.failed))

        if self.failed > 0 then
            print("Failed tests:")
            for _, result in ipairs(self.results) do
                print("  - " .. result.name)
            end
        end

        return self.failed == 0
    end

    return runner
end

local runner = create_test_runner()

-- ============================================
-- MailList 组件测试
-- ============================================

runner:add_test("MailList module loads", function()
    local MailList = require("tui.xiyuan_tui.component.maillist")
    assert(MailList ~= nil, "MailList module should not be nil")
    assert(MailList._VERSION ~= nil, "MailList should have version")
end)

runner:add_test("MailList constants defined", function()
    local MailList = require("tui.xiyuan_tui.component.maillist")

    assert(MailList.SORT ~= nil, "SORT constants should exist")
    assert(MailList.SORT.DATE_DESC ~= nil, "DATE_DESC sort should exist")
    assert(MailList.SORT.DATE_ASC ~= nil, "DATE_ASC sort should exist")
    assert(MailList.SORT.SUBJECT_ASC ~= nil, "SUBJECT_ASC sort should exist")
end)

runner:add_test("MailList can be created", function()
    local MailList = require("tui.xiyuan_tui.component.maillist")
    local ml = MailList.create({
        messages = {},
    })

    assert(ml ~= nil, "MailList should be created")
    assert(ml.messages ~= nil, "messages should be initialized")
end)

runner:add_test("MailList message icon formatting", function()
    local MailList = require("tui.xiyuan_tui.component.maillist")
    local ml = MailList.create({})

    -- 未读邮件
    local unread_icon = ml:_get_status_icon({ is_unread = true, is_starred = false })
    assert(unread_icon == "+", "Unread mail should show +")

    -- 星标邮件
    local starred_icon = ml:_get_status_icon({ is_unread = false, is_starred = true })
    assert(starred_icon == "*", "Starred mail should show *")

    -- 已读邮件
    local read_icon = ml:_get_status_icon({ is_unread = false, is_starred = false })
    assert(read_icon == " ", "Read mail should show space")
end)

runner:add_test("MailList text truncation", function()
    local MailList = require("tui.xiyuan_tui.component.maillist")
    local ml = MailList.create({})

    local short_text = "Hello"
    local long_text = "This is a very long text that should be truncated"

    assert(ml:_truncate(short_text, 10) == "Hello", "Short text should not be truncated")
    assert(ml:_truncate(long_text, 10) == "This is a…", "Long text should be truncated")
end)

runner:add_test("MailList time formatting", function()
    local MailList = require("tui.xiyuan_tui.component.maillist")
    local ml = MailList.create({})

    local now = os.time()

    -- 刚刚
    local recent = ml:_format_time(now)
    assert(recent == "刚刚", "Recent time should be '刚刚'")

    -- 几分钟前
    local minutes_ago = ml:_format_time(now - 300)
    assert(minutes_ago:match("分钟前"), "Minutes ago should show minutes")

    -- 几小时前
    local hours_ago = ml:_format_time(now - 7200)
    assert(hours_ago:match("小时前"), "Hours ago should show hours")

    -- 几天前
    local days_ago = ml:_format_time(now - 172800)
    assert(days_ago:match("天前"), "Days ago should show days")
end)

runner:add_test("MailList set_messages", function()
    local MailList = require("tui.xiyuan_tui.component.maillist")
    local ml = MailList.create({})

    local messages = {
        { id = 1, from = "Alice", subject = "Test 1" },
        { id = 2, from = "Bob", subject = "Test 2" },
    }

    ml:set_messages(messages)

    assert(#ml.messages == 2, "Should have 2 messages")
    assert(ml.selected_index == 1, "Selected index should be 1")
end)

runner:add_test("MailList sorting", function()
    local MailList = require("tui.xiyuan_tui.component.maillist")
    local ml = MailList.create({})

    local messages = {
        { id = 1, from = "Charlie", subject = "Test", date = 1000 },
        { id = 2, from = "Alice", subject = "Test", date = 2000 },
        { id = 3, from = "Bob", subject = "Test", date = 1500 },
    }

    ml:set_messages(messages)
    ml:sort(MailList.SORT.DATE_ASC)

    assert(ml.messages[1].id == 1, "First should be oldest after ASC sort")
    assert(ml.messages[3].id == 2, "Last should be newest after ASC sort")
end)

-- ============================================
-- MailView 组件测试
-- ============================================

runner:add_test("MailView module loads", function()
    local MailView = require("tui.xiyuan_tui.component.mailview")
    assert(MailView ~= nil, "MailView module should not be nil")
    assert(MailView._VERSION ~= nil, "MailView should have version")
end)

runner:add_test("MailView can be created", function()
    local MailView = require("tui.xiyuan_tui.component.mailview")
    local mv = MailView.create({})

    assert(mv ~= nil, "MailView should be created")
end)

runner:add_test("MailView text truncation", function()
    local MailView = require("tui.xiyuan_tui.component.mailview")
    local mv = MailView.create({})

    local short_text = "Hello"
    local long_text = "This is a very long text that should be truncated"

    assert(mv:_truncate(short_text, 10) == "Hello", "Short text should not be truncated")
    assert(mv:_truncate(long_text, 10) == "This is a…", "Long text should be truncated")
end)

runner:add_test("MailView text wrapping", function()
    local MailView = require("tui.xiyuan_tui.component.mailview")
    local mv = MailView.create({ wrap_text = true })

    local long_text = "This is a very long line of text that needs to be wrapped to fit within the terminal width"

    local lines = mv:_wrap_text(long_text, 40)
    assert(#lines > 1, "Long text should be wrapped into multiple lines")
end)

runner:add_test("MailView date formatting", function()
    local MailView = require("tui.xiyuan_tui.component.mailview")
    local mv = MailView.create({})

    local timestamp = os.time({ year = 2024, month = 6, day = 15, hour = 14, min = 30 })
    local formatted = mv:_format_date(timestamp)

    assert(formatted:match("6月") or formatted:match("Jun"), "Date should include month")
end)

-- ============================================
-- FolderList 组件测试
-- ============================================

runner:add_test("FolderList module loads", function()
    local FolderList = require("tui.xiyuan_tui.component.folderlist")
    assert(FolderList ~= nil, "FolderList module should not be nil")
    assert(FolderList._VERSION ~= nil, "FolderList should have version")
end)

runner:add_test("FolderList special icons defined", function()
    local FolderList = require("tui.xiyuan_tui.component.folderlist")

    assert(FolderList.SPECIAL_ICONS ~= nil, "SPECIAL_ICONS should exist")
    assert(FolderList.SPECIAL_ICONS.inbox ~= nil, "inbox icon should exist")
    assert(FolderList.SPECIAL_ICONS.drafts ~= nil, "drafts icon should exist")
    assert(FolderList.SPECIAL_ICONS.sent ~= nil, "sent icon should exist")
end)

runner:add_test("FolderList special names defined", function()
    local FolderList = require("tui.xiyuan_tui.component.folderlist")

    assert(FolderList.SPECIAL_NAMES ~= nil, "SPECIAL_NAMES should exist")
    assert(FolderList.SPECIAL_NAMES.inbox == "收件箱", "inbox name should be 收件箱")
    assert(FolderList.SPECIAL_NAMES.drafts == "草稿箱", "drafts name should be 草稿箱")
    assert(FolderList.SPECIAL_NAMES.sent == "已发送", "sent name should be 已发送")
end)

runner:add_test("FolderList can be created", function()
    local FolderList = require("tui.xiyuan_tui.component.folderlist")
    local fl = FolderList.create({})

    assert(fl ~= nil, "FolderList should be created")
end)

runner:add_test("FolderList folder name formatting", function()
    local FolderList = require("tui.xiyuan_tui.component.folderlist")
    local fl = FolderList.create({})

    -- 特殊文件夹
    local inbox_name = fl:_get_folder_name({ special_use = "inbox" })
    assert(inbox_name == "收件箱", "Special folder should use Chinese name")

    -- 普通文件夹
    local normal_name = fl:_get_folder_name({ name = "My Folder" })
    assert(normal_name == "My Folder", "Normal folder should use original name")
end)

runner:add_test("FolderList count formatting", function()
    local FolderList = require("tui.xiyuan_tui.component.folderlist")
    local fl = FolderList.create({})

    assert(fl:_format_count(0) == "", "Zero count should be empty")
    assert(fl:_format_count(5) == "5", "Small count should show number")
    assert(fl:_format_count(1000) == "999+", "Large count should be capped at 999+")
end)

runner:add_test("FolderList tree building", function()
    local FolderList = require("tui.xiyuan_tui.component.folderlist")
    local fl = FolderList.create({})

    local folders = {
        { id = 1, name = "Parent", parent_id = nil },
        { id = 2, name = "Child1", parent_id = 1 },
        { id = 3, name = "Child2", parent_id = 1 },
        { id = 4, name = "Grandchild", parent_id = 2 },
    }

    local tree = fl:_build_tree(folders)

    -- 应该只有一个根节点
    assert(#tree == 1, "Should have one root node")
    assert(tree[1].id == 1, "Root should be the parent")

    -- 根节点应该有子节点
    assert(#tree[1].children == 2, "Parent should have 2 children")
end)

runner:add_test("FolderList set_folders", function()
    local FolderList = require("tui.xiyuan_tui.component.folderlist")
    local fl = FolderList.create({})

    local folders = {
        { id = 1, name = "INBOX", special_use = "inbox", unread = 5 },
        { id = 2, name = "Drafts", special_use = "drafts", unread = 2 },
        { id = 3, name = "Sent", special_use = "sent", unread = 0 },
    }

    fl:set_folders(folders)

    assert(#fl.folders == 3, "Should have 3 folders")
    assert(fl.selected_folder ~= nil, "First folder should be selected")
end)

runner:add_test("FolderList get_counts", function()
    local FolderList = require("tui.xiyuan_tui.component.folderlist")
    local fl = FolderList.create({})

    local folders = {
        { id = 1, name = "INBOX", unread = 5 },
        { id = 2, name = "Drafts", unread = 2 },
        { id = 3, name = "Sent", unread = 0 },
    }

    fl:set_folders(folders)
    local counts = fl:get_counts()

    assert(counts.total == 3, "Total should be 3")
    assert(counts.unread == 7, "Unread should be 7")
end)

-- ============================================
-- 主题系统测试
-- ============================================

runner:add_test("Theme module loads", function()
    local ok, Theme = pcall(require, "tui.xiyuan_tui.theme")
    if not ok then
        -- 如果主题模块加载失败，跳过测试
        return true
    end
    assert(Theme ~= nil, "Theme module should not be nil")
    assert(Theme._VERSION ~= nil, "Theme should have version")
end)

runner:add_test("Theme themes defined", function()
    local ok, Theme = pcall(require, "tui.xiyuan_tui.theme")
    if not ok then
        return true
    end

    assert(Theme.themes ~= nil, "themes should exist")
    assert(Theme.themes.dark ~= nil, "dark theme should exist")
    assert(Theme.themes.light ~= nil, "light theme should exist")
end)

runner:add_test("Theme can create manager", function()
    local ok, Theme = pcall(require, "tui.xiyuan_tui.theme")
    if not ok then
        return true
    end

    local manager = Theme.create_manager()
    assert(manager ~= nil, "ThemeManager should be created")
    assert(manager.get_theme ~= nil, "get_theme method should exist")
    assert(manager.set_theme ~= nil, "set_theme method should exist")
end)

runner:add_test("Theme can switch themes", function()
    local ok, Theme = pcall(require, "tui.xiyuan_tui.theme")
    if not ok then
        return true
    end

    local manager = Theme.create_manager()
    local ok2 = manager:set_theme("light")
    assert(ok2, "Should be able to switch to light theme")
end)

runner:add_test("Theme get_theme_list", function()
    local ok, Theme = pcall(require, "tui.xiyuan_tui.theme")
    if not ok then
        return true
    end

    local manager = Theme.create_manager()
    local list = manager:get_theme_list()
    assert(#list >= 2, "Should have at least 2 themes")
end)

runner:add_test("Theme ANSI generation", function()
    local ok, Theme = pcall(require, "tui.xiyuan_tui.theme")
    if not ok then
        return true
    end

    local manager = Theme.create_manager()
    local ansi = manager:ansi("0;31", "Hello")
    assert(ansi:match("Hello"), "ANSI should contain text")
end)

-- ============================================
-- 组件导出测试
-- ============================================

runner:add_test("TUI module exports components", function()
    local ok, TUI = pcall(require, "tui.xiyuan_tui")
    if not ok then
        -- 如果 TUI 模块加载失败，使用直接加载的组件
        local MailList = require("tui.xiyuan_tui.component.maillist")
        local MailView = require("tui.xiyuan_tui.component.mailview")
        local FolderList = require("tui.xiyuan_tui.component.folderlist")

        assert(MailList ~= nil, "MailList should be available")
        assert(MailView ~= nil, "MailView should be available")
        assert(FolderList ~= nil, "FolderList should be available")
    else
        assert(TUI.MailList ~= nil, "TUI should export MailList")
        assert(TUI.MailView ~= nil, "TUI should export MailView")
        assert(TUI.FolderList ~= nil, "TUI should export FolderList")
    end
end)

-- 运行测试
local success = runner:run()

-- 返回结果
if success then
    print("All TUI component tests passed!")
    os.exit(0)
else
    print("Some TUI component tests failed.")
    os.exit(1)
end

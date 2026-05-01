--[[
XiYuan Tools Test Suite - Phase 4: 邮箱清理向导

汐源邮箱 - 潮汐之源，连接无限
]]

-- 设置 LUA_PATH
package.path = "./src/?.lua;./src/?/init.lua;./src/xiyan/?.lua;./src/xiyan/tools/?.lua;" .. package.path

local Test = require("xiyan.test.XiYuanTest")

-- 加载待测模块
local XiYuanAnalyzer = require("xiyan.tools.XiYuanAnalyzer")
local XiYuanQuota = require("xiyan.tools.XiYuanQuota")
local XiYuanCleanupWizard = require("xiyan.tools.XiYuanCleanupWizard")

------------------------------------------------------------------------------
-- 测试数据生成
------------------------------------------------------------------------------

local function create_test_mails(count, options)
    options = options or {}
    local mails = {}

    for i = 1, count do
        local age_days = options.age_days or math.random(1, 730)
        local size = options.size or math.random(1024, 1024 * 1024 * 10)

        table.insert(mails, {
            id = "mail_" .. i,
            subject = "Test Subject " .. i,
            from = options.from or "sender@example.com",
            to = "me@example.com",
            date = os.time() - (age_days * 24 * 3600),
            size = size,
            folder = options.folder or "INBOX",
            is_read = math.random() > 0.3,
            has_attachments = math.random() > 0.5,
            attachments = math.random() > 0.5 and {
                {filename = "file" .. i .. ".pdf", size = size},
            } or {},
        })
    end

    return mails
end

local function create_mail_with_attachments(id, attachments)
    return {
        id = id,
        subject = "Mail with attachments",
        from = "sender@example.com",
        date = os.time() - (30 * 24 * 3600),
        size = 1024 * 100,
        folder = "INBOX",
        is_read = false,
        has_attachments = true,
        attachments = attachments,
    }
end

------------------------------------------------------------------------------
-- XiYuanAnalyzer Tests
------------------------------------------------------------------------------

local analyzer

Test:suite("XiYuanAnalyzer", function()

    Test:before_each(function()
        analyzer = XiYuanAnalyzer.new({
            large_file_threshold = 5 * 1024 * 1024,  -- 5MB
            old_mail_days = 365,
            unread_threshold_days = 30,
        })
    end)

    --------------------------------------------------------------------------
    -- 基础功能测试
    --------------------------------------------------------------------------

    Test:test("add_mail adds single mail", function(env)
        local mail = {
            id = "test_1",
            subject = "Test",
            from = "test@example.com",
            date = os.time(),
            size = 1024,
            folder = "INBOX",
        }

        local result = analyzer:add_mail(mail)
        env.assert_true(result)
        env.assert_eq(analyzer:count(), 1)
    end)

    Test:test("add_mail rejects mail without id", function(env)
        local mail = {
            subject = "Test",
            from = "test@example.com",
        }

        local result = analyzer:add_mail(mail)
        env.assert_false(result)
    end)

    Test:test("add_mails adds multiple mails", function(env)
        local mails = {
            {id = "1", subject = "A", from = "a@test.com", date = os.time(), size = 100},
            {id = "2", subject = "B", from = "b@test.com", date = os.time(), size = 200},
            {id = "3", subject = "C", from = "c@test.com", date = os.time(), size = 300},
        }

        local count = analyzer:add_mails(mails)
        env.assert_eq(count, 3)
        env.assert_eq(analyzer:count(), 3)
    end)

    Test:test("clear removes all mails", function(env)
        analyzer:add_mails(create_test_mails(10))
        analyzer:clear()
        env.assert_eq(analyzer:count(), 0)
    end)

    --------------------------------------------------------------------------
    -- 存储分析测试
    --------------------------------------------------------------------------

    Test:test("get_storage_report calculates totals", function(env)
        local mails = {
            {id = "1", from = "a@test.com", date = os.time(), size = 1024 * 100, folder = "INBOX"},
            {id = "2", from = "b@test.com", date = os.time(), size = 1024 * 200, folder = "Sent"},
            {id = "3", from = "a@test.com", date = os.time(), size = 1024 * 150, folder = "INBOX"},
        }
        analyzer:add_mails(mails)

        local report = analyzer:get_storage_report()

        env.assert_eq(report.total_count, 3)
        env.assert_true(report.total_size > 0)
        env.assert_not_nil(report.by_folder)
        env.assert_not_nil(report.by_sender)
    end)

    Test:test("get_storage_report groups by folder", function(env)
        local mails = {
            {id = "1", from = "a@test.com", date = os.time(), size = 1000, folder = "INBOX"},
            {id = "2", from = "b@test.com", date = os.time(), size = 2000, folder = "INBOX"},
            {id = "3", from = "c@test.com", date = os.time(), size = 500, folder = "Sent"},
        }
        analyzer:add_mails(mails)

        local report = analyzer:get_storage_report()

        env.assert_true(report.by_folder["INBOX"] > 0)
        env.assert_true(report.by_folder["Sent"] > 0)
    end)

    --------------------------------------------------------------------------
    -- 大文件分析测试
    --------------------------------------------------------------------------

    Test:test("find_large_files finds files above threshold", function(env)
        local mails = {
            {id = "1", subject = "Small", from = "a@test.com", date = os.time(), size = 1024, folder = "INBOX"},
            {id = "2", subject = "Large", from = "b@test.com", date = os.time(), size = 10 * 1024 * 1024, folder = "INBOX"},
            {id = "3", subject = "Huge", from = "c@test.com", date = os.time(), size = 20 * 1024 * 1024, folder = "INBOX"},
        }
        analyzer:add_mails(mails)

        local result = analyzer:find_large_files()

        env.assert_eq(result.type, XiYuanAnalyzer.ANALYSIS_TYPE.LARGE_FILES)
        env.assert_true(result.count >= 2)
        env.assert_true(result.total_size >= 30 * 1024 * 1024)
    end)

    Test:test("find_large_files respects limit", function(env)
        local mails = create_test_mails(20, {size = 15 * 1024 * 1024})
        analyzer:add_mails(mails)

        local result = analyzer:find_large_files(5)

        env.assert_true(#result.items <= 5)
    end)

    Test:test("find_large_files sorts by size descending", function(env)
        local mails = {
            {id = "1", subject = "Small", from = "a@test.com", date = os.time(), size = 5 * 1024 * 1024, folder = "INBOX"},
            {id = "2", subject = "Medium", from = "b@test.com", date = os.time(), size = 10 * 1024 * 1024, folder = "INBOX"},
            {id = "3", subject = "Large", from = "c@test.com", date = os.time(), size = 20 * 1024 * 1024, folder = "INBOX"},
        }
        analyzer:add_mails(mails)

        local result = analyzer:find_large_files()

        if #result.items >= 3 then
            env.assert_true(result.items[1].size >= result.items[2].size)
            env.assert_true(result.items[2].size >= result.items[3].size)
        end
    end)

    --------------------------------------------------------------------------
    -- 旧邮件分析测试
    --------------------------------------------------------------------------

    Test:test("find_old_mail finds old emails", function(env)
        local now = os.time()
        local mails = {
            {id = "1", subject = "New", from = "a@test.com", date = now, size = 1024, folder = "INBOX"},
            {id = "2", subject = "Old", from = "b@test.com", date = now - (400 * 86400), size = 1024, folder = "INBOX"},
            {id = "3", subject = "Very Old", from = "c@test.com", date = now - (500 * 86400), size = 1024, folder = "INBOX"},
        }
        analyzer:add_mails(mails)

        local result = analyzer:find_old_mail(365)

        env.assert_true(result.count >= 2)
    end)

    Test:test("find_old_mail sorts oldest first", function(env)
        local now = os.time()
        local mails = {
            {id = "1", subject = "New", from = "a@test.com", date = now - (400 * 86400), size = 1024, folder = "INBOX"},
            {id = "2", subject = "Old", from = "b@test.com", date = now - (500 * 86400), size = 1024, folder = "INBOX"},
            {id = "3", subject = "Oldest", from = "c@test.com", date = now - (600 * 86400), size = 1024, folder = "INBOX"},
        }
        analyzer:add_mails(mails)

        local result = analyzer:find_old_mail(365)

        if #result.items >= 2 then
            env.assert_true(result.items[1].date <= result.items[2].date)
        end
    end)

    --------------------------------------------------------------------------
    -- 重复附件分析测试
    --------------------------------------------------------------------------

    Test:test("find_duplicate_attachments finds duplicates", function(env)
        local mails = {
            create_mail_with_attachments("1", {
                {filename = "report.pdf", size = 1024 * 100},
            }),
            create_mail_with_attachments("2", {
                {filename = "report.pdf", size = 1024 * 100},
            }),
            create_mail_with_attachments("3", {
                {filename = "other.pdf", size = 1024 * 50},
            }),
        }
        -- 修正日期格式
        for _, mail in ipairs(mails) do
            mail.date = os.time()
        end
        analyzer:add_mails(mails)

        local result = analyzer:find_duplicate_attachments()

        env.assert_true(result.count >= 1)
    end)

    --------------------------------------------------------------------------
    -- 未读邮件分析测试
    --------------------------------------------------------------------------

    Test:test("find_unread_long finds old unread mails", function(env)
        local now = os.time()
        local mails = {
            {id = "1", subject = "Read", from = "a@test.com", date = now - (60 * 86400), size = 1024, folder = "INBOX", is_read = true},
            {id = "2", subject = "Unread Old", from = "b@test.com", date = now - (60 * 86400), size = 1024, folder = "INBOX", is_read = false},
        }
        analyzer:add_mails(mails)

        local result = analyzer:find_unread_long(30)

        env.assert_true(result.count >= 1)
    end)

    --------------------------------------------------------------------------
    -- Newsletter 分析测试
    --------------------------------------------------------------------------

    Test:test("find_newsletter identifies newsletter senders", function(env)
        local mails = {
            {id = "1", subject = "Newsletter 1", from = "news@newsletter.com", date = os.time(), size = 1024, folder = "INBOX"},
            {id = "2", subject = "Newsletter 2", from = "news@newsletter.com", date = os.time(), size = 1024, folder = "INBOX"},
            {id = "3", subject = "Newsletter 3", from = "news@newsletter.com", date = os.time(), size = 1024, folder = "INBOX"},
            {id = "4", subject = "Newsletter 4", from = "news@newsletter.com", date = os.time(), size = 1024, folder = "INBOX"},
            {id = "5", subject = "Newsletter 5", from = "news@newsletter.com", date = os.time(), size = 1024, folder = "INBOX"},
            {id = "6", subject = "Personal", from = "boss@company.com", date = os.time(), size = 1024, folder = "INBOX"},
        }
        analyzer:add_mails(mails)

        local result = analyzer:find_newsletter()

        env.assert_true(result.count >= 5)
    end)

    --------------------------------------------------------------------------
    -- 可归档邮件分析测试
    --------------------------------------------------------------------------

    Test:test("find_archive_candidates excludes archive folder", function(env)
        local now = os.time()
        local mails = {
            {id = "1", subject = "Inbox Old", from = "a@test.com", date = now - (100 * 86400), size = 1024, folder = "INBOX", is_read = true},
            {id = "2", subject = "Archive Old", from = "b@test.com", date = now - (100 * 86400), size = 1024, folder = "Archive", is_read = true},
        }
        analyzer:add_mails(mails)

        local result = analyzer:find_archive_candidates(90)

        -- 应该只包含 INBOX 的邮件
        for _, item in ipairs(result.items or {}) do
            env.assert_ne(item.folder, "Archive")
        end
    end)

    --------------------------------------------------------------------------
    -- 综合分析测试
    --------------------------------------------------------------------------

    Test:test("analyze_all returns all analysis types", function(env)
        local mails = create_test_mails(20)
        analyzer:add_mails(mails)

        local result = analyzer:analyze_all()

        env.assert_not_nil(result.storage)
        env.assert_not_nil(result.large_files)
        env.assert_not_nil(result.old_mail)
        env.assert_not_nil(result.duplicates)
        env.assert_not_nil(result.unread_long)
        env.assert_not_nil(result.newsletter)
        env.assert_not_nil(result.archive_candidates)
    end)

    Test:test("get_summary returns key metrics", function(env)
        local mails = create_test_mails(10)
        analyzer:add_mails(mails)

        local summary = analyzer:get_summary()

        env.assert_not_nil(summary.total_mails)
        env.assert_not_nil(summary.total_size)
        env.assert_not_nil(summary.potential_savings)
    end)

end)

------------------------------------------------------------------------------
-- XiYuanQuota Tests
------------------------------------------------------------------------------

local quota

Test:suite("XiYuanQuota", function()

    Test:before_each(function()
        quota = XiYuanQuota.new({
            total_quota = 1024 * 1024 * 1024,  -- 1GB
            warning_threshold = 0.70,
            critical_threshold = 0.85,
            full_threshold = 0.95,
        })
    end)

    --------------------------------------------------------------------------
    -- 基础功能测试
    --------------------------------------------------------------------------

    Test:test("get_status returns correct level for normal usage", function(env)
        quota:set_usage(500 * 1024 * 1024, 100)  -- 500MB / 1GB = 50%

        local status = quota:get_status()

        env.assert_eq(status.level, XiYuanQuota.LEVEL.NORMAL)
        env.assert_true(status.percentage < 0.70)
    end)

    Test:test("get_status returns warning level", function(env)
        quota:set_usage(750 * 1024 * 1024, 100)  -- 750MB / 1GB = 75%

        local status = quota:get_status()

        env.assert_eq(status.level, XiYuanQuota.LEVEL.WARNING)
    end)

    Test:test("get_status returns critical level", function(env)
        quota:set_usage(900 * 1024 * 1024, 100)  -- 900MB / 1GB = 90%

        local status = quota:get_status()

        env.assert_eq(status.level, XiYuanQuota.LEVEL.CRITICAL)
    end)

    Test:test("get_status returns full level", function(env)
        quota:set_usage(980 * 1024 * 1024, 100)  -- 980MB / 1GB = 98%

        local status = quota:get_status()

        env.assert_eq(status.level, XiYuanQuota.LEVEL.FULL)
    end)

    --------------------------------------------------------------------------
    -- 使用量更新测试
    --------------------------------------------------------------------------

    Test:test("set_usage updates total correctly", function(env)
        quota:set_usage(100 * 1024 * 1024, 50)

        local status = quota:get_status()

        env.assert_eq(status.used, 100 * 1024 * 1024)
        env.assert_eq(status.messages_count, 50)
    end)

    Test:test("add_usage increases usage", function(env)
        quota:set_usage(100 * 1024 * 1024, 50)
        quota:add_usage(50 * 1024 * 1024, 10)

        local status = quota:get_status()

        env.assert_eq(status.used, 150 * 1024 * 1024)
        env.assert_eq(status.messages_count, 60)
    end)

    Test:test("remove_usage decreases usage", function(env)
        quota:set_usage(100 * 1024 * 1024, 50)
        quota:remove_usage(30 * 1024 * 1024, 10)

        local status = quota:get_status()

        env.assert_eq(status.used, 70 * 1024 * 1024)
        env.assert_eq(status.messages_count, 40)
    end)

    Test:test("remove_usage does not go below zero", function(env)
        quota:remove_usage(100 * 1024 * 1024, 100)

        local status = quota:get_status()

        env.assert_true(status.used >= 0)
        env.assert_true(status.messages_count >= 0)
    end)

    --------------------------------------------------------------------------
    -- 文件夹配额测试
    --------------------------------------------------------------------------

    Test:test("get_folder_status tracks folder usage", function(env)
        quota:update_folder_usage("INBOX", 500 * 1024 * 1024, 100)

        local status = quota:get_folder_status("INBOX")

        env.assert_eq(status.name, "INBOX")
        env.assert_eq(status.used, 500 * 1024 * 1024)
    end)

    Test:test("get_all_folder_status returns all folders", function(env)
        quota:update_folder_usage("INBOX", 100, 10)
        quota:update_folder_usage("Sent", 200, 20)

        local folders = quota:get_all_folder_status()

        env.assert_true(#folders >= 2)
    end)

    --------------------------------------------------------------------------
    -- 配额检查测试
    --------------------------------------------------------------------------

    Test:test("can_receive returns true when space available", function(env)
        quota:set_usage(100 * 1024 * 1024, 10)

        local result = quota:can_receive(50 * 1024 * 1024)

        env.assert_true(result)
    end)

    Test:test("can_receive returns false when space insufficient", function(env)
        quota:set_usage(990 * 1024 * 1024, 100)

        local result = quota:can_receive(50 * 1024 * 1024)

        env.assert_false(result)
    end)

    Test:test("check_before_add returns issues when exceeding quota", function(env)
        quota:set_usage(990 * 1024 * 1024, 100)

        local result = quota:check_before_add("INBOX", 50 * 1024 * 1024)

        env.assert_false(result.allowed)
        env.assert_true(#result.issues > 0)
    end)

    --------------------------------------------------------------------------
    -- 格式化测试
    --------------------------------------------------------------------------

    Test:test("format_size formats bytes correctly", function(env)
        local result = XiYuanQuota.format_size(500)
        env.assert_not_nil(string.find(result, "500"))
        env.assert_not_nil(string.find(result, "B"))
        env.assert_not_nil(string.find(XiYuanQuota.format_size(1024), "KB"))
        env.assert_not_nil(string.find(XiYuanQuota.format_size(1024 * 1024), "MB"))
        env.assert_not_nil(string.find(XiYuanQuota.format_size(1024 * 1024 * 1024), "GB"))
    end)

    Test:test("format_percentage formats correctly", function(env)
        env.assert_eq(XiYuanQuota.format_percentage(0.5), "50.0%")
        env.assert_eq(XiYuanQuota.format_percentage(0.123), "12.3%")
    end)

    --------------------------------------------------------------------------
    -- 趋势分析测试
    --------------------------------------------------------------------------

    Test:test("get_trend returns unknown with insufficient history", function(env)
        quota:set_usage(100 * 1024 * 1024, 10)

        local trend = quota:get_trend(7)

        env.assert_eq(trend.trend, "unknown")
    end)

end)

------------------------------------------------------------------------------
-- XiYuanCleanupWizard Tests
------------------------------------------------------------------------------

local wizard
local test_mails

Test:suite("XiYuanCleanupWizard", function()

    Test:before_each(function()
        wizard = XiYuanCleanupWizard.new()

        -- 创建测试邮件
        test_mails = {
            {id = "1", subject = "Old mail", from = "a@test.com", date = os.time() - (400 * 86400), size = 1024 * 100, folder = "INBOX", is_read = true},
            {id = "2", subject = "New mail", from = "b@test.com", date = os.time(), size = 1024 * 50, folder = "INBOX", is_read = false},
            {id = "3", subject = "Large mail", from = "c@test.com", date = os.time(), size = 15 * 1024 * 1024, folder = "INBOX", is_read = true, has_attachments = true, attachments = {{filename = "big.pdf", size = 15 * 1024 * 1024}}},
            {id = "4", subject = "Trash mail", from = "d@test.com", date = os.time(), size = 1024, folder = "Trash", is_read = false},
            {id = "5", subject = "Unread old", from = "e@test.com", date = os.time() - (60 * 86400), size = 1024, folder = "INBOX", is_read = false},
        }
    end)

    --------------------------------------------------------------------------
    -- 会话管理测试
    --------------------------------------------------------------------------

    Test:test("start_session creates new session", function(env)
        local session = wizard:start_session()

        env.assert_not_nil(session)
        env.assert_not_nil(session.id)
        env.assert_eq(session.step, XiYuanCleanupWizard.STEP.WELCOME)
    end)

    Test:test("start_session with preset", function(env)
        local session = wizard:start_session(XiYuanCleanupWizard.PRESET.MONTHLY_MAINTENANCE)

        env.assert_eq(session.preset, XiYuanCleanupWizard.PRESET.MONTHLY_MAINTENANCE)
    end)

    Test:test("get_session returns current session", function(env)
        wizard:start_session()

        local session = wizard:get_session()

        env.assert_not_nil(session)
    end)

    Test:test("end_session clears and returns session", function(env)
        wizard:start_session()

        local session = wizard:end_session()

        env.assert_not_nil(session)
        env.assert_nil(wizard:get_session())
    end)

    --------------------------------------------------------------------------
    -- 预设测试
    --------------------------------------------------------------------------

    Test:test("get_presets returns all presets", function(env)
        local presets = wizard:get_presets()

        env.assert_true(#presets >= 5)

        local preset_ids = {}
        for _, preset in ipairs(presets) do
            preset_ids[preset.id] = true
        end

        env.assert_true(preset_ids[XiYuanCleanupWizard.PRESET.QUICK_CLEAN])
        env.assert_true(preset_ids[XiYuanCleanupWizard.PRESET.MONTHLY_MAINTENANCE])
    end)

    Test:test("get_cleanup_types returns all types", function(env)
        local types = wizard:get_cleanup_types()

        env.assert_true(#types >= 6)
    end)

    --------------------------------------------------------------------------
    -- 分析流程测试
    --------------------------------------------------------------------------

    Test:test("run_analysis completes successfully", function(env)
        wizard:start_session()
        local analysis = wizard:run_analysis(test_mails)

        env.assert_not_nil(analysis)
        env.assert_not_nil(analysis.storage)
        env.assert_not_nil(analysis.results)
    end)

    Test:test("run_analysis sets correct step", function(env)
        wizard:start_session()
        wizard:run_analysis(test_mails)

        local session = wizard:get_session()

        env.assert_eq(session.step, XiYuanCleanupWizard.STEP.RESULTS)
    end)

    --------------------------------------------------------------------------
    -- 选择测试
    --------------------------------------------------------------------------

    Test:test("select_types updates selected types", function(env)
        wizard:start_session()
        wizard:run_analysis(test_mails)

        local result = wizard:select_types({
            XiYuanCleanupWizard.CLEANUP_TYPE.TRASH,
            XiYuanCleanupWizard.CLEANUP_TYPE.LARGE_FILES,
        })

        env.assert_true(result)

        local session = wizard:get_session()
        env.assert_true(#session.selected_types >= 2)
    end)

    Test:test("select_all_of_type selects items", function(env)
        wizard:start_session()
        wizard:run_analysis(test_mails)

        local count = wizard:select_all_of_type(XiYuanCleanupWizard.CLEANUP_TYPE.LARGE_FILES)

        env.assert_true(count > 0)
        env.assert_true(#wizard:get_selected_items() > 0)
    end)

    Test:test("toggle_item toggles selection", function(env)
        wizard:start_session()
        wizard:run_analysis(test_mails)
        wizard:select_all_of_type(XiYuanCleanupWizard.CLEANUP_TYPE.LARGE_FILES)

        local initial_count = #wizard:get_selected_items()
        local first_id = wizard:get_selected_items()[1]

        local selected = wizard:toggle_item(first_id)

        env.assert_false(selected)  -- Should be deselected
        env.assert_true(#wizard:get_selected_items() < initial_count)
    end)

    Test:test("get_selected_summary returns correct stats", function(env)
        wizard:start_session()
        wizard:run_analysis(test_mails)
        wizard:select_all_of_type(XiYuanCleanupWizard.CLEANUP_TYPE.LARGE_FILES)

        local summary = wizard:get_selected_summary()

        env.assert_not_nil(summary)
        env.assert_true(summary.total_count > 0)
        env.assert_true(summary.total_size > 0)
    end)

    --------------------------------------------------------------------------
    -- 操作测试
    --------------------------------------------------------------------------

    Test:test("set_action updates session action", function(env)
        wizard:start_session()

        local result = wizard:set_action(XiYuanCleanupWizard.ACTION.DELETE)

        env.assert_true(result)
        env.assert_eq(wizard:get_session().action, XiYuanCleanupWizard.ACTION.DELETE)
    end)

    Test:test("set_action rejects invalid actions", function(env)
        wizard:start_session()

        local result = wizard:set_action("invalid_action")

        env.assert_false(result)
    end)

    Test:test("get_confirmation_message returns message", function(env)
        wizard:start_session()
        wizard:run_analysis(test_mails)
        wizard:select_all_of_type(XiYuanCleanupWizard.CLEANUP_TYPE.LARGE_FILES)
        wizard:set_action(XiYuanCleanupWizard.ACTION.DELETE)

        local message = wizard:get_confirmation_message()

        env.assert_not_nil(message)
        env.assert_true(#message > 0)
    end)

    Test:test("confirm changes step", function(env)
        wizard:start_session()
        wizard:run_analysis(test_mails)
        wizard:select_all_of_type(XiYuanCleanupWizard.CLEANUP_TYPE.LARGE_FILES)
        wizard:set_action(XiYuanCleanupWizard.ACTION.DELETE)

        local result = wizard:confirm()

        env.assert_true(result)
        env.assert_eq(wizard:get_session().step, XiYuanCleanupWizard.STEP.CONFIRM)
    end)

    Test:test("execute returns result", function(env)
        wizard:start_session()
        wizard:run_analysis(test_mails)
        wizard:select_all_of_type(XiYuanCleanupWizard.CLEANUP_TYPE.LARGE_FILES)
        wizard:set_action(XiYuanCleanupWizard.ACTION.ARCHIVE)
        wizard:confirm()

        local mail_lookup = function(id)
            for _, mail in ipairs(test_mails) do
                if mail.id == id then return mail end
            end
        end

        local result = wizard:execute(mail_lookup)

        env.assert_not_nil(result)
        env.assert_eq(wizard:get_session().step, XiYuanCleanupWizard.STEP.COMPLETE)
    end)

    --------------------------------------------------------------------------
    -- 便捷函数测试
    --------------------------------------------------------------------------

    Test:test("get_cleanup_recommendations returns recommendations", function(env)
        local recommendations = XiYuanCleanupWizard.get_cleanup_recommendations(test_mails)

        env.assert_not_nil(recommendations)
    end)

end)

------------------------------------------------------------------------------
-- 运行测试
------------------------------------------------------------------------------

Test:run()

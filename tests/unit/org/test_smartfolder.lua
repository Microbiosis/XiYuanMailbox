--[[
test_smartfolder.lua - 智能文件夹测试

汐源邮箱 - 潮汐之源，连接无限
]]

-- 设置 LUA_PATH
package.path = "./src/?.lua;./src/?/init.lua;" .. package.path

local Test = require("xiyan.test.XiYuanTest")
local XiYuanSmartFolder = require("xiyan.org.XiYuanSmartFolder")

--=========================================================================
-- XiYuanSmartFolder 测试
--=========================================================================

Test:suite("XiYuanSmartFolder", function()

    ------------------------------------------------------------------------------
    -- 构造函数测试
    ------------------------------------------------------------------------------

    Test:test("new with default options", function(env)
        local folder = XiYuanSmartFolder.new()
        env.assert_not_nil(folder)
        env.assert_not_nil(folder:get_id())
    end)

    Test:test("new with custom options", function(env)
        local folder = XiYuanSmartFolder.new({
            name = "自定义文件夹",
            name_en = "Custom Folder",
            color = "#FF0000",
        })
        env.assert_eq(folder:get_name(), "自定义文件夹")
        env.assert_eq(folder:get_name_en(), "Custom Folder")
        env.assert_eq(folder:get_color(), "#FF0000")
    end)

    Test:test("from_type creates built-in folder", function(env)
        local folder = XiYuanSmartFolder.from_type(XiYuanSmartFolder.TYPE.UNREAD)
        env.assert_not_nil(folder)
        env.assert_eq(folder:get_id(), "unread")
        env.assert_true(folder:is_system())
    end)

    ------------------------------------------------------------------------------
    -- 条件管理测试
    ------------------------------------------------------------------------------

    Test:test("add_condition", function(env)
        local folder = XiYuanSmartFolder.new()
        folder:add_condition({
            field = XiYuanSmartFolder.FIELD.FROM,
            operator = XiYuanSmartFolder.OPERATOR.CONTAINS,
            value = "example.com",
        })
        local conditions = folder:get_conditions()
        env.assert_eq(#conditions, 1)
    end)

    Test:test("remove_condition", function(env)
        local folder = XiYuanSmartFolder.new()
        folder:add_condition({ field = XiYuanSmartFolder.FIELD.FROM, operator = XiYuanSmartFolder.OPERATOR.CONTAINS, value = "a" })
        folder:add_condition({ field = XiYuanSmartFolder.FIELD.SUBJECT, operator = XiYuanSmartFolder.OPERATOR.CONTAINS, value = "b" })
        folder:remove_condition(1)
        local conditions = folder:get_conditions()
        env.assert_eq(#conditions, 1)
    end)

    Test:test("clear_conditions", function(env)
        local folder = XiYuanSmartFolder.new()
        folder:add_condition({ field = XiYuanSmartFolder.FIELD.FROM, operator = XiYuanSmartFolder.OPERATOR.CONTAINS, value = "a" })
        folder:clear_conditions()
        local conditions = folder:get_conditions()
        env.assert_eq(#conditions, 0)
    end)

    Test:test("set_condition_logic", function(env)
        local folder = XiYuanSmartFolder.new()
        folder:set_condition_logic(XiYuanSmartFolder.LOGIC.OR)
        folder:add_condition({ field = XiYuanSmartFolder.FIELD.FROM, operator = XiYuanSmartFolder.OPERATOR.CONTAINS, value = "a" })
        folder:add_condition({ field = XiYuanSmartFolder.FIELD.SUBJECT, operator = XiYuanSmartFolder.OPERATOR.CONTAINS, value = "b" })
        local conditions = folder:get_conditions()
        env.assert_eq(#conditions, 2)
    end)

    ------------------------------------------------------------------------------
    -- 条件匹配测试
    ------------------------------------------------------------------------------

    Test:test("evaluate CONTAINS operator", function(env)
        local folder = XiYuanSmartFolder.new({
            conditions = {
                { field = XiYuanSmartFolder.FIELD.SUBJECT, operator = XiYuanSmartFolder.OPERATOR.CONTAINS, value = "test" }
            }
        })
        local mail = { subject = "This is a test email" }
        env.assert_true(folder:evaluate(mail))
    end)

    Test:test("evaluate NOT_CONTAINS operator", function(env)
        local folder = XiYuanSmartFolder.new({
            conditions = {
                { field = XiYuanSmartFolder.FIELD.SUBJECT, operator = XiYuanSmartFolder.OPERATOR.NOT_CONTAINS, value = "spam" }
            }
        })
        local mail1 = { subject = "Important message" }
        local mail2 = { subject = "Spam message" }
        env.assert_true(folder:evaluate(mail1))
        env.assert_false(folder:evaluate(mail2))
    end)

    Test:test("evaluate EQUALS operator", function(env)
        local folder = XiYuanSmartFolder.new({
            conditions = {
                { field = XiYuanSmartFolder.FIELD.FROM, operator = XiYuanSmartFolder.OPERATOR.EQUALS, value = "test@example.com" }
            }
        })
        local mail1 = { from = "test@example.com" }
        local mail2 = { from = "other@example.com" }
        env.assert_true(folder:evaluate(mail1))
        env.assert_false(folder:evaluate(mail2))
    end)

    Test:test("evaluate STARTS_WITH operator", function(env)
        local folder = XiYuanSmartFolder.new({
            conditions = {
                { field = XiYuanSmartFolder.FIELD.SUBJECT, operator = XiYuanSmartFolder.OPERATOR.STARTS_WITH, value = "Re:" }
            }
        })
        local mail1 = { subject = "Re: Hello" }
        local mail2 = { subject = "Hello" }
        env.assert_true(folder:evaluate(mail1))
        env.assert_false(folder:evaluate(mail2))
    end)

    Test:test("evaluate ENDS_WITH operator", function(env)
        local folder = XiYuanSmartFolder.new({
            conditions = {
                { field = XiYuanSmartFolder.FIELD.SUBJECT, operator = XiYuanSmartFolder.OPERATOR.ENDS_WITH, value = ".pdf" }
            }
        })
        local mail1 = { subject = "Document.pdf" }
        local mail2 = { subject = "Document.doc" }
        env.assert_true(folder:evaluate(mail1))
        env.assert_false(folder:evaluate(mail2))
    end)

    Test:test("evaluate IS_UNREAD operator", function(env)
        local folder = XiYuanSmartFolder.new({
            conditions = {
                { field = XiYuanSmartFolder.FIELD.IS_READ, operator = XiYuanSmartFolder.OPERATOR.IS_UNREAD }
            }
        })
        local mail1 = { is_read = false }
        local mail2 = { is_read = true }
        env.assert_true(folder:evaluate(mail1))
        env.assert_false(folder:evaluate(mail2))
    end)

    Test:test("evaluate IS_STARRED operator", function(env)
        local folder = XiYuanSmartFolder.new({
            conditions = {
                { field = XiYuanSmartFolder.FIELD.IS_STARRED, operator = XiYuanSmartFolder.OPERATOR.IS_STARRED }
            }
        })
        local mail1 = { is_starred = true }
        local mail2 = { is_starred = false }
        env.assert_true(folder:evaluate(mail1))
        env.assert_false(folder:evaluate(mail2))
    end)

    Test:test("evaluate HAS_ATTACHMENT operator", function(env)
        local folder = XiYuanSmartFolder.new({
            conditions = {
                { field = XiYuanSmartFolder.FIELD.HAS_ATTACHMENT, operator = XiYuanSmartFolder.OPERATOR.HAS_ATTACHMENT }
            }
        })
        local mail1 = { attachments = { "file.pdf" } }
        local mail2 = { attachments = {} }
        env.assert_true(folder:evaluate(mail1))
        env.assert_false(folder:evaluate(mail2))
    end)

    Test:test("evaluate GREATER_THAN operator", function(env)
        local folder = XiYuanSmartFolder.new({
            conditions = {
                { field = XiYuanSmartFolder.FIELD.SIZE, operator = XiYuanSmartFolder.OPERATOR.GREATER_THAN, value = 1024 }
            }
        })
        local mail1 = { size = 2048 }
        local mail2 = { size = 512 }
        env.assert_true(folder:evaluate(mail1))
        env.assert_false(folder:evaluate(mail2))
    end)

    Test:test("evaluate AND logic", function(env)
        local folder = XiYuanSmartFolder.new({
            conditions = {
                { field = XiYuanSmartFolder.FIELD.FROM, operator = XiYuanSmartFolder.OPERATOR.CONTAINS, value = "company" },
                { field = XiYuanSmartFolder.FIELD.IS_READ, operator = XiYuanSmartFolder.OPERATOR.IS_UNREAD }
            },
            condition_logic = XiYuanSmartFolder.LOGIC.AND
        })
        local mail1 = { from = "hr@company.com", is_read = false }
        local mail2 = { from = "other.com", is_read = false }
        env.assert_true(folder:evaluate(mail1))
        env.assert_false(folder:evaluate(mail2))
    end)

    Test:test("evaluate OR logic", function(env)
        local folder = XiYuanSmartFolder.new({
            conditions = {
                { field = XiYuanSmartFolder.FIELD.FROM, operator = XiYuanSmartFolder.OPERATOR.CONTAINS, value = "important" },
                { field = XiYuanSmartFolder.FIELD.IS_STARRED, operator = XiYuanSmartFolder.OPERATOR.IS_STARRED }
            },
            condition_logic = XiYuanSmartFolder.LOGIC.OR
        })
        local mail1 = { from = "important@site.com", is_starred = false }
        local mail2 = { from = "normal@site.com", is_starred = true }
        local mail3 = { from = "normal@site.com", is_starred = false }
        env.assert_true(folder:evaluate(mail1))
        env.assert_true(folder:evaluate(mail2))
        env.assert_false(folder:evaluate(mail3))
    end)

    ------------------------------------------------------------------------------
    -- 邮件列表过滤测试
    ------------------------------------------------------------------------------

    Test:test("filter returns matching mails", function(env)
        local folder = XiYuanSmartFolder.new({
            conditions = {
                { field = XiYuanSmartFolder.FIELD.IS_READ, operator = XiYuanSmartFolder.OPERATOR.IS_UNREAD }
            }
        })
        local mails = {
            { id = "1", is_read = false },
            { id = "2", is_read = true },
            { id = "3", is_read = false },
            { id = "4", is_read = true },
        }
        local result = folder:filter(mails)
        env.assert_eq(#result, 2)
    end)

    Test:test("filter with empty conditions returns all", function(env)
        local folder = XiYuanSmartFolder.new()
        local mails = {
            { id = "1" },
            { id = "2" },
            { id = "3" },
        }
        local result = folder:filter(mails)
        env.assert_eq(#result, 3)
    end)

    Test:test("filter with max_results", function(env)
        local folder = XiYuanSmartFolder.new({
            max_results = 2
        })
        local mails = {
            { id = "1" },
            { id = "2" },
            { id = "3" },
            { id = "4" },
        }
        local result = folder:filter(mails)
        env.assert_eq(#result, 2)
    end)

    ------------------------------------------------------------------------------
    -- 内置文件夹测试
    ------------------------------------------------------------------------------

    Test:test("get_built_in_folders returns all built-ins", function(env)
        local folders = XiYuanSmartFolder.get_built_in_folders()
        env.assert_true(#folders > 0)
    end)

    Test:test("built-in unread folder matches unread mails", function(env)
        local folder = XiYuanSmartFolder.from_type(XiYuanSmartFolder.TYPE.UNREAD)
        env.assert_true(folder:evaluate({ is_read = false }))
        env.assert_false(folder:evaluate({ is_read = true }))
    end)

    Test:test("built-in starred folder matches starred mails", function(env)
        local folder = XiYuanSmartFolder.from_type(XiYuanSmartFolder.TYPE.STARRED)
        env.assert_true(folder:evaluate({ is_starred = true }))
        env.assert_false(folder:evaluate({ is_starred = false }))
    end)

    Test:test("built-in attachment folder matches mails with attachments", function(env)
        local folder = XiYuanSmartFolder.from_type(XiYuanSmartFolder.TYPE.ATTACHMENTS)
        env.assert_true(folder:evaluate({ attachments = { "file.pdf" } }))
        env.assert_false(folder:evaluate({ attachments = {} }))
    end)

    ------------------------------------------------------------------------------
    -- 属性测试
    ------------------------------------------------------------------------------

    Test:test("is_system for built-in folder", function(env)
        local folder = XiYuanSmartFolder.from_type(XiYuanSmartFolder.TYPE.UNREAD)
        env.assert_true(folder:is_system())
    end)

    Test:test("is_system for custom folder", function(env)
        local folder = XiYuanSmartFolder.new()
        env.assert_false(folder:is_system())
    end)

    Test:test("set_visible", function(env)
        local folder = XiYuanSmartFolder.new()
        env.assert_true(folder:is_visible())
        folder:set_visible(false)
        env.assert_false(folder:is_visible())
    end)

    Test:test("get_sort_config", function(env)
        local folder = XiYuanSmartFolder.new({
            sort_by = "subject",
            sort_order = "asc"
        })
        local config = folder:get_sort_config()
        env.assert_eq(config.sort_by, "subject")
        env.assert_eq(config.sort_order, "asc")
    end)

    Test:test("set_sort_config", function(env)
        local folder = XiYuanSmartFolder.new()
        folder:set_sort_config({ sort_by = "date", sort_order = "desc" })
        local config = folder:get_sort_config()
        env.assert_eq(config.sort_by, "date")
        env.assert_eq(config.sort_order, "desc")
    end)

    ------------------------------------------------------------------------------
    -- 序列化测试
    ------------------------------------------------------------------------------

    Test:test("serialize and deserialize", function(env)
        local folder = XiYuanSmartFolder.new({
            name = "测试文件夹",
            name_en = "Test Folder",
            color = "#FF0000",
        })
        folder:add_condition({
            field = XiYuanSmartFolder.FIELD.FROM,
            operator = XiYuanSmartFolder.OPERATOR.CONTAINS,
            value = "test.com"
        })

        local data = folder:serialize()
        env.assert_eq(data.name, "测试文件夹")
        env.assert_eq(#data.conditions, 1)

        local restored = XiYuanSmartFolder.deserialize(data)
        env.assert_eq(restored:get_name(), "测试文件夹")
        env.assert_eq(#restored:get_conditions(), 1)
    end)

    ------------------------------------------------------------------------------
    -- 静态方法测试
    ------------------------------------------------------------------------------

    Test:test("get_available_fields", function(env)
        local fields = XiYuanSmartFolder.get_available_fields()
        env.assert_true(#fields > 0)
    end)

    Test:test("get_operators_for_field", function(env)
        local string_ops = XiYuanSmartFolder.get_operators_for_field(XiYuanSmartFolder.FIELD.SUBJECT)
        env.assert_true(#string_ops > 0)
        env.assert_true(string_ops[1] == XiYuanSmartFolder.OPERATOR.CONTAINS)

        local bool_ops = XiYuanSmartFolder.get_operators_for_field(XiYuanSmartFolder.FIELD.IS_READ)
        env.assert_true(#bool_ops > 0)
        env.assert_true(bool_ops[1] == XiYuanSmartFolder.OPERATOR.HAS_ATTACHMENT)
    end)

    ------------------------------------------------------------------------------
    -- 统计测试
    ------------------------------------------------------------------------------

    Test:test("update_stats", function(env)
        local folder = XiYuanSmartFolder.new({
            conditions = {
                { field = XiYuanSmartFolder.FIELD.IS_READ, operator = XiYuanSmartFolder.OPERATOR.IS_UNREAD }
            }
        })
        local mails = {
            { id = "1", is_read = false },
            { id = "2", is_read = true },
            { id = "3", is_read = false },
        }
        folder:update_stats(mails)
        env.assert_eq(folder:get_mail_count(), 2)
        env.assert_eq(folder:get_unread_count(), 2)
    end)

end)

-- 运行测试
Test:run()

return Test

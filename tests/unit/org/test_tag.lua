--[[
test_tag.lua - 标签系统测试

汐源邮箱 - 潮汐之源，连接无限
]]

-- 设置 LUA_PATH
package.path = "./src/?.lua;./src/?/init.lua;" .. package.path

local Test = require("xiyan.test.XiYuanTest")
local XiYuanTag = require("xiyan.org.XiYuanTag")
local XiYuanTagManager = require("xiyan.org.XiYuanTagManager")

--=========================================================================
-- XiYuanTag 测试
--=========================================================================

Test:suite("XiYuanTag", function()

    ------------------------------------------------------------------------------
    -- 构造函数测试
    ------------------------------------------------------------------------------

    Test:test("new with default options", function(env)
        local tag = XiYuanTag.new()
        env.assert_not_nil(tag)
        env.assert_not_nil(tag:get_id())
        env.assert_eq(tag:get_name(), "新建标签")
    end)

    Test:test("new with custom options", function(env)
        local tag = XiYuanTag.new({
            name = "工作",
            name_en = "Work",
            color = "#FF0000",
            icon = "work",
        })
        env.assert_eq(tag:get_name(), "工作")
        env.assert_eq(tag:get_name_en(), "Work")
        env.assert_eq(tag:get_color(), "#FF0000")
        env.assert_eq(tag:get_icon(), "work")
    end)

    Test:test("new with invalid color uses default", function(env)
        local tag = XiYuanTag.new({
            color = "invalid"
        })
        env.assert_eq(tag:get_color(), XiYuanTag.DEFAULT_COLOR)
    end)

    Test:test("from_builtin creates system tag", function(env)
        local tag = XiYuanTag.from_builtin("work")
        env.assert_not_nil(tag)
        env.assert_eq(tag:get_id(), "work")
        env.assert_true(tag:is_system())
    end)

    Test:test("from_builtin returns nil for invalid id", function(env)
        local tag = XiYuanTag.from_builtin("invalid_tag")
        env.assert_nil(tag)
    end)

    ------------------------------------------------------------------------------
    -- 属性测试
    ------------------------------------------------------------------------------

    Test:test("set_name", function(env)
        local tag = XiYuanTag.new()
        tag:set_name("新名称")
        env.assert_eq(tag:get_name(), "新名称")
    end)

    Test:test("system tag cannot change name", function(env)
        local tag = XiYuanTag.from_builtin("work")
        local original = tag:get_name()
        tag:set_name("Changed")
        env.assert_eq(tag:get_name(), original)
    end)

    Test:test("set_color", function(env)
        local tag = XiYuanTag.new()
        tag:set_color("#00FF00")
        env.assert_eq(tag:get_color(), "#00FF00")
    end)

    Test:test("system tag cannot change color", function(env)
        local tag = XiYuanTag.from_builtin("work")
        local original = tag:get_color()
        tag:set_color("#000000")
        env.assert_eq(tag:get_color(), original)
    end)

    Test:test("set_icon", function(env)
        local tag = XiYuanTag.new()
        tag:set_icon("star")
        env.assert_eq(tag:get_icon(), "star")
    end)

    Test:test("set_description", function(env)
        local tag = XiYuanTag.new()
        tag:set_description("这是一个测试标签")
        env.assert_eq(tag:get_description(), "这是一个测试标签")
    end)

    Test:test("set_visible", function(env)
        local tag = XiYuanTag.new()
        env.assert_true(tag:is_visible())
        tag:set_visible(false)
        env.assert_false(tag:is_visible())
    end)

    Test:test("set_parent_id", function(env)
        local tag = XiYuanTag.new()
        tag:set_parent_id("parent_123")
        env.assert_eq(tag:get_parent_id(), "parent_123")
    end)

    Test:test("set_sort_order", function(env)
        local tag = XiYuanTag.new()
        tag:set_sort_order(5)
        env.assert_eq(tag:get_sort_order(), 5)
    end)

    Test:test("set_mail_count", function(env)
        local tag = XiYuanTag.new()
        tag:set_mail_count(10)
        env.assert_eq(tag:get_mail_count(), 10)
    end)

    Test:test("set_unread_count", function(env)
        local tag = XiYuanTag.new()
        tag:set_unread_count(5)
        env.assert_eq(tag:get_unread_count(), 5)
    end)

    ------------------------------------------------------------------------------
    -- 颜色测试
    ------------------------------------------------------------------------------

    Test:test("is_valid_color with valid hex", function(env)
        env.assert_true(XiYuanTag:is_valid_color("#FF0000"))
        env.assert_true(XiYuanTag:is_valid_color("#00FF00"))
        env.assert_true(XiYuanTag:is_valid_color("#0000FF"))
    end)

    Test:test("is_valid_color with predefined color", function(env)
        env.assert_true(XiYuanTag:is_valid_color("RED"))
        env.assert_true(XiYuanTag:is_valid_color("BLUE"))
        env.assert_true(XiYuanTag:is_valid_color("red"))
    end)

    Test:test("is_valid_color with invalid value", function(env)
        env.assert_false(XiYuanTag:is_valid_color("invalid"))
        env.assert_false(XiYuanTag:is_valid_color(nil))
        env.assert_false(XiYuanTag:is_valid_color(123))
    end)

    Test:test("get_text_color returns black for light background", function(env)
        local tag = XiYuanTag.new({ color = "#FFFFFF" })
        env.assert_eq(tag:get_text_color(), "#000000")
    end)

    Test:test("get_text_color returns white for dark background", function(env)
        local tag = XiYuanTag.new({ color = "#000000" })
        env.assert_eq(tag:get_text_color(), "#FFFFFF")
    end)

    Test:test("lighten creates lighter color", function(env)
        local tag = XiYuanTag.new({ color = "#808080" })
        local lighter = tag:lighten(0.3)
        env.assert_not_nil(lighter)
    end)

    Test:test("darken creates darker color", function(env)
        local tag = XiYuanTag.new({ color = "#808080" })
        local darker = tag:darken(0.3)
        env.assert_not_nil(darker)
    end)

    ------------------------------------------------------------------------------
    -- 比较测试
    ------------------------------------------------------------------------------

    Test:test("equals with same tag", function(env)
        local tag1 = XiYuanTag.new({ id = "test_1", name = "Tag 1" })
        local tag2 = XiYuanTag.new({ id = "test_1", name = "Tag 2" })
        env.assert_true(tag1:equals(tag2))
    end)

    Test:test("equals with different tag", function(env)
        local tag1 = XiYuanTag.new({ id = "test_1" })
        local tag2 = XiYuanTag.new({ id = "test_2" })
        env.assert_false(tag1:equals(tag2))
    end)

    Test:test("equals with nil", function(env)
        local tag = XiYuanTag.new()
        env.assert_false(tag:equals(nil))
    end)

    Test:test("matches_name", function(env)
        local tag = XiYuanTag.new({ name = "工作项目", name_en = "Work Project" })
        env.assert_true(tag:matches_name("工作"))
        env.assert_true(tag:matches_name("Work"))
        env.assert_true(tag:matches_name("项目"))
        env.assert_false(tag:matches_name("个人"))
    end)

    Test:test("matches_name with empty pattern", function(env)
        local tag = XiYuanTag.new({ name = "测试" })
        env.assert_true(tag:matches_name(""))
        env.assert_true(tag:matches_name(nil))
    end)

    ------------------------------------------------------------------------------
    -- 显示测试
    ------------------------------------------------------------------------------

    Test:test("get_display_name in Chinese", function(env)
        local tag = XiYuanTag.new({ name = "测试", name_en = "Test" })
        env.assert_eq(tag:get_display_name("zh_CN"), "测试")
    end)

    Test:test("get_display_name in English", function(env)
        local tag = XiYuanTag.new({ name = "测试", name_en = "Test" })
        env.assert_eq(tag:get_display_name("en_US"), "Test")
    end)

    Test:test("get_style", function(env)
        local tag = XiYuanTag.new({ color = "#FF0000", icon = "star" })
        local style = tag:get_style()
        env.assert_eq(style.background_color, "#FF0000")
        env.assert_eq(style.icon, "star")
        env.assert_not_nil(style.text_color)
    end)

    ------------------------------------------------------------------------------
    -- 静态方法测试
    ------------------------------------------------------------------------------

    Test:test("get_all_colors returns list", function(env)
        local colors = XiYuanTag.get_all_colors()
        env.assert_true(#colors > 0)
    end)

    Test:test("get_built_in_tags returns system tags", function(env)
        local tags = XiYuanTag.get_built_in_tags()
        env.assert_true(#tags > 0)
        for _, tag in ipairs(tags) do
            env.assert_true(tag:is_system())
        end
    end)

    Test:test("get_available_icons returns list", function(env)
        local icons = XiYuanTag.get_available_icons()
        env.assert_true(#icons > 0)
    end)

    ------------------------------------------------------------------------------
    -- 序列化测试
    ------------------------------------------------------------------------------

    Test:test("serialize and deserialize", function(env)
        local tag = XiYuanTag.new({
            name = "测试标签",
            name_en = "Test Tag",
            color = "#FF0000",
            icon = "star",
            description = "测试描述",
        })

        local data = tag:serialize()
        env.assert_eq(data.name, "测试标签")
        env.assert_eq(data.color, "#FF0000")

        local restored = XiYuanTag.deserialize(data)
        env.assert_eq(restored:get_name(), "测试标签")
        env.assert_eq(restored:get_color(), "#FF0000")
    end)

end)

--=========================================================================
-- XiYuanTagManager 测试
--=========================================================================

Test:suite("XiYuanTagManager", function()

    local manager

    Test:before_each(function()
        manager = XiYuanTagManager.new({ auto_save = false })
    end)

    ------------------------------------------------------------------------------
    -- 构造函数测试
    ------------------------------------------------------------------------------

    Test:test("new initializes with built-in tags", function(env)
        env.assert_true(#manager:get_all_tags() > 0)
    end)

    ------------------------------------------------------------------------------
    -- 标签生命周期测试
    ------------------------------------------------------------------------------

    Test:test("create_tag", function(env)
        local tag = manager:create_tag({
            name = "新标签",
            name_en = "New Tag",
            color = "#00FF00",
        })
        env.assert_not_nil(tag)
        env.assert_eq(tag:get_name(), "新标签")
    end)

    Test:test("create_tag prevents duplicate names", function(env)
        manager:create_tag({ name = "测试" })
        local tag2 = manager:create_tag({ name = "测试" })
        env.assert_nil(tag2)
    end)

    Test:test("create_tag enforces max limit", function(env)
        local mgr_small = XiYuanTagManager.new({ max_tags = 1, auto_save = false })
        mgr_small:create_tag({ name = "Tag 1" })
        local tag2 = mgr_small:create_tag({ name = "Tag 2" })
        env.assert_nil(tag2)
    end)

    Test:test("get_tag returns existing tag", function(env)
        local created = manager:create_tag({ name = "测试" })
        local retrieved = manager:get_tag(created:get_id())
        env.assert_not_nil(retrieved)
        env.assert_true(retrieved:equals(created))
    end)

    Test:test("get_tag returns nil for non-existent", function(env)
        local tag = manager:get_tag("non_existent_id")
        env.assert_nil(tag)
    end)

    Test:test("get_all_tags includes system tags by default", function(env)
        local tags = manager:get_all_tags()
        local has_system = false
        for _, tag in ipairs(tags) do
            if tag:is_system() then
                has_system = true
                break
            end
        end
        env.assert_true(has_system)
    end)

    Test:test("get_user_tags excludes system tags", function(env)
        local tags = manager:get_user_tags()
        for _, tag in ipairs(tags) do
            env.assert_false(tag:is_system())
        end
    end)

    Test:test("update_tag", function(env)
        local tag = manager:create_tag({ name = "原始名称" })
        local success = manager:update_tag(tag:get_id(), { name = "新名称" })
        env.assert_true(success)
        env.assert_eq(manager:get_tag(tag:get_id()):get_name(), "新名称")
    end)

    Test:test("update_tag prevents duplicate names", function(env)
        manager:create_tag({ name = "标签1" })
        local tag2 = manager:create_tag({ name = "标签2" })
        local success, err = manager:update_tag(tag2:get_id(), { name = "标签1" })
        env.assert_false(success)
        env.assert_eq(err, "Tag name already exists")
    end)

    Test:test("delete_tag removes from manager", function(env)
        local tag = manager:create_tag({ name = "待删除" })
        local id = tag:get_id()
        manager:delete_tag(id)
        env.assert_nil(manager:get_tag(id))
    end)

    Test:test("delete_tag cannot delete system tag", function(env)
        local success, err = manager:delete_tag("work", true)
        env.assert_false(success)
        env.assert_eq(err, "System tags cannot be deleted")
    end)

    Test:test("duplicate_tag creates copy", function(env)
        local original = manager:create_tag({ name = "原始", color = "#FF0000" })
        local copy = manager:duplicate_tag(original:get_id())
        env.assert_not_nil(copy)
        env.assert_ne(copy:get_id(), original:get_id())
        env.assert_not_nil(copy:get_name():match("原始"))
    end)

    Test:test("reorder_tags updates sort order", function(env)
        local tag1 = manager:create_tag({ name = "Tag1" })
        local tag2 = manager:create_tag({ name = "Tag2" })
        manager:reorder_tags({ tag2:get_id(), tag1:get_id() })
        env.assert_eq(manager:get_tag(tag2:get_id()):get_sort_order(), 1)
        env.assert_eq(manager:get_tag(tag1:get_id()):get_sort_order(), 2)
    end)

    ------------------------------------------------------------------------------
    -- 邮件标签关联测试
    ------------------------------------------------------------------------------

    Test:test("add_tag_to_mail", function(env)
        local tag = manager:create_tag({ name = "测试" })
        local success = manager:add_tag_to_mail("mail_1", tag:get_id())
        env.assert_true(success)
        env.assert_true(manager:mail_has_tag("mail_1", tag:get_id()))
    end)

    Test:test("add_tag_to_mail prevents duplicates", function(env)
        local tag = manager:create_tag({ name = "测试" })
        manager:add_tag_to_mail("mail_1", tag:get_id())
        manager:add_tag_to_mail("mail_1", tag:get_id())
        local tags = manager:get_mail_tags("mail_1")
        local count = 0
        for _, t in ipairs(tags) do
            if t:get_id() == tag:get_id() then
                count = count + 1
            end
        end
        env.assert_eq(count, 1)
    end)

    Test:test("remove_tag_from_mail", function(env)
        local tag = manager:create_tag({ name = "测试" })
        manager:add_tag_to_mail("mail_1", tag:get_id())
        manager:remove_tag_from_mail("mail_1", tag:get_id())
        env.assert_false(manager:mail_has_tag("mail_1", tag:get_id()))
    end)

    Test:test("get_mail_tags returns correct tags", function(env)
        local tag1 = manager:create_tag({ name = "Tag1" })
        local tag2 = manager:create_tag({ name = "Tag2" })
        manager:add_tag_to_mail("mail_1", tag1:get_id())
        manager:add_tag_to_mail("mail_1", tag2:get_id())
        local tags = manager:get_mail_tags("mail_1")
        env.assert_eq(#tags, 2)
    end)

    Test:test("clear_mail_tags removes all", function(env)
        local tag1 = manager:create_tag({ name = "Tag1" })
        local tag2 = manager:create_tag({ name = "Tag2" })
        manager:add_tags_to_mail("mail_1", { tag1:get_id(), tag2:get_id() })
        manager:clear_mail_tags("mail_1")
        local tags = manager:get_mail_tags("mail_1")
        env.assert_eq(#tags, 0)
    end)

    Test:test("get_mails_with_tag", function(env)
        local tag = manager:create_tag({ name = "测试" })
        manager:add_tag_to_mail("mail_1", tag:get_id())
        manager:add_tag_to_mail("mail_2", tag:get_id())
        manager:add_tag_to_mail("mail_3", tag:get_id())
        local mail_ids = manager:get_mails_with_tag(tag:get_id())
        env.assert_eq(#mail_ids, 3)
    end)

    ------------------------------------------------------------------------------
    -- 查询测试
    ------------------------------------------------------------------------------

    Test:test("search_tags", function(env)
        manager:create_tag({ name = "工作相关" })
        manager:create_tag({ name = "个人事务" })
        manager:create_tag({ name = "Work Tasks" })
        local results = manager:search_tags("工作")
        env.assert_true(#results >= 1)
    end)

    Test:test("search_tags excludes system when requested", function(env)
        local results = manager:search_tags("work", false)
        for _, tag in ipairs(results) do
            env.assert_false(tag:is_system())
        end
    end)

    ------------------------------------------------------------------------------
    -- 统计测试
    ------------------------------------------------------------------------------

    Test:test("get_stats", function(env)
        manager:create_tag({ name = "Tag1" })
        manager:create_tag({ name = "Tag2" })
        local stats = manager:get_stats()
        env.assert_true(stats.user_tags >= 2)
        env.assert_true(stats.system_tags > 0)
        env.assert_true(stats.total_tags >= 3)
    end)

    ------------------------------------------------------------------------------
    -- 事件测试
    ------------------------------------------------------------------------------

    Test:test("on_tag_created callback", function(env)
        local called = false
        local created_tag = nil
        manager:on_tag_created(function(tag)
            called = true
            created_tag = tag
        end)
        local tag = manager:create_tag({ name = "回调测试" })
        env.assert_true(called)
        env.assert_not_nil(created_tag)
    end)

    Test:test("on_tag_deleted callback", function(env)
        local called = false
        local deleted_tag = nil
        manager:on_tag_deleted(function(tag)
            called = true
            deleted_tag = tag
        end)
        local tag = manager:create_tag({ name = "删除测试" })
        manager:delete_tag(tag:get_id())
        env.assert_true(called)
    end)

    ------------------------------------------------------------------------------
    -- 导入导出测试
    ------------------------------------------------------------------------------

    Test:test("export and import", function(env)
        manager:create_tag({ name = "Export1", color = "#FF0000" })
        manager:create_tag({ name = "Export2", color = "#00FF00" })
        manager:add_tag_to_mail("mail_1", manager:get_user_tags()[1]:get_id())

        local data = manager:export()
        env.assert_true(#data.tags >= 2)

        local new_manager = XiYuanTagManager.new({ auto_save = false })
        new_manager:import(data)
        env.assert_true(#new_manager:get_user_tags() >= 2)
    end)

    Test:test("reset clears all data", function(env)
        manager:create_tag({ name = "Test" })
        manager:add_tag_to_mail("mail_1", manager:get_user_tags()[1]:get_id())
        manager:reset()
        env.assert_eq(#manager:get_user_tags(), 0)
        env.assert_eq(#manager:get_mail_tags("mail_1"), 0)
    end)

end)

-- 运行测试
Test:run()

return Test

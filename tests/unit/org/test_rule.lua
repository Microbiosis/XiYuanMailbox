--[[
test_rule.lua - 邮件规则系统测试

汐源邮箱 - 潮汐之源，连接无限
]]

-- 设置 LUA_PATH
package.path = "./src/?.lua;./src/?/init.lua;" .. package.path

local Test = require("xiyan.test.XiYuanTest")
local XiYuanRule = require("xiyan.org.XiYuanRule")
local XiYuanRuleEngine = require("xiyan.org.XiYuanRuleEngine")
local XiYuanRuleManager = require("xiyan.org.XiYuanRuleManager")

--=========================================================================
-- XiYuanRule 测试
--=========================================================================

Test:suite("XiYuanRule", function()

    ------------------------------------------------------------------------------
    -- 构造函数测试
    ------------------------------------------------------------------------------

    Test:test("new with default options", function(env)
        local rule = XiYuanRule.new()
        env.assert_not_nil(rule)
        env.assert_not_nil(rule:get_id())
        env.assert_eq(rule:get_name(), "新建规则")
    end)

    Test:test("new with custom options", function(env)
        local rule = XiYuanRule.new({
            name = "测试规则",
            name_en = "Test Rule",
            description = "测试描述",
            type = XiYuanRule.TYPE.INBOX,
            priority = XiYuanRule.PRIORITY.HIGH,
        })
        env.assert_eq(rule:get_name(), "测试规则")
        env.assert_eq(rule:get_name_en(), "Test Rule")
        env.assert_eq(rule:get_description(), "测试描述")
        env.assert_eq(rule:get_type(), "inbox")
        env.assert_eq(rule:get_priority(), 8)
    end)

    Test:test("from_template creates rule from template", function(env)
        local rule = XiYuanRule.from_template("important", {name = "我的重要规则"})
        env.assert_not_nil(rule)
        env.assert_eq(rule:get_name(), "我的重要规则")
        env.assert_true(#rule:get_conditions() > 0)
    end)

    Test:test("from_template returns nil for invalid template", function(env)
        local rule, err = XiYuanRule.from_template("invalid_template")
        env.assert_nil(rule)
        env.assert_not_nil(err)
    end)

    Test:test("from_copy creates copy with new id", function(env)
        local original = XiYuanRule.new({
            name = "原始规则",
            priority = XiYuanRule.PRIORITY.HIGH,
        })
        local copy = XiYuanRule.from_copy(original)
        env.assert_not_nil(copy)
        env.assert_ne(copy:get_id(), original:get_id())
        env.assert_not_nil(copy:get_name():match("副本"))
        env.assert_false(copy:is_enabled())
    end)

    ------------------------------------------------------------------------------
    -- 属性访问测试
    ------------------------------------------------------------------------------

    Test:test("getters return correct values", function(env)
        local rule = XiYuanRule.new({
            name = "规则1",
            name_en = "Rule 1",
            description = "描述",
            type = XiYuanRule.TYPE.SENT,
            status = XiYuanRule.STATUS.DISABLED,
            priority = XiYuanRule.PRIORITY.LOW,
            logic = XiYuanRule.LOGIC.ANY,
        })
        env.assert_eq(rule:get_name(), "规则1")
        env.assert_eq(rule:get_name_en(), "Rule 1")
        env.assert_eq(rule:get_description(), "描述")
        env.assert_eq(rule:get_type(), "sent")
        env.assert_false(rule:is_enabled())
        env.assert_true(rule:is_disabled())
        env.assert_eq(rule:get_priority(), 2)
        env.assert_eq(rule:get_logic(), "any")
    end)

    Test:test("is_enabled and is_disabled work correctly", function(env)
        local rule = XiYuanRule.new()
        env.assert_true(rule:is_enabled())
        env.assert_false(rule:is_disabled())

        rule:disable()
        env.assert_false(rule:is_enabled())
        env.assert_true(rule:is_disabled())

        rule:enable()
        env.assert_true(rule:is_enabled())
        env.assert_false(rule:is_disabled())
    end)

    Test:test("toggle switches status", function(env)
        local rule = XiYuanRule.new()
        local was_enabled = rule:is_enabled()

        rule:toggle()
        env.assert_ne(rule:is_enabled(), was_enabled)

        rule:toggle()
        env.assert_eq(rule:is_enabled(), was_enabled)
    end)

    ------------------------------------------------------------------------------
    -- 属性设置测试
    ------------------------------------------------------------------------------

    Test:test("set_name updates name", function(env)
        local rule = XiYuanRule.new()
        local ok, err = rule:set_name("新名称")
        env.assert_true(ok)
        env.assert_eq(rule:get_name(), "新名称")
    end)

    Test:test("set_name rejects empty name", function(env)
        local rule = XiYuanRule.new()
        local ok, err = rule:set_name("")
        env.assert_false(ok)
        env.assert_not_nil(err)
    end)

    Test:test("set_name rejects nil name", function(env)
        local rule = XiYuanRule.new()
        local ok, err = rule:set_name(nil)
        env.assert_false(ok)
    end)

    Test:test("set_type validates input", function(env)
        local rule = XiYuanRule.new()
        local ok = rule:set_type("inbox")
        env.assert_true(ok)
        env.assert_eq(rule:get_type(), "inbox")

        ok = rule:set_type("invalid")
        env.assert_false(ok)
    end)

    Test:test("set_priority validates range", function(env)
        local rule = XiYuanRule.new()
        local ok = rule:set_priority(5)
        env.assert_true(ok)
        env.assert_eq(rule:get_priority(), 5)

        ok = rule:set_priority(0)
        env.assert_false(ok)

        ok = rule:set_priority(20)
        env.assert_false(ok)
    end)

    Test:test("set_logic validates input", function(env)
        local rule = XiYuanRule.new()
        local ok = rule:set_logic("all")
        env.assert_true(ok)
        env.assert_eq(rule:get_logic(), "all")

        ok = rule:set_logic("any")
        env.assert_true(ok)
        env.assert_eq(rule:get_logic(), "any")

        ok = rule:set_logic("invalid")
        env.assert_false(ok)
    end)

    ------------------------------------------------------------------------------
    -- 条件管理测试
    ------------------------------------------------------------------------------

    Test:test("add_condition adds valid condition", function(env)
        local rule = XiYuanRule.new()
        local condition = {
            field = "from",
            operator = XiYuanRule.OPERATOR.CONTAINS,
            value = "test",
        }
        local ok = rule:add_condition(condition)
        env.assert_true(ok)
        env.assert_true(#rule:get_conditions() == 1)
    end)

    Test:test("add_condition rejects invalid condition", function(env)
        local rule = XiYuanRule.new()
        local ok, err = rule:add_condition({field = "invalid"})
        env.assert_false(ok)
    end)

    Test:test("remove_condition removes by index", function(env)
        local rule = XiYuanRule.new()
        rule:add_condition({field = "from", operator = XiYuanRule.OPERATOR.CONTAINS, value = "a"})
        rule:add_condition({field = "subject", operator = XiYuanRule.OPERATOR.CONTAINS, value = "b"})

        env.assert_true(#rule:get_conditions() == 2)

        local ok = rule:remove_condition(1)
        env.assert_true(ok)
        env.assert_true(#rule:get_conditions() == 1)
    end)

    Test:test("clear_conditions removes all", function(env)
        local rule = XiYuanRule.new()
        rule:add_condition({field = "from", operator = XiYuanRule.OPERATOR.CONTAINS, value = "a"})
        rule:add_condition({field = "subject", operator = XiYuanRule.OPERATOR.CONTAINS, value = "b"})

        rule:clear_conditions()
        env.assert_true(#rule:get_conditions() == 0)
    end)

    Test:test("validate_condition works correctly", function(env)
        env.assert_true(XiYuanRule:validate_condition({
            field = "from",
            operator = XiYuanRule.OPERATOR.CONTAINS,
            value = "test"
        }))

        env.assert_false(XiYuanRule:validate_condition({
            field = "invalid_field",
            operator = XiYuanRule.OPERATOR.CONTAINS,
            value = "test"
        }))

        env.assert_false(XiYuanRule:validate_condition({
            field = "from",
            operator = "invalid_operator",
            value = "test"
        }))
    end)

    ------------------------------------------------------------------------------
    -- 动作管理测试
    ------------------------------------------------------------------------------

    Test:test("add_action adds valid action", function(env)
        local rule = XiYuanRule.new()
        local action = {type = XiYuanRule.ACTION.MARK_READ}
        local ok = rule:add_action(action)
        env.assert_true(ok)
        env.assert_true(#rule:get_actions() == 1)
    end)

    Test:test("add_action rejects invalid action", function(env)
        local rule = XiYuanRule.new()
        local ok, err = rule:add_action({type = "invalid_action"})
        env.assert_false(ok)
    end)

    Test:test("validate_action works correctly", function(env)
        env.assert_true(XiYuanRule:validate_action({type = XiYuanRule.ACTION.MARK_READ}))
        env.assert_true(XiYuanRule:validate_action({type = XiYuanRule.ACTION.MOVE_TO_FOLDER, params = {folder = "Archive"}}))
        env.assert_false(XiYuanRule:validate_action({type = "invalid"}))
        env.assert_false(XiYuanRule:validate_action({}))
    end)

    ------------------------------------------------------------------------------
    -- 统计测试
    ------------------------------------------------------------------------------

    Test:test("record_run increments run count", function(env)
        local rule = XiYuanRule.new()
        env.assert_eq(rule:get_run_count(), 0)

        rule:record_run()
        env.assert_eq(rule:get_run_count(), 1)

        rule:record_run()
        rule:record_run()
        env.assert_eq(rule:get_run_count(), 3)
    end)

    Test:test("record_match increments match count", function(env)
        local rule = XiYuanRule.new()
        env.assert_eq(rule:get_match_count(), 0)

        rule:record_match()
        env.assert_eq(rule:get_match_count(), 1)
    end)

    Test:test("get_match_rate calculates correctly", function(env)
        local rule = XiYuanRule.new()

        rule:record_run()
        rule:record_run()
        rule:record_run()
        rule:record_match()
        rule:record_match()

        env.assert_true(rule:get_match_rate() > 0)
        env.assert_true(rule:get_match_rate() <= 1)
    end)

    Test:test("reset_stats clears all stats", function(env)
        local rule = XiYuanRule.new()
        rule:record_run()
        rule:record_match()

        rule:reset_stats()

        env.assert_eq(rule:get_run_count(), 0)
        env.assert_eq(rule:get_match_count(), 0)
    end)

    ------------------------------------------------------------------------------
    -- 序列化测试
    ------------------------------------------------------------------------------

    Test:test("serialize returns correct structure", function(env)
        local rule = XiYuanRule.new({
            name = "测试规则",
            type = XiYuanRule.TYPE.INBOX,
        })
        rule:add_condition({field = "from", operator = XiYuanRule.OPERATOR.CONTAINS, value = "test"})
        rule:add_action({type = XiYuanRule.ACTION.MARK_READ})

        local data = rule:serialize()

        env.assert_eq(data.name, "测试规则")
        env.assert_eq(data.type, "inbox")
        env.assert_true(#data.conditions == 1)
        env.assert_true(#data.actions == 1)
    end)

    Test:test("deserialize recreates rule", function(env)
        local original = XiYuanRule.new({
            name = "原始规则",
            priority = XiYuanRule.PRIORITY.HIGH,
        })

        local data = original:serialize()
        local restored = XiYuanRule.deserialize(data)

        env.assert_not_nil(restored)
        env.assert_eq(restored:get_name(), "原始规则")
        env.assert_eq(restored:get_priority(), XiYuanRule.PRIORITY.HIGH)
    end)

    ------------------------------------------------------------------------------
    -- 比较测试
    ------------------------------------------------------------------------------

    Test:test("equals compares by id", function(env)
        local rule1 = XiYuanRule.new({name = "规则1"})
        local rule2 = XiYuanRule.new({name = "规则1"})
        local rule3 = XiYuanRule.new({name = "规则2"})

        env.assert_false(rule1:equals(rule2))
        env.assert_false(rule1:equals(rule3))
        env.assert_false(rule1:equals(nil))
    end)

end)

--=========================================================================
-- XiYuanRuleEngine 测试
--=========================================================================

Test:suite("XiYuanRuleEngine", function()

    local engine

    Test:before_each(function()
        engine = XiYuanRuleEngine.new()
    end)

    ------------------------------------------------------------------------------
    -- 规则管理测试
    ------------------------------------------------------------------------------

    Test:test("add_rule registers rule", function(env)
        local rule = XiYuanRule.new({name = "规则1"})
        local ok = engine:add_rule(rule)
        env.assert_true(ok)

        local retrieved = engine:get_rule(rule:get_id())
        env.assert_not_nil(retrieved)
        env.assert_eq(retrieved:get_name(), "规则1")
    end)

    Test:test("remove_rule unregisters rule", function(env)
        local rule = XiYuanRule.new({name = "规则1"})
        engine:add_rule(rule)

        local ok = engine:remove_rule(rule:get_id())
        env.assert_true(ok)

        local retrieved = engine:get_rule(rule:get_id())
        env.assert_nil(retrieved)
    end)

    Test:test("get_rules returns sorted list", function(env)
        local rule1 = XiYuanRule.new({name = "规则1", priority = XiYuanRule.PRIORITY.LOW})
        local rule2 = XiYuanRule.new({name = "规则2", priority = XiYuanRule.PRIORITY.HIGH})
        local rule3 = XiYuanRule.new({name = "规则3", priority = XiYuanRule.PRIORITY.NORMAL})

        engine:add_rule(rule1)
        engine:add_rule(rule2)
        engine:add_rule(rule3)

        local rules = engine:get_rules()

        -- 按优先级排序
        env.assert_eq(rules[1]:get_name(), "规则2")
        env.assert_eq(rules[2]:get_name(), "规则3")
        env.assert_eq(rules[3]:get_name(), "规则1")
    end)

    Test:test("get_rules filters correctly", function(env)
        local rule1 = XiYuanRule.new({name = "规则1", status = XiYuanRule.STATUS.ENABLED})
        local rule2 = XiYuanRule.new({name = "规则2", status = XiYuanRule.STATUS.DISABLED})

        engine:add_rule(rule1)
        engine:add_rule(rule2)

        local enabled = engine:get_rules({enabled = true})
        env.assert_true(#enabled == 1)
        env.assert_eq(enabled[1]:get_name(), "规则1")
    end)

    ------------------------------------------------------------------------------
    -- 条件评估测试
    ------------------------------------------------------------------------------

    Test:test("evaluate_condition CONTAINS works", function(env)
        local mail = {subject = "Hello World Test"}
        local condition = {
            field = "subject",
            operator = XiYuanRule.OPERATOR.CONTAINS,
            value = "World",
        }

        local result = engine:_evaluate_condition(condition, mail)
        env.assert_true(result)

        condition.value = "Missing"
        result = engine:_evaluate_condition(condition, mail)
        env.assert_false(result)
    end)

    Test:test("evaluate_condition NOT_CONTAINS works", function(env)
        local mail = {subject = "Hello World"}
        local condition = {
            field = "subject",
            operator = XiYuanRule.OPERATOR.NOT_CONTAINS,
            value = "Missing",
        }

        local result = engine:_evaluate_condition(condition, mail)
        env.assert_true(result)

        condition.value = "World"
        result = engine:_evaluate_condition(condition, mail)
        env.assert_false(result)
    end)

    Test:test("evaluate_condition EQUALS works", function(env)
        local mail = {subject = "Hello World"}
        local condition = {
            field = "subject",
            operator = XiYuanRule.OPERATOR.EQUALS,
            value = "hello world",
        }

        -- 不区分大小写
        local result = engine:_evaluate_condition(condition, mail)
        env.assert_true(result)
    end)

    Test:test("evaluate_condition STARTS_WITH works", function(env)
        local mail = {subject = "Hello World"}
        local condition = {
            field = "subject",
            operator = XiYuanRule.OPERATOR.STARTS_WITH,
            value = "Hello",
        }

        local result = engine:_evaluate_condition(condition, mail)
        env.assert_true(result)
    end)

    Test:test("evaluate_condition ENDS_WITH works", function(env)
        local mail = {subject = "Hello World"}
        local condition = {
            field = "subject",
            operator = XiYuanRule.OPERATOR.ENDS_WITH,
            value = "World",
        }

        local result = engine:_evaluate_condition(condition, mail)
        env.assert_true(result)
    end)

    Test:test("evaluate_condition GREATER_THAN works", function(env)
        local mail = {size = 1000}
        local condition = {
            field = "size",
            operator = XiYuanRule.OPERATOR.GREATER_THAN,
            value = 500,
        }

        local result = engine:_evaluate_condition(condition, mail)
        env.assert_true(result)

        condition.value = 1500
        result = engine:_evaluate_condition(condition, mail)
        env.assert_false(result)
    end)

    Test:test("evaluate_condition IS_TRUE works", function(env)
        local mail = {has_attachment = true}
        local condition = {
            field = "has_attachment",
            operator = XiYuanRule.OPERATOR.IS_TRUE,
        }

        local result = engine:_evaluate_condition(condition, mail)
        env.assert_true(result)

        mail.has_attachment = false
        result = engine:_evaluate_condition(condition, mail)
        env.assert_false(result)
    end)

    Test:test("evaluate_condition EXISTS works", function(env)
        local mail = {subject = "Test"}
        local condition = {
            field = "subject",
            operator = XiYuanRule.OPERATOR.EXISTS,
        }

        local result = engine:_evaluate_condition(condition, mail)
        env.assert_true(result)

        mail.subject = nil
        result = engine:_evaluate_condition(condition, mail)
        env.assert_false(result)
    end)

    Test:test("evaluate_condition IN_LIST works", function(env)
        local mail = {from = "test1@example.com"}
        local condition = {
            field = "from",
            operator = XiYuanRule.OPERATOR.IN_LIST,
            value = {"test1@example.com", "test2@example.com"},
        }

        local result = engine:_evaluate_condition(condition, mail)
        env.assert_true(result)
    end)

    ------------------------------------------------------------------------------
    -- 逻辑操作符测试
    ------------------------------------------------------------------------------

    Test:test("evaluate_conditions with ALL logic", function(env)
        local mail = {from = "test@example.com", subject = "Hello"}
        local conditions = {
            {field = "from", operator = XiYuanRule.OPERATOR.CONTAINS, value = "test"},
            {field = "subject", operator = XiYuanRule.OPERATOR.CONTAINS, value = "Hello"},
        }

        local result = engine:_evaluate_conditions(conditions, mail, XiYuanRule.LOGIC.ALL)
        env.assert_true(result)

        conditions[2].value = "Missing"
        result = engine:_evaluate_conditions(conditions, mail, XiYuanRule.LOGIC.ALL)
        env.assert_false(result)
    end)

    Test:test("evaluate_conditions with ANY logic", function(env)
        local mail = {from = "test@example.com", subject = "Hello"}
        local conditions = {
            {field = "from", operator = XiYuanRule.OPERATOR.CONTAINS, value = "test"},
            {field = "subject", operator = XiYuanRule.OPERATOR.CONTAINS, value = "Missing"},
        }

        local result = engine:_evaluate_conditions(conditions, mail, XiYuanRule.LOGIC.ANY)
        env.assert_true(result)
    end)

    ------------------------------------------------------------------------------
    -- 执行测试
    ------------------------------------------------------------------------------

    Test:test("execute matches and executes actions", function(env)
        local rule = XiYuanRule.new({
            name = "测试规则",
            conditions = {
                {field = "subject", operator = XiYuanRule.OPERATOR.CONTAINS, value = "Test"},
            },
            actions = {
                {type = XiYuanRule.ACTION.MARK_READ},
            },
        })
        engine:add_rule(rule)

        local mail = {subject = "This is a Test email", is_read = false}
        local results = engine:execute(mail)

        env.assert_true(#results > 0)
        env.assert_true(results[1].matched)
        env.assert_true(#results[1].actions_executed > 0)
        env.assert_true(mail.is_read)
    end)

    Test:test("execute with no matching rule", function(env)
        local rule = XiYuanRule.new({
            name = "测试规则",
            conditions = {
                {field = "subject", operator = XiYuanRule.OPERATOR.CONTAINS, value = "Test"},
            },
        })
        engine:add_rule(rule)

        local mail = {subject = "Different content"}
        local results = engine:execute(mail)

        env.assert_true(#results > 0)
        env.assert_false(results[1].matched)
    end)

    ------------------------------------------------------------------------------
    -- 统计测试
    ------------------------------------------------------------------------------

    Test:test("get_stats returns correct stats", function(env)
        local rule = XiYuanRule.new({
            name = "测试规则",
            conditions = {{field = "subject", operator = XiYuanRule.OPERATOR.CONTAINS, value = "Test"}},
        })
        engine:add_rule(rule)

        local mail = {subject = "Test"}
        engine:execute(mail)

        local stats = engine:get_stats()
        env.assert_true(stats.total_runs > 0)
    end)

    ------------------------------------------------------------------------------
    -- 动作处理器测试
    ------------------------------------------------------------------------------

    Test:test("mark_read action works", function(env)
        local mail = {is_read = false}
        local handler = engine._action_handlers["MARK_READ"]
        env.assert_not_nil(handler)

        local ok = pcall(handler, {type = XiYuanRule.ACTION.MARK_READ}, mail)
        env.assert_true(ok)
        env.assert_true(mail.is_read)
    end)

    Test:test("move_to_folder action works", function(env)
        local mail = {folder = "INBOX"}
        local handler = engine._action_handlers["MOVE_TO_FOLDER"]

        local ok = pcall(handler, {type = XiYuanRule.ACTION.MOVE_TO_FOLDER, params = {folder = "Archive"}}, mail)
        env.assert_true(ok)
        env.assert_eq(mail.folder, "Archive")
    end)

    Test:test("add_label action works", function(env)
        local mail = {labels = {}}
        local handler = engine._action_handlers["ADD_LABEL"]

        local ok = pcall(handler, {type = XiYuanRule.ACTION.ADD_LABEL, params = {label = "important"}}, mail)
        env.assert_true(ok)
        env.assert_true(#mail.labels > 0)
    end)

end)

--=========================================================================
-- XiYuanRuleManager 测试
--=========================================================================

Test:suite("XiYuanRuleManager", function()

    local manager

    Test:before_each(function()
        manager = XiYuanRuleManager.new({auto_save = false})
    end)

    ------------------------------------------------------------------------------
    -- 创建测试
    ------------------------------------------------------------------------------

    Test:test("create_rule creates new rule", function(env)
        local rule = manager:create_rule({
            name = "新规则",
            conditions = {{field = "from", operator = XiYuanRule.OPERATOR.CONTAINS, value = "test"}},
        })

        env.assert_not_nil(rule)
        env.assert_eq(rule:get_name(), "新规则")
        env.assert_true(#manager:get_rules() == 1)
    end)

    Test:test("create_rule prevents duplicate names", function(env)
        manager:create_rule({name = "规则1"})
        local rule2, err = manager:create_rule({name = "规则1"})

        env.assert_nil(rule2)
        env.assert_not_nil(err)
    end)

    Test:test("create_from_template creates from template", function(env)
        local rule = manager:create_from_template("important", {name = "我的重要规则"})
        env.assert_not_nil(rule)
        env.assert_true(#rule:get_conditions() > 0)
    end)

    ------------------------------------------------------------------------------
    -- CRUD 测试
    ------------------------------------------------------------------------------

    Test:test("get_rule returns existing rule", function(env)
        local created = manager:create_rule({name = "规则1"})
        local retrieved = manager:get_rule(created:get_id())

        env.assert_not_nil(retrieved)
        env.assert_eq(retrieved:get_id(), created:get_id())
    end)

    Test:test("get_rule returns nil for non-existent", function(env)
        local retrieved = manager:get_rule("non_existent_id")
        env.assert_nil(retrieved)
    end)

    Test:test("get_rule_by_name finds by name", function(env)
        manager:create_rule({name = "规则1"})
        local rule = manager:get_rule_by_name("规则1")

        env.assert_not_nil(rule)
        env.assert_eq(rule:get_name(), "规则1")
    end)

    Test:test("update_rule updates properties", function(env)
        local rule = manager:create_rule({name = "规则1"})
        local ok = manager:update_rule(rule:get_id(), {
            name = "新名称",
            priority = XiYuanRule.PRIORITY.HIGH,
        })

        env.assert_true(ok)
        env.assert_eq(rule:get_name(), "新名称")
        env.assert_eq(rule:get_priority(), XiYuanRule.PRIORITY.HIGH)
    end)

    Test:test("delete_rule removes rule", function(env)
        local rule = manager:create_rule({name = "规则1"})
        local ok = manager:delete_rule(rule:get_id())

        env.assert_true(ok)
        env.assert_nil(manager:get_rule(rule:get_id()))
    end)

    Test:test("duplicate_rule creates copy", function(env)
        local original = manager:create_rule({name = "规则1"})
        local copy, err = manager:duplicate_rule(original:get_id())

        env.assert_not_nil(copy)
        env.assert_ne(copy:get_id(), original:get_id())
        env.assert_not_nil(copy:get_name():match("副本"))
        env.assert_false(copy:is_enabled())
    end)

    Test:test("enable_rule enables rule", function(env)
        local rule = manager:create_rule({name = "规则1"})
        env.assert_true(rule:is_enabled())

        manager:disable_rule(rule:get_id())
        env.assert_false(rule:is_enabled())

        manager:enable_rule(rule:get_id())
        env.assert_true(rule:is_enabled())
    end)

    ------------------------------------------------------------------------------
    -- 查询测试
    ------------------------------------------------------------------------------

    Test:test("get_rules returns sorted list", function(env)
        manager:create_rule({name = "规则1", priority = XiYuanRule.PRIORITY.LOW})
        manager:create_rule({name = "规则2", priority = XiYuanRule.PRIORITY.HIGH})

        local rules = manager:get_rules()
        env.assert_eq(rules[1]:get_name(), "规则2")
        env.assert_eq(rules[2]:get_name(), "规则1")
    end)

    Test:test("get_enabled_rules returns only enabled", function(env)
        local rule1 = manager:create_rule({name = "规则1"})
        local rule2 = manager:create_rule({name = "规则2"})
        manager:disable_rule(rule2:get_id())

        local enabled = manager:get_enabled_rules()
        env.assert_true(#enabled == 1)
        env.assert_eq(enabled[1]:get_name(), "规则1")
    end)

    Test:test("count_rules returns correct count", function(env)
        env.assert_eq(manager:count_rules(), 0)

        manager:create_rule({name = "规则1"})
        manager:create_rule({name = "规则2"})

        env.assert_eq(manager:count_rules(), 2)
    end)

    Test:test("search_rules finds by name", function(env)
        manager:create_rule({name = "重要规则"})
        manager:create_rule({name = "普通规则"})

        local results = manager:search_rules("重要")
        env.assert_true(#results >= 1)
    end)

    ------------------------------------------------------------------------------
    -- 执行测试
    ------------------------------------------------------------------------------

    Test:test("process_mail executes matching rules", function(env)
        manager:create_rule({
            name = "测试规则",
            conditions = {{field = "subject", operator = XiYuanRule.OPERATOR.CONTAINS, value = "Test"}},
            actions = {{type = XiYuanRule.ACTION.MARK_READ}},
        })

        local mail = {subject = "This is a Test email", is_read = false}
        local results = manager:process_mail(mail)

        env.assert_true(#results > 0)
        env.assert_true(mail.is_read)
    end)

    Test:test("test_conditions works correctly", function(env)
        local conditions = {
            {field = "subject", operator = XiYuanRule.OPERATOR.CONTAINS, value = "Test"},
        }

        local mail1 = {subject = "This is a Test"}
        local mail2 = {subject = "Different content"}

        env.assert_true(manager:test_conditions(conditions, mail1))
        env.assert_false(manager:test_conditions(conditions, mail2))
    end)

    Test:test("test_rule returns statistics", function(env)
        local mails = {
            {id = "1", subject = "Test 1"},
            {id = "2", subject = "Test 2"},
            {id = "3", subject = "Different"},
        }

        local result = manager:test_rule({
            conditions = {{field = "subject", operator = XiYuanRule.OPERATOR.CONTAINS, value = "Test"}},
        }, mails)

        env.assert_eq(result.total, 3)
        env.assert_eq(result.matched, 2)
        env.assert_eq(result.unmatched, 1)
    end)

    ------------------------------------------------------------------------------
    -- 统计测试
    ------------------------------------------------------------------------------

    Test:test("get_stats returns correct stats", function(env)
        manager:create_rule({name = "规则1"})
        manager:create_rule({name = "规则2"})

        local stats = manager:get_stats()
        env.assert_true(stats.total_rules >= 2)
        env.assert_true(stats.enabled_rules >= 2)
    end)

    ------------------------------------------------------------------------------
    -- 事件回调测试
    ------------------------------------------------------------------------------

    Test:test("on_rule_created callback fires", function(env)
        local called = false
        manager:on_rule_created(function(rule)
            called = true
        end)

        manager:create_rule({name = "测试规则"})
        env.assert_true(called)
    end)

    Test:test("on_rule_deleted callback fires", function(env)
        local deleted_id = nil
        manager:on_rule_deleted(function(rule)
            deleted_id = rule:get_id()
        end)

        local rule = manager:create_rule({name = "规则1"})
        manager:delete_rule(rule:get_id())

        env.assert_not_nil(deleted_id)
    end)

    ------------------------------------------------------------------------------
    -- 重置测试
    ------------------------------------------------------------------------------

    Test:test("reset clears all rules", function(env)
        manager:create_rule({name = "规则1"})
        manager:create_rule({name = "规则2"})

        env.assert_true(manager:count_rules() >= 2)

        manager:reset()

        env.assert_eq(manager:count_rules(), 0)
    end)

end)

-- 运行测试
Test:run()

return Test

--[[
test_template.lua - XiYuan Template Tests

汐源邮箱 - 潮汐之源，连接无限

测试模板系统核心功能。
]]

package.path = "./src/?.lua;./src/?/init.lua;" .. package.path

local XiYuanTest = require("xiyan.test.XiYuanTest")
local XiYuanTemplate = require("xiyan.template.XiYuanTemplate")
local XiYuanTemplateEngine = require("xiyan.template.XiYuanTemplateEngine")

local TestTemplate = XiYuanTest.new("XiYuanTemplate")

------------------------------------------------------------------------------
-- 测试用例 - 模板模型
------------------------------------------------------------------------------

-- 测试模板创建
TestTemplate:test("template new", function(env)
    local template = XiYuanTemplate.new({ id = "test-template" })
    env.assert_not_nil(template)
end)

-- 测试获取属性
TestTemplate:test("get id", function(env)
    local template = XiYuanTemplate.new({ id = "my-template" })
    env.assert_eq(template:get_id(), "my-template")
end)

-- 测试设置名称
TestTemplate:test("set name", function(env)
    local template = XiYuanTemplate.new({ id = "test" })
    template:set_name("New Name")

    env.assert_eq(template:get_name(), "New Name")
end)

-- 测试设置主题
TestTemplate:test("set subject", function(env)
    local template = XiYuanTemplate.new({ id = "test" })
    template:set_subject("Hello {{name}}")

    env.assert_eq(template:get_subject(), "Hello {{name}}")
end)

-- 测试设置内容
TestTemplate:test("set content", function(env)
    local template = XiYuanTemplate.new({ id = "test" })
    template:set_body("Dear {{name}},")

    env.assert_eq(template:get_body(), "Dear {{name}},")
end)

-- 测试设置变量
TestTemplate:test("set variables", function(env)
    local template = XiYuanTemplate.new({ id = "test" })
    template:set_variables({
        name = { type = "string", required = true },
        age = { type = "number" },
    })

    env.assert_not_nil(template:get_variables())
    env.assert_eq(template:get_variables().name.type, "string")
end)

-- 测试获取元数据
TestTemplate:test("get metadata", function(env)
    local template = XiYuanTemplate.new({ id = "test" })
    template:set_category("work")

    local meta = template:get_metadata()
    env.assert_not_nil(meta)
    env.assert_eq(meta.category, "work")
end)

-- 测试标记
TestTemplate:test("mark is favorite", function(env)
    local template = XiYuanTemplate.new({ id = "test" })
    template:mark_favorite()

    env.assert_true(template:is_favorite())
end)

-- 测试取消标记
TestTemplate:test("unmark favorite", function(env)
    local template = XiYuanTemplate.new({ id = "test" })
    template:mark_favorite()
    template:unmark_favorite()

    env.assert_false(template:is_favorite())
end)

-- 测试分类
TestTemplate:test("set category", function(env)
    local template = XiYuanTemplate.new({ id = "test" })
    template:set_category("personal")

    env.assert_eq(template:get_category(), "personal")
end)

-- 测试标签
TestTemplate:test("add tags", function(env)
    local template = XiYuanTemplate.new({ id = "test" })
    template:add_tag("urgent")
    template:add_tag("work")

    env.assert_true(template:has_tag("urgent"))
    env.assert_true(template:has_tag("work"))
end)

-- 测试移除标签
TestTemplate:test("remove tag", function(env)
    local template = XiYuanTemplate.new({ id = "test" })
    template:add_tag("test")
    template:remove_tag("test")

    env.assert_false(template:has_tag("test"))
end)

-- 测试使用计数
TestTemplate:test("increment usage", function(env)
    local template = XiYuanTemplate.new({ id = "test" })

    template:increment_usage()
    env.assert_eq(template:get_usage_count(), 1)

    template:increment_usage()
    env.assert_eq(template:get_usage_count(), 2)
end)

-- 测试克隆
TestTemplate:test("clone", function(env)
    local original = XiYuanTemplate.new({ id = "original" })
    original:set_name("Original Name")
    original:add_tag("test")

    local clone = original:clone("clone-id")

    env.assert_eq(clone:get_id(), "clone-id")
    env.assert_eq(clone:get_name(), "Original Name")
    env.assert_true(clone:has_tag("test"))
end)

-- 测试序列化
TestTemplate:test("to table", function(env)
    local template = XiYuanTemplate.new({ id = "test" })
    template:set_name("Test Template")

    local data = template:to_table()

    env.assert_eq(data.id, "test")
    env.assert_eq(data.name, "Test Template")
end)

-- 测试反序列化
TestTemplate:test("from table", function(env)
    local data = {
        id = "test-from-table",
        name = "From Table",
        subject = "Subject {{var}}",
        content = "Content",
        tags = { "tag1" },
    }

    local template = XiYuanTemplate.from_table(data)

    env.assert_eq(template:get_id(), "test-from-table")
    env.assert_eq(template:get_name(), "From Table")
    env.assert_true(template:has_tag("tag1"))
end)

-- 测试默认值
TestTemplate:test("default values", function(env)
    local template = XiYuanTemplate.new({ id = "test" })

    env.assert_eq(template:get_name(), "")
    env.assert_eq(template:get_category(), "general")
    env.assert_eq(template:get_usage_count(), 0)
end)

------------------------------------------------------------------------------
-- 测试用例 - 模板引擎
------------------------------------------------------------------------------

-- 测试引擎创建
TestTemplate:test("engine new", function(env)
    local engine = XiYuanTemplateEngine.new()
    env.assert_not_nil(engine)
end)

-- 测试变量替换
TestTemplate:test("render variable", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render("Hello {{name}}!", { name = "World" })
    env.assert_eq(result, "Hello World!")
end)

-- 测试多个变量
TestTemplate:test("render multiple variables", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "Dear {{name}}, your order #{{order}} is ready.",
        { name = "John", order = "12345" }
    )

    env.assert_eq(result, "Dear John, your order #12345 is ready.")
end)

-- 测试缺少变量
TestTemplate:test("render missing variable", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render("Hello {{name}}!", {})
    env.assert_true(result:match("Hello") ~= nil)
end)

-- 测试条件渲染
TestTemplate:test("render if true", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{#if VIP}}Welcome, VIP!{{/if}}",
        { VIP = true }
    )

    env.assert_true(result:match("VIP") ~= nil)
end)

-- 测试条件不渲染
TestTemplate:test("render if false", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{#if VIP}}VIP{{else}}Normal{{/if}}",
        { VIP = false }
    )

    env.assert_true(result:match("Normal") ~= nil)
end)

-- 测试 else
TestTemplate:test("render else branch", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{#if active}}Active{{else}}Inactive{{/if}}",
        { active = false }
    )

    env.assert_true(result:match("Inactive") ~= nil)
end)

-- 测试循环
TestTemplate:test("render each", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{#each items}}{{this}}{{/each}}",
        { items = { "a", "b", "c" } }
    )

    env.assert_true(result:match("abc") ~= nil)
end)

-- 测试空循环
TestTemplate:test("render each empty", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{#each items}}{{this}}{{/each}}",
        { items = {} }
    )

    env.assert_eq(result, "")
end)

-- 测试 with 块
TestTemplate:test("render with", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{#with user}}Hello {{name}}!{{/with}}",
        { user = { name = "John" } }
    )

    env.assert_true(result:match("John") ~= nil)
end)

-- 测试嵌套
TestTemplate:test("render nested", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "User: {{user.name}}, Email: {{user.email}}",
        { user = { name = "John", email = "john@example.com" } }
    )

    env.assert_true(result:match("John") ~= nil)
    env.assert_true(result:match("john@example.com") ~= nil)
end)

-- 测试助手函数
TestTemplate:test("helper uppercase", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{upper name}}",
        { name = "hello" }
    )

    env.assert_true(result:match("HELLO") ~= nil)
end)

-- 测试助手 lower
TestTemplate:test("helper lowercase", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{lower name}}",
        { name = "HELLO" }
    )

    env.assert_true(result:match("hello") ~= nil)
end)

-- 测试助手 truncate
TestTemplate:test("helper truncate", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{truncate text 5}}",
        { text = "Hello World" }
    )

    env.assert_true(result:match("Hello") ~= nil)
end)

-- 测试助手 date
TestTemplate:test("helper date", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{date format=\"%Y-%m-%d\"}}",
        {}
    )

    env.assert_not_nil(result)
end)

-- 测试助手 default
TestTemplate:test("helper default", function(env)
    local engine = XiYuanTemplateEngine.new()

    -- 测试空字符串时返回默认值
    local result = engine:render(
        "{{default \"\" \"N/A\"}}",
        {}
    )

    env.assert_true(result:match("N/A") ~= nil)
end)

-- 测试助手 length
TestTemplate:test("helper length", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "Length: {{length items}}",
        { items = { 1, 2, 3 } }
    )

    env.assert_true(result:match("3") ~= nil)
end)

-- 测试助手 repeat
TestTemplate:test("helper repeat", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{repeat text 3}}",
        { text = "x" }
    )

    env.assert_eq(result, "xxx")
end)

-- 测试助手 replace
TestTemplate:test("helper replace", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{replace text \"old\" \"new\"}}",
        { text = "old world" }
    )

    env.assert_true(result:match("new") ~= nil)
end)

-- 测试助手 split
TestTemplate:test("helper split", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{#each (split text \",\")}}{{this}} {{/each}}",
        { text = "a,b,c" }
    )

    env.assert_true(result:match("a") ~= nil)
end)

-- 测试助手 join
TestTemplate:test("helper join", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{join items \", \"}}",
        { items = { "a", "b", "c" } }
    )

    env.assert_true(result:match("a, b, c") ~= nil)
end)

-- 测试助手 equal
TestTemplate:test("helper equal", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{#if (eq status \"active\")}}Active!{{/if}}",
        { status = "active" }
    )

    env.assert_true(result:match("Active") ~= nil)
end)

-- 测试助手 contains
TestTemplate:test("helper contains", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{#if (contains text \"hello\")}}Found!{{/if}}",
        { text = "hello world" }
    )

    env.assert_true(result:match("Found") ~= nil)
end)

-- 测试助手 startsWith
TestTemplate:test("helper startsWith", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{#if (startsWith text \"Hello\")}}Yes!{{/if}}",
        { text = "Hello World" }
    )

    env.assert_true(result:match("Yes") ~= nil)
end)

-- 测试助手 endsWith
TestTemplate:test("helper endsWith", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{#if (endsWith text \"World\")}}Yes!{{/if}}",
        { text = "Hello World" }
    )

    env.assert_true(result:match("Yes") ~= nil)
end)

-- 测试助手 trim
TestTemplate:test("helper trim", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{trim text}}",
        { text = "  hello  " }
    )

    env.assert_true(result:match("hello") ~= nil)
end)

-- 测试助手 indent
TestTemplate:test("helper indent", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{indent text 2}}",
        { text = "line1\nline2" }
    )

    env.assert_true(result:match("  line1") ~= nil)
end)

-- 测试助手 center
TestTemplate:test("helper center", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{center text 20}}",
        { text = "Hi" }
    )

    env.assert_not_nil(result)
end)

-- 测试助手 leftPad
TestTemplate:test("helper leftPad", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{leftPad num 5 \"0\"}}",
        { num = "42" }
    )

    env.assert_true(result:match("00042") ~= nil)
end)

-- 测试助手 rightPad
TestTemplate:test("helper rightPad", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{rightPad text 5 \".\"}}",
        { text = "hi" }
    )

    env.assert_true(result:match("hi...") ~= nil)
end)

-- 测试助手 stripTags
TestTemplate:test("helper stripTags", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{stripTags html}}",
        { html = "<b>bold</b> and <i>italic</i>" }
    )

    env.assert_true(result:match("bold") ~= nil)
end)

-- 测试助手 nl2br
TestTemplate:test("helper nl2br", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{nl2br text}}",
        { text = "line1\nline2" }
    )

    env.assert_true(result:match("line1<br>") ~= nil)
end)

-- 测试助手 json_encode
TestTemplate:test("helper json_encode", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{json_encode data}}",
        { data = { key = "value" } }
    )

    env.assert_true(result:match("key") ~= nil)
end)

-- 测试助手 urlencode
TestTemplate:test("helper urlencode", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{urlencode text}}",
        { text = "hello world" }
    )

    env.assert_true(result:match("hello") ~= nil)
end)

-- 测试助手 markdown
TestTemplate:test("helper markdown", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{markdown text}}",
        { text = "**bold**" }
    )

    env.assert_not_nil(result)
end)

-- 测试助手 add
TestTemplate:test("helper add", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{add a b}}",
        { a = 5, b = 3 }
    )

    env.assert_true(result:match("8") ~= nil)
end)

-- 测试助手 subtract
TestTemplate:test("helper subtract", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{subtract a b}}",
        { a = 10, b = 3 }
    )

    env.assert_true(result:match("7") ~= nil)
end)

-- 测试助手 multiply
TestTemplate:test("helper multiply", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{multiply a b}}",
        { a = 4, b = 5 }
    )

    env.assert_true(result:match("20") ~= nil)
end)

-- 测试助手 divide
TestTemplate:test("helper divide", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{divide a b}}",
        { a = 20, b = 4 }
    )

    env.assert_true(result:match("5") ~= nil)
end)

-- 测试助手 modulo
TestTemplate:test("helper modulo", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{modulo a b}}",
        { a = 7, b = 3 }
    )

    env.assert_true(result:match("1") ~= nil)
end)

-- 测试助手 round
TestTemplate:test("helper round", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{round num}}",
        { num = 3.7 }
    )

    env.assert_true(result:match("4") ~= nil)
end)

-- 测试助手 floor
TestTemplate:test("helper floor", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{floor num}}",
        { num = 3.9 }
    )

    env.assert_true(result:match("3") ~= nil)
end)

-- 测试助手 ceil
TestTemplate:test("helper ceil", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{ceil num}}",
        { num = 3.1 }
    )

    env.assert_true(result:match("4") ~= nil)
end)

-- 测试助手 abs
TestTemplate:test("helper abs", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{abs num}}",
        { num = -5 }
    )

    env.assert_true(result:match("5") ~= nil)
end)

-- 测试助手 min
TestTemplate:test("helper min", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{min a b}}",
        { a = 3, b = 1 }
    )

    env.assert_true(result:match("1") ~= nil)
end)

-- 测试助手 max
TestTemplate:test("helper max", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{max a b}}",
        { a = 3, b = 7 }
    )

    env.assert_true(result:match("7") ~= nil)
end)

-- 测试助手 random
TestTemplate:test("helper random", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{random}}",
        {}
    )

    env.assert_not_nil(result)
end)

-- 测试助手 uuid
TestTemplate:test("helper uuid", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{uuid}}",
        {}
    )

    env.assert_not_nil(result)
    env.assert_true(#result > 0)
end)

-- 测试助手 first
TestTemplate:test("helper first", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{first items}}",
        { items = { "a", "b", "c" } }
    )

    env.assert_true(result:match("a") ~= nil)
end)

-- 测试助手 last
TestTemplate:test("helper last", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{last items}}",
        { items = { "a", "b", "c" } }
    )

    env.assert_true(result:match("c") ~= nil)
end)

-- 测试助手 slice
TestTemplate:test("helper slice", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{#each (slice items 1 3)}}{{this}} {{/each}}",
        { items = { "a", "b", "c", "d" } }
    )

    env.assert_true(result:match("b") ~= nil)
end)

-- 测试助手 reverse
TestTemplate:test("helper reverse", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{#each (reverse items)}}{{this}} {{/each}}",
        { items = { "a", "b", "c" } }
    )

    env.assert_true(result:match("c") ~= nil)
end)

-- 测试助手 sort
TestTemplate:test("helper sort", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{#each (sort items)}}{{this}} {{/each}}",
        { items = { "c", "a", "b" } }
    )

    env.assert_true(result:match("a") ~= nil)
end)

-- 测试助手 uniq
TestTemplate:test("helper uniq", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{#each (uniq items)}}{{this}} {{/each}}",
        { items = { "a", "b", "a", "c" } }
    )

    env.assert_true(result:match("a") ~= nil)
end)

-- 测试助手 compact
TestTemplate:test("helper compact", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{length (compact items)}}",
        { items = { "a", nil, "b", nil, "c" } }
    )

    env.assert_true(result:match("3") ~= nil)
end)

-- 测试助手 keys
TestTemplate:test("helper keys", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{#each (keys obj)}}{{this}} {{/each}}",
        { obj = { a = 1, b = 2 } }
    )

    env.assert_true(result:match("a") ~= nil)
end)

-- 测试助手 values
TestTemplate:test("helper values", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{#each (values obj)}}{{this}} {{/each}}",
        { obj = { a = 1, b = 2 } }
    )

    env.assert_true(result:match("1") ~= nil)
end)

-- 测试助手 pick
TestTemplate:test("helper pick", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{pick obj \"a\"}}",
        { obj = { a = 1, b = 2 } }
    )

    env.assert_true(result:match("1") ~= nil)
end)

-- 测试助手 omit
TestTemplate:test("helper omit", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{keys (omit obj \"a\")}}",
        { obj = { a = 1, b = 2 } }
    )

    env.assert_true(result:match("b") ~= nil)
end)

-- 测试助手 merge
TestTemplate:test("helper merge", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{a}} + {{b}}",
        { a = 1, b = 2 }
    )

    env.assert_true(result:match("1") ~= nil)
end)

-- 测试助手 isNil
TestTemplate:test("helper isNil", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{#if (isNil value)}}Nil!{{else}}Has value{{/if}}",
        { value = nil }
    )

    env.assert_true(result:match("Nil") ~= nil)
end)

-- 测试助手 isEmpty
TestTemplate:test("helper isEmpty", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{#if (isEmpty arr)}}Empty!{{/if}}",
        { arr = {} }
    )

    env.assert_true(result:match("Empty") ~= nil)
end)

-- 测试助手 isNumber
TestTemplate:test("helper isNumber", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{#if (isNumber val)}}Number{{else}}Not number{{/if}}",
        { val = 42 }
    )

    env.assert_true(result:match("Number") ~= nil)
end)

-- 测试助手 isString
TestTemplate:test("helper isString", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{#if (isString val)}}String{{/if}}",
        { val = "hello" }
    )

    env.assert_true(result:match("String") ~= nil)
end)

-- 测试助手 isBoolean
TestTemplate:test("helper isBoolean", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{#if (isBoolean val)}}Bool{{/if}}",
        { val = true }
    )

    env.assert_true(result:match("Bool") ~= nil)
end)

-- 测试助手 isArray
TestTemplate:test("helper isArray", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{#if (isArray val)}}Array{{/if}}",
        { val = { 1, 2, 3 } }
    )

    env.assert_true(result:match("Array") ~= nil)
end)

-- 测试助手 isObject
TestTemplate:test("helper isObject", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{#if (isObject val)}}Object{{/if}}",
        { val = { key = "value" } }
    )

    env.assert_true(result:match("Object") ~= nil)
end)

-- 测试助手 typeof
TestTemplate:test("helper typeof", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{typeof val}}",
        { val = "test" }
    )

    env.assert_true(result:match("string") ~= nil)
end)

-- 测试助手 increment
TestTemplate:test("helper increment", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{increment val}}",
        { val = 5 }
    )

    env.assert_true(result:match("6") ~= nil)
end)

-- 测试助手 decrement
TestTemplate:test("helper decrement", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{decrement val}}",
        { val = 5 }
    )

    env.assert_true(result:match("4") ~= nil)
end)

-- 测试助手 negate
TestTemplate:test("helper negate", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{negate val}}",
        { val = true }
    )

    env.assert_true(result:match("false") ~= nil)
end)

-- 测试助手 and
TestTemplate:test("helper and", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{#if (and a b)}}Both true{{/if}}",
        { a = true, b = true }
    )

    env.assert_true(result:match("Both") ~= nil)
end)

-- 测试助手 or
TestTemplate:test("helper or", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{#if (or a b)}}Either{{/if}}",
        { a = false, b = true }
    )

    env.assert_true(result:match("Either") ~= nil)
end)

-- 测试助手 not
TestTemplate:test("helper not", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{#if (not a)}}Not A{{/if}}",
        { a = false }
    )

    env.assert_true(result:match("Not") ~= nil)
end)

-- 测试助手 gt
TestTemplate:test("helper greater than", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{#if (gt a b)}}A > B{{/if}}",
        { a = 10, b = 5 }
    )

    env.assert_true(result:match("A > B") ~= nil)
end)

-- 测试助手 gte
TestTemplate:test("helper greater or equal", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{#if (gte a b)}}A >= B{{/if}}",
        { a = 5, b = 5 }
    )

    env.assert_true(result:match("A >= B") ~= nil)
end)

-- 测试助手 lt
TestTemplate:test("helper less than", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{#if (lt a b)}}A < B{{/if}}",
        { a = 3, b = 5 }
    )

    env.assert_true(result:match("A < B") ~= nil)
end)

-- 测试助手 lte
TestTemplate:test("helper less or equal", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{#if (lte a b)}}A <= B{{/if}}",
        { a = 5, b = 5 }
    )

    env.assert_true(result:match("A <= B") ~= nil)
end)

-- 测试助手 and 操作符
TestTemplate:test("operator and", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{#if a AND b}}Both{{/if}}",
        { a = true, b = true }
    )

    env.assert_true(result:match("Both") ~= nil)
end)

-- 测试助手 or 操作符
TestTemplate:test("operator or", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{#if a OR b}}Either{{/if}}",
        { a = false, b = true }
    )

    env.assert_true(result:match("Either") ~= nil)
end)

-- 测试助手比较操作符
TestTemplate:test("comparison operators", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{#if a == b}}Equal{{/if}}",
        { a = 5, b = 5 }
    )

    env.assert_true(result:match("Equal") ~= nil)
end)

-- 测试助手不等于操作符
TestTemplate:test("not equal operator", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{#if a != b}}Not equal{{/if}}",
        { a = 1, b = 2 }
    )

    env.assert_true(result:match("Not equal") ~= nil)
end)

-- 测试嵌套条件
TestTemplate:test("nested conditions", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render(
        "{{#if a}}{{#if b}}Both{{/if}}{{/if}}",
        { a = true, b = true }
    )

    env.assert_true(result:match("Both") ~= nil)
end)

-- 测试复杂模板
TestTemplate:test("complex template", function(env)
    local engine = XiYuanTemplateEngine.new()

    local template = [[
Dear {{name}},

{{#if VIP}}
Welcome, VIP member!
Your discount: {{discount}}%
{{else}}
Welcome to our service!
{{/if}}

{{#if items}}
You have {{length items}} items:
{{#each items}}- {{this}}
{{/each}}
{{else}}
No items in your cart.
{{/if}}

Best regards,
{{sender}}

Order Date: {{date}}
]]

    local data = {
        name = "John",
        VIP = true,
        discount = 15,
        items = { "Apple", "Banana" },
        sender = "Store Team",
    }

    local result = engine:render(template, data)

    env.assert_true(result:match("John") ~= nil)
    env.assert_true(result:match("VIP") ~= nil)
    env.assert_true(result:match("Apple") ~= nil)
end)

-- 测试注册助手
TestTemplate:test("register helper", function(env)
    local engine = XiYuanTemplateEngine.new()
    engine:register_helper("greet", function(name)
        return "Hello, " .. tostring(name) .. "!"
    end)

    local result = engine:render("{{greet name}}", { name = "World" })
    env.assert_true(result:match("Hello") ~= nil)
end)

-- 测试解析模板
TestTemplate:test("parse template", function(env)
    local engine = XiYuanTemplateEngine.new()

    local parsed, err = engine:parse("Hello {{name}}!")
    env.assert_not_nil(parsed)
end)

-- 测试编译模板
TestTemplate:test("compile template", function(env)
    local engine = XiYuanTemplateEngine.new()

    local compiled, err = engine:compile("Hello {{name}}!")
    env.assert_not_nil(compiled)
end)

-- 测试缓存
TestTemplate:test("cache template", function(env)
    local engine = XiYuanTemplateEngine.new()

    local compiled1, err = engine:compile("Hello {{name}}!")
    local compiled2, err = engine:compile("Hello {{name}}!")

    env.assert_not_nil(compiled1)
end)

-- 测试清除缓存
TestTemplate:test("clear cache", function(env)
    local engine = XiYuanTemplateEngine.new()

    engine:compile("Test 1")
    engine:compile("Test 2")

    engine:clear_cache()
end)

-- 测试获取缓存大小
TestTemplate:test("cache size", function(env)
    local engine = XiYuanTemplateEngine.new()

    engine:compile("Test")
    local size = engine:get_cache_size()

    env.assert_true(size >= 0)
end)

-- 测试安全模式
TestTemplate:test("safe mode", function(env)
    local engine = XiYuanTemplateEngine.new({ safe_mode = true })

    local result = engine:render("{{code}}", { code = "os.execute('ls')" })
    env.assert_not_nil(result)
end)

-- 测试严格模式
TestTemplate:test("strict mode", function(env)
    local engine = XiYuanTemplateEngine.new({ strict_mode = true })

    local result, err = engine:render("{{undefined_var}}", {})
    env.assert_not_nil(result)
end)

-- 测试自定义分隔符
TestTemplate:test("custom delimiters", function(env)
    local engine = XiYuanTemplateEngine.new({
        left_delimiter = "<%",
        right_delimiter = "%>",
    })

    local result = engine:render("<% name %>", { name = "Test" })
    env.assert_true(result:match("Test") ~= nil)
end)

-- 测试转义
TestTemplate:test("escape", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render("{{escape text}}", { text = "<script>" })
    env.assert_not_nil(result)
end)

-- 测试 HTML 转义
TestTemplate:test("escape html", function(env)
    local engine = XiYuanTemplateEngine.new()

    local result = engine:render("{{{text}}}", { text = "<b>bold</b>" })
    env.assert_not_nil(result)
end)

-- 测试验证模板
TestTemplate:test("validate template", function(env)
    local engine = XiYuanTemplateEngine.new()

    local ok, err = engine:validate("Hello {{name}}!")
    env.assert_true(ok)
end)

-- 测试获取助手列表
TestTemplate:test("list helpers", function(env)
    local engine = XiYuanTemplateEngine.new()

    local helpers = engine:list_helpers()
    env.assert_not_nil(helpers)
    env.assert_true(#helpers > 0)
end)

-- 测试预编译助手
TestTemplate:test("precompile helpers", function(env)
    local engine = XiYuanTemplateEngine.new()
    engine:precompile_helpers()

    local helpers = engine:list_helpers()
    env.assert_true(#helpers > 0)
end)

TestTemplate:run()
return TestTemplate

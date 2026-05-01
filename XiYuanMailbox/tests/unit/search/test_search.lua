--[[
test_search.lua - XiYuan Search Tests

汐源邮箱 - 潮汐之源，连接无限

测试搜索系统核心功能。
]]

package.path = "./src/?.lua;./src/?/init.lua;" .. package.path

local XiYuanTest = require("xiyan.test.XiYuanTest")
local XiYuanSearchParser = require("xiyan.search.XiYuanSearchParser")
local XiYuanSearchIndex = require("xiyan.search.XiYuanSearchIndex")
local XiYuanSearchEngine = require("xiyan.search.XiYuanSearchEngine")

local TestSearch = XiYuanTest.new("XiYuanSearch")

------------------------------------------------------------------------------
-- 测试用例 - 搜索解析器
------------------------------------------------------------------------------

-- 测试解析器创建
TestSearch:test("parser new", function(env)
    local parser = XiYuanSearchParser.new()
    env.assert_not_nil(parser)
end)

-- 测试空查询
TestSearch:test("parse empty query", function(env)
    local parser = XiYuanSearchParser.new()
    local ast, err = parser:parse("")

    env.assert_not_nil(ast)
    env.assert_eq(ast.type, "all")
end)

-- 测试基础查询
TestSearch:test("parse simple query", function(env)
    local parser = XiYuanSearchParser.new()
    local ast, err = parser:parse("hello")

    env.assert_not_nil(ast)
    env.assert_eq(ast.conditions[1].type, "text")
    env.assert_eq(ast.conditions[1].value, "hello")
end)

-- 测试操作符解析
TestSearch:test("parse operator query", function(env)
    local parser = XiYuanSearchParser.new()
    local ast, err = parser:parse("from:john")

    env.assert_not_nil(ast)
    env.assert_eq(ast.conditions[1].operator, "from")
    env.assert_eq(ast.conditions[1].value, "john")
end)

-- 测试引号字符串
TestSearch:test("parse quoted string", function(env)
    local parser = XiYuanSearchParser.new()
    local ast, err = parser:parse('subject:"hello world"')

    env.assert_not_nil(ast)
    env.assert_eq(ast.conditions[1].value, "hello world")
end)

-- 测试逻辑操作符
TestSearch:test("parse logical and", function(env)
    local parser = XiYuanSearchParser.new()
    local ast, err = parser:parse("from:john subject:report")

    env.assert_not_nil(ast)
    env.assert_eq(#ast.conditions, 2)
end)

-- 测试 NOT 操作符
TestSearch:test("parse negation", function(env)
    local parser = XiYuanSearchParser.new()
    local ast, err = parser:parse("-from:spam")

    env.assert_not_nil(ast)
    env.assert_true(ast.conditions[1].negated)
end)

-- 测试操作符常量
TestSearch:test("operator constants", function(env)
    env.assert_eq(XiYuanSearchParser.OPERATORS.FROM, "from")
    env.assert_eq(XiYuanSearchParser.OPERATORS.TO, "to")
    env.assert_eq(XiYuanSearchParser.OPERATORS.SUBJECT, "subject")
    env.assert_eq(XiYuanSearchParser.OPERATORS.BODY, "body")
    env.assert_eq(XiYuanSearchParser.OPERATORS.UNREAD, "unread")
    env.assert_eq(XiYuanSearchParser.OPERATORS.STARRED, "starred")
    env.assert_eq(XiYuanSearchParser.OPERATORS.HAS_ATTACHMENT, "has_attachment")
end)

-- 测试生成 SQL
TestSearch:test("to sql", function(env)
    local parser = XiYuanSearchParser.new()
    local ast, err = parser:parse("from:john")

    local sql, params = parser:to_sql(ast)
    env.assert_not_nil(sql)
    env.assert_true(sql:match("from") ~= nil)
end)

-- 测试描述生成
TestSearch:test("describe query", function(env)
    local parser = XiYuanSearchParser.new()
    local ast, err = parser:parse("from:john")

    local desc = parser:describe(ast)
    env.assert_not_nil(desc)
end)

-- 测试验证
TestSearch:test("validate query", function(env)
    local parser = XiYuanSearchParser.new()
    local ok, err = parser:validate("from:john")

    env.assert_true(ok)
end)

------------------------------------------------------------------------------
-- 测试用例 - 搜索索引
------------------------------------------------------------------------------

-- 测试索引创建
TestSearch:test("index new", function(env)
    local index = XiYuanSearchIndex.new()
    env.assert_not_nil(index)
end)

-- 测试初始化
TestSearch:test("index init", function(env)
    local index = XiYuanSearchIndex.new()
    local ok, err = index:init()

    env.assert_true(ok)
end)

-- 测试添加文档
TestSearch:test("add document", function(env)
    local index = XiYuanSearchIndex.new()
    index:init()

    local doc = {
        subject = "Test Email",
        body = "This is a test email body",
        from = "test@example.com",
    }

    local ok, err = index:add_document("doc1", doc)
    env.assert_true(ok)
end)

-- 测试搜索文档
TestSearch:test("search document", function(env)
    local index = XiYuanSearchIndex.new()
    index:init()

    index:add_document("doc1", {
        subject = "Test Email",
        body = "Hello world",
        from = "test@example.com",
    })

    local results = index:search("test")

    env.assert_not_nil(results)
    env.assert_true(results.total > 0)
end)

-- 测试搜索结果
TestSearch:test("search results structure", function(env)
    local index = XiYuanSearchIndex.new()
    index:init()

    index:add_document("doc1", {
        subject = "Meeting Notes",
        body = "Project discussion",
        from = "boss@example.com",
    })

    local results = index:search("meeting")

    env.assert_not_nil(results.results)
    env.assert_not_nil(results.total)
    env.assert_not_nil(results.query)
end)

-- 测试移除文档
TestSearch:test("remove document", function(env)
    local index = XiYuanSearchIndex.new()
    index:init()

    index:add_document("doc1", {
        subject = "Test",
        body = "Body",
    })

    local ok, err = index:remove_document("doc1")
    env.assert_true(ok)
end)

-- 测试获取统计
TestSearch:test("get stats", function(env)
    local index = XiYuanSearchIndex.new()
    index:init()

    index:add_document("doc1", { subject = "Test" })

    local stats = index:get_stats()
    env.assert_not_nil(stats)
    env.assert_eq(stats.document_count, 1)
end)

-- 测试获取状态
TestSearch:test("get status", function(env)
    local index = XiYuanSearchIndex.new()
    index:init()

    local status = index:get_status()
    env.assert_eq(status, XiYuanSearchIndex.STATUS.IDLE)
end)

-- 测试分词器常量
TestSearch:test("tokenizer constants", function(env)
    env.assert_eq(XiYuanSearchIndex.TOKENIZERS.SIMPLE, "simple")
    env.assert_eq(XiYuanSearchIndex.TOKENIZERS.UNICODE, "unicode")
    env.assert_eq(XiYuanSearchIndex.TOKENIZERS.ALPHA, "alpha")
end)

------------------------------------------------------------------------------
-- 测试用例 - 搜索引擎
------------------------------------------------------------------------------

-- 测试引擎创建
TestSearch:test("engine new", function(env)
    local engine = XiYuanSearchEngine.new()
    env.assert_not_nil(engine)
end)

-- 测试搜索
TestSearch:test("search", function(env)
    local engine = XiYuanSearchEngine.new()
    engine:index_document("doc1", {
        subject = "Hello World",
        body = "This is a test email",
        from = "test@example.com",
    })

    local results, err = engine:search("hello")
    env.assert_not_nil(results)
    env.assert_not_nil(results.results)
end)

-- 测试索引文档
TestSearch:test("index document", function(env)
    local engine = XiYuanSearchEngine.new()

    local ok, err = engine:index_document("doc1", {
        subject = "Test",
        body = "Body",
    })

    env.assert_true(ok)
end)

-- 测试移除文档索引
TestSearch:test("remove document index", function(env)
    local engine = XiYuanSearchEngine.new()
    engine:index_document("doc1", { subject = "Test" })

    local ok, err = engine:remove_document("doc1")
    env.assert_true(ok)
end)

-- 测试保存搜索
TestSearch:test("save search", function(env)
    local engine = XiYuanSearchEngine.new()

    local ok, err = engine:save_search("my-search", "from:john", {})
    env.assert_true(ok)
end)

-- 测试获取保存的搜索
TestSearch:test("get saved search", function(env)
    local engine = XiYuanSearchEngine.new()
    engine:save_search("test", "from:john", {})

    local saved = engine:get_saved_search("test")
    env.assert_not_nil(saved)
    env.assert_eq(saved.query, "from:john")
end)

-- 测试列出保存的搜索
TestSearch:test("list saved searches", function(env)
    local engine = XiYuanSearchEngine.new()
    engine:save_search("search1", "from:a", {})
    engine:save_search("search2", "from:b", {})

    local list = engine:list_saved_searches()
    env.assert_eq(#list, 2)
end)

-- 测试删除保存的搜索
TestSearch:test("delete saved search", function(env)
    local engine = XiYuanSearchEngine.new()
    engine:save_search("test", "from:john", {})

    local ok = engine:delete_saved_search("test")
    env.assert_true(ok)

    local saved = engine:get_saved_search("test")
    env.assert_nil(saved)
end)

-- 测试搜索建议
TestSearch:test("suggest", function(env)
    local engine = XiYuanSearchEngine.new()
    engine:index_document("doc1", { subject = "test document" })

    local suggestions = engine:suggest("te")
    env.assert_not_nil(suggestions)
end)

-- 测试语法帮助
TestSearch:test("syntax help", function(env)
    local engine = XiYuanSearchEngine.new()

    local help = engine:get_syntax_help()
    env.assert_not_nil(help)
    env.assert_not_nil(help.operators)
    env.assert_not_nil(help.examples)
end)

-- 测试模式常量
TestSearch:test("mode constants", function(env)
    env.assert_eq(XiYuanSearchEngine.MODE.FULLTEXT, "fulltext")
    env.assert_eq(XiYuanSearchEngine.MODE.STRUCTURED, "structured")
    env.assert_eq(XiYuanSearchEngine.MODE.HYBRID, "hybrid")
end)

-- 测试排序常量
TestSearch:test("sort constants", function(env)
    env.assert_eq(XiYuanSearchEngine.SORT.RELEVANCE, "relevance")
    env.assert_eq(XiYuanSearchEngine.SORT.DATE_DESC, "date_desc")
    env.assert_eq(XiYuanSearchEngine.SORT.DATE_ASC, "date_asc")
end)

-- 测试验证查询
TestSearch:test("validate", function(env)
    local engine = XiYuanSearchEngine.new()

    local ok, err = engine:validate("from:john")
    env.assert_true(ok)
end)

-- 测试获取索引统计
TestSearch:test("get index stats", function(env)
    local engine = XiYuanSearchEngine.new()
    engine:index_document("doc1", { subject = "Test" })

    local stats = engine:get_index_stats()
    env.assert_not_nil(stats)
end)

TestSearch:run()
return TestSearch

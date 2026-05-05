--[[
test_spell.lua - XiYuan Spell Tests

汐源邮箱 - 潮汐之源，连接无限

测试拼写检查系统核心功能。
]]

package.path = "./src/?.lua;./src/?/init.lua;" .. package.path

local XiYuanTest = require("xiyan.test.XiYuanTest")
local XiYuanDictionary = require("xiyan.spell.XiYuanDictionary")
local XiYuanSpellChecker = require("xiyan.spell.XiYuanSpellChecker")

local TestSpell = XiYuanTest.new("XiYuanSpell")

------------------------------------------------------------------------------
-- 测试用例 - 词典管理
------------------------------------------------------------------------------

-- 测试词典创建
TestSpell:test("dictionary new", function(env)
    local dict = XiYuanDictionary.new("en")
    env.assert_not_nil(dict)
end)

-- 测试获取语言
TestSpell:test("get language", function(env)
    local dict = XiYuanDictionary.new("en")
    env.assert_eq(dict:get_language(), "en")
end)

-- 测试添加单词
TestSpell:test("add word", function(env)
    local dict = XiYuanDictionary.new("en")

    local ok, err = dict:add_word("testword")
    env.assert_true(ok)
end)

-- 测试移除单词
TestSpell:test("remove word", function(env)
    local dict = XiYuanDictionary.new("en")
    dict:add_word("testword")

    local ok, err = dict:remove_word("testword")
    env.assert_true(ok)
end)

-- 测试检查单词
TestSpell:test("has word", function(env)
    local dict = XiYuanDictionary.new("en")
    dict:add_word("hello")

    env.assert_true(dict:has_word("hello"))
    env.assert_false(dict:has_word("xyz"))
end)

-- 测试单词数量
TestSpell:test("word count", function(env)
    local dict = XiYuanDictionary.new({ language = "en", clear = true })
    dict:add_word("word1")
    dict:add_word("word2")

    env.assert_eq(dict:get_word_count(), 2)
end)

-- 测试列出单词
TestSpell:test("list words", function(env)
    local dict = XiYuanDictionary.new("en")
    dict:add_word("apple")
    dict:add_word("banana")

    local words = dict:list_words()
    env.assert_eq(#words, 2)
end)

-- 测试用户词典
TestSpell:test("add to user dictionary", function(env)
    local dict = XiYuanDictionary.new("en")

    local ok, err = dict:add_to_user_dict("customword")
    env.assert_true(ok)
end)

-- 测试用户词典检查
TestSpell:test("check user dictionary", function(env)
    local dict = XiYuanDictionary.new("en")
    dict:add_to_user_dict("mispelled")

    env.assert_true(dict:is_in_user_dict("mispelled"))
end)

-- 测试从用户词典移除
TestSpell:test("remove from user dictionary", function(env)
    local dict = XiYuanDictionary.new("en")
    dict:add_to_user_dict("tempword")

    local ok, err = dict:remove_from_user_dict("tempword")
    env.assert_true(ok)
end)

-- 测试忽略单词
TestSpell:test("ignore word", function(env)
    local dict = XiYuanDictionary.new("en")

    dict:ignore_word("teh")
    env.assert_true(dict:is_ignored("teh"))
end)

-- 测试取消忽略
TestSpell:test("unignore word", function(env)
    local dict = XiYuanDictionary.new("en")
    dict:ignore_word("teh")
    dict:unignore_word("teh")

    env.assert_false(dict:is_ignored("teh"))
end)

-- 测试自动修复
TestSpell:test("add autocorrect", function(env)
    local dict = XiYuanDictionary.new("en")

    local ok, err = dict:add_autocorrect("teh", "the")
    env.assert_true(ok)
end)

-- 测试获取自动修复
TestSpell:test("get autocorrect", function(env)
    local dict = XiYuanDictionary.new("en")
    dict:add_autocorrect("teh", "the")

    env.assert_eq(dict:get_autocorrect("teh"), "the")
end)

-- 测试移除自动修复
TestSpell:test("remove autocorrect", function(env)
    local dict = XiYuanDictionary.new("en")
    dict:add_autocorrect("teh", "the")

    local ok, err = dict:remove_autocorrect("teh")
    env.assert_true(ok)
end)

-- 测试导出词典
TestSpell:test("export dictionary", function(env)
    local dict = XiYuanDictionary.new("en")
    dict:add_word("hello")
    dict:add_word("world")

    local words = dict:export()
    env.assert_true(#words >= 2)
end)

-- 测试获取信息
TestSpell:test("get info", function(env)
    local dict = XiYuanDictionary.new("en")
    dict:add_word("test")

    local info = dict:get_info()
    env.assert_not_nil(info)
    env.assert_eq(info.language, "en")
end)

-- 测试获取忽略列表
TestSpell:test("get ignore list", function(env)
    local dict = XiYuanDictionary.new("en")
    dict:ignore_word("teh")
    dict:ignore_word("recieve")

    local ignored = dict:get_ignore_list()
    env.assert_eq(#ignored, 2)
end)

-- 测试获取自动修复列表
TestSpell:test("get autocorrect list", function(env)
    local dict = XiYuanDictionary.new("en")
    dict:add_autocorrect("teh", "the")
    dict:add_autocorrect(" recieve", "receive")

    local list = dict:get_autocorrect_list()
    env.assert_eq(#list, 2)
end)

-- 测试清空用户词典
TestSpell:test("clear user dictionary", function(env)
    local dict = XiYuanDictionary.new("en")
    dict:add_to_user_dict("word1")
    dict:add_to_user_dict("word2")

    dict:clear_user_dict()
    env.assert_eq(dict:get_word_count(), 0)
end)

-- 测试清空忽略列表
TestSpell:test("clear ignore list", function(env)
    local dict = XiYuanDictionary.new("en")
    dict:ignore_word("teh")

    dict:clear_ignore_list()
    env.assert_false(dict:is_ignored("teh"))
end)

-- 测试大小写不敏感
TestSpell:test("case insensitive", function(env)
    local dict = XiYuanDictionary.new("en")
    dict:add_word("Hello")

    env.assert_true(dict:has_word("hello"))
    env.assert_true(dict:has_word("HELLO"))
    env.assert_true(dict:has_word("HeLLo"))
end)

-- 测试清理
TestSpell:test("cleanup", function(env)
    local dict = XiYuanDictionary.new("en")
    dict:add_word("test")

    dict:cleanup()

    env.assert_not_nil(dict)
end)

------------------------------------------------------------------------------
-- 测试用例 - 拼写检查器
------------------------------------------------------------------------------

-- 测试检查器创建
TestSpell:test("checker new", function(env)
    local checker = XiYuanSpellChecker.new()
    env.assert_not_nil(checker)
end)

-- 测试初始化
TestSpell:test("checker init", function(env)
    local checker = XiYuanSpellChecker.new()
    local ok, err = checker:init()

    env.assert_true(ok)
end)

-- 测试检查单词 - 正确
TestSpell:test("check correct word", function(env)
    local checker = XiYuanSpellChecker.new()
    checker:init()

    local ok, err = checker:check_word("hello")
    env.assert_true(ok)
end)

-- 测试检查单词 - 错误
TestSpell:test("check incorrect word", function(env)
    local checker = XiYuanSpellChecker.new()
    checker:init()

    local ok, err = checker:check_word("xyzabc123")
    env.assert_false(ok)
end)

-- 测试检查文本
TestSpell:test("check text", function(env)
    local checker = XiYuanSpellChecker.new()
    checker:init()

    local errors = checker:check_text("This is a test")
    env.assert_not_nil(errors)
end)

-- 测试检查结果结构
TestSpell:test("check text result", function(env)
    local checker = XiYuanSpellChecker.new()
    checker:init()

    local result = checker:check_text("Hello world")

    env.assert_not_nil(result.errors)
    env.assert_not_nil(result.suggestions)
    env.assert_not_nil(result.text)
end)

-- 测试获取建议
TestSpell:test("get suggestions", function(env)
    local checker = XiYuanSpellChecker.new()
    checker:init()

    local suggestions = checker:get_suggestions("teh")
    env.assert_not_nil(suggestions)
end)

-- 测试建议排序
TestSpell:test("suggestions sorted", function(env)
    local checker = XiYuanSpellChecker.new()
    checker:init()

    local suggestions = checker:get_suggestions("teh")

    if #suggestions > 0 then
        env.assert_not_nil(suggestions[1].word)
        env.assert_not_nil(suggestions[1].distance)
    end
end)

-- 测试添加单词到词典
TestSpell:test("add to dictionary", function(env)
    local checker = XiYuanSpellChecker.new()
    checker:init()

    local ok, err = checker:add_to_dictionary("customword")
    env.assert_true(ok)
end)

-- 测试忽略单词
TestSpell:test("ignore in text", function(env)
    local checker = XiYuanSpellChecker.new()
    checker:init()

    checker:ignore_word("teh")
    local ok = checker:check_word("teh")

    env.assert_true(ok)
end)

-- 测试自动修复
TestSpell:test("autocorrect text", function(env)
    local checker = XiYuanSpellChecker.new()
    checker:init()

    checker:add_autocorrect("teh", "the")
    local corrected = checker:autocorrect_text("teh quick brown fox")

    env.assert_true(corrected:match("the") ~= nil)
end)

-- 测试获取自动修复词
TestSpell:test("get autocorrect words", function(env)
    local checker = XiYuanSpellChecker.new()
    checker:init()

    checker:add_autocorrect("teh", "the")
    checker:add_autocorrect("recieve", "receive")

    local words = checker:get_autocorrect_words()
    env.assert_eq(#words, 2)
end)

-- 测试检查模式
TestSpell:test("set check mode", function(env)
    local checker = XiYuanSpellChecker.new()
    checker:init()

    checker:set_check_mode(XiYuanSpellChecker.MODE.STRICT)

    local mode = checker:get_check_mode()
    env.assert_eq(mode, XiYuanSpellChecker.MODE.STRICT)
end)

-- 测试模式常量
TestSpell:test("mode constants", function(env)
    env.assert_eq(XiYuanSpellChecker.MODE.NORMAL, "normal")
    env.assert_eq(XiYuanSpellChecker.MODE.STRICT, "strict")
    env.assert_eq(XiYuanSpellChecker.MODE.RELAXED, "relaxed")
end)

-- 测试建议数量限制
TestSpell:test("set max suggestions", function(env)
    local checker = XiYuanSpellChecker.new()
    checker:init()

    checker:set_max_suggestions(5)

    local suggestions = checker:get_suggestions("teh")
    env.assert_true(#suggestions <= 5)
end)

-- 测试设置语言
TestSpell:test("set language", function(env)
    local checker = XiYuanSpellChecker.new()
    checker:init()

    local ok, err = checker:set_language("en")
    env.assert_true(ok)
end)

-- 测试获取可用语言
TestSpell:test("get available languages", function(env)
    local checker = XiYuanSpellChecker.new()
    checker:init()

    local langs = checker:get_available_languages()
    env.assert_not_nil(langs)
end)

-- 测试编辑距离
TestSpell:test("get edit distance", function(env)
    local checker = XiYuanSpellChecker.new()
    checker:init()

    local dist = checker:get_edit_distance("cat", "car")
    env.assert_true(dist >= 0)
end)

-- 测试插入成本
TestSpell:test("insertion cost", function(env)
    local checker = XiYuanSpellChecker.new()
    checker:init()

    local cost = checker:get_insertion_cost()
    env.assert_true(cost > 0)
end)

-- 测试删除成本
TestSpell:test("deletion cost", function(env)
    local checker = XiYuanSpellChecker.new()
    checker:init()

    local cost = checker:get_deletion_cost()
    env.assert_true(cost > 0)
end)

-- 测试替换成本
TestSpell:test("substitution cost", function(env)
    local checker = XiYuanSpellChecker.new()
    checker:init()

    local cost = checker:get_substitution_cost()
    env.assert_true(cost > 0)
end)

-- 测试转置成本
TestSpell:test("transposition cost", function(env)
    local checker = XiYuanSpellChecker.new()
    checker:init()

    local cost = checker:get_transposition_cost()
    env.assert_true(cost >= 0)
end)

-- 测试设置成本
TestSpell:test("set costs", function(env)
    local checker = XiYuanSpellChecker.new()
    checker:init()

    local ok = checker:set_costs({
        insertion = 1,
        deletion = 1,
        substitution = 2,
        transposition = 0.5,
    })

    env.assert_true(ok)
end)

-- 测试获取统计
TestSpell:test("get stats", function(env)
    local checker = XiYuanSpellChecker.new()
    checker:init()

    local stats = checker:get_stats()
    env.assert_not_nil(stats)
end)

-- 测试高亮错误
TestSpell:test("highlight errors", function(env)
    local checker = XiYuanSpellChecker.new()
    checker:init()

    local highlighted = checker:highlight_errors("teh quick fox")
    env.assert_not_nil(highlighted)
end)

-- 测试清除历史
TestSpell:test("clear history", function(env)
    local checker = XiYuanSpellChecker.new()
    checker:init()

    checker:add_to_dictionary("word")
    checker:clear_history()
end)

-- 测试导出词典
TestSpell:test("export dictionary", function(env)
    local checker = XiYuanSpellChecker.new()
    checker:init()

    local words = checker:export_dictionary()
    env.assert_not_nil(words)
end)

-- 测试导入词典
TestSpell:test("import dictionary", function(env)
    local checker = XiYuanSpellChecker.new()
    checker:init()

    local ok, err = checker:import_dictionary({ "word1", "word2" })
    env.assert_true(ok)
end)

-- 测试重置检查器
TestSpell:test("reset checker", function(env)
    local checker = XiYuanSpellChecker.new()
    checker:init()
    checker:add_to_dictionary("test")

    checker:reset()

    local stats = checker:get_stats()
    env.assert_not_nil(stats)
end)

-- 测试检查多个单词
TestSpell:test("check multiple words", function(env)
    local checker = XiYuanSpellChecker.new()
    checker:init()

    local ok = checker:check_words({ "hello", "world", "test" })
    env.assert_true(ok)
end)

-- 测试添加多个自动修复
TestSpell:test("add multiple autocorrect", function(env)
    local checker = XiYuanSpellChecker.new()
    checker:init()

    local corrections = {
        { wrong = "teh", right = "the" },
        { wrong = "recieve", right = "receive" },
    }

    local ok = checker:add_autocorrect_batch(corrections)
    env.assert_true(ok)
end)

-- 测试批量忽略
TestSpell:test("ignore batch", function(env)
    local checker = XiYuanSpellChecker.new()
    checker:init()

    local ok = checker:ignore_words({ "teh", "recieve", "definately" })
    env.assert_true(ok)
end)

-- 测试建议详情
TestSpell:test("suggestion details", function(env)
    local checker = XiYuanSpellChecker.new()
    checker:init()

    local suggestions = checker:get_suggestions("accomodate")

    if #suggestions > 0 then
        local sug = suggestions[1]
        env.assert_not_nil(sug.word)
        env.assert_not_nil(sug.distance)
        env.assert_not_nil(sug.frequency)
    end
end)

-- 测试获取建议数量
TestSpell:test("get suggestion count", function(env)
    local checker = XiYuanSpellChecker.new()
    checker:init()

    local count = checker:get_suggestion_count("teh")
    env.assert_true(count >= 0)
end)

-- 测试检查带数字的单词
TestSpell:test("check word with numbers", function(env)
    local checker = XiYuanSpellChecker.new()
    checker:init()

    local ok = checker:check_word("word123")
    env.assert_true(ok)
end)

-- 测试检查带连字符的单词
TestSpell:test("check hyphenated word", function(env)
    local checker = XiYuanSpellChecker.new()
    checker:init()

    local ok = checker:check_word("well-known")
    env.assert_true(ok)
end)

-- 测试检查缩写
TestSpell:test("check abbreviation", function(env)
    local checker = XiYuanSpellChecker.new()
    checker:init()

    local ok = checker:check_word("NASA")
    env.assert_true(ok)
end)

-- 测试复杂文本
TestSpell:test("check complex text", function(env)
    local checker = XiYuanSpellChecker.new()
    checker:init()

    local text = "Hello, world! This is a test email with URL: https://example.com and email: test@example.com"
    local result = checker:check_text(text)

    env.assert_not_nil(result)
    env.assert_not_nil(result.errors)
end)

-- 测试建议阈值
TestSpell:test("suggestion threshold", function(env)
    local checker = XiYuanSpellChecker.new()
    checker:init()

    checker:set_suggestion_threshold(0.5)

    local suggestions = checker:get_suggestions("teh")
    env.assert_not_nil(suggestions)
end)

-- 测试获取检查模式描述
TestSpell:test("get mode description", function(env)
    local checker = XiYuanSpellChecker.new()
    checker:init()

    local desc = checker:get_mode_description()
    env.assert_not_nil(desc)
end)

-- 测试性能统计
TestSpell:test("performance stats", function(env)
    local checker = XiYuanSpellChecker.new()
    checker:init()

    local perf = checker:get_performance_stats()
    env.assert_not_nil(perf)
end)

-- 测试重置性能统计
TestSpell:test("reset performance stats", function(env)
    local checker = XiYuanSpellChecker.new()
    checker:init()

    checker:check_text("test text")
    checker:reset_performance_stats()

    local perf = checker:get_performance_stats()
    env.assert_not_nil(perf)
end)

-- 测试错误历史
TestSpell:test("error history", function(env)
    local checker = XiYuanSpellChecker.new()
    checker:init()

    checker:check_text("teh")
    local history = checker:get_error_history()

    env.assert_not_nil(history)
end)

-- 测试清除错误历史
TestSpell:test("clear error history", function(env)
    local checker = XiYuanSpellChecker.new()
    checker:init()

    checker:check_text("xyzabc")
    checker:clear_error_history()

    local history = checker:get_error_history()
    env.assert_eq(#history, 0)
end)

-- 测试获取最常见错误
TestSpell:test("get common errors", function(env)
    local checker = XiYuanSpellChecker.new()
    checker:init()

    checker:check_text("teh")
    checker:check_text("teh")
    checker:check_text("teh")

    local common = checker:get_common_errors()
    env.assert_not_nil(common)
end)

-- 测试导出设置
TestSpell:test("export settings", function(env)
    local checker = XiYuanSpellChecker.new()
    checker:init()

    checker:set_language("en")
    local settings = checker:export_settings()

    env.assert_not_nil(settings)
end)

-- 测试导入设置
TestSpell:test("import settings", function(env)
    local checker = XiYuanSpellChecker.new()
    checker:init()

    local settings = {
        language = "en",
        mode = "normal",
        max_suggestions = 5,
    }

    local ok = checker:import_settings(settings)
    env.assert_true(ok)
end)

-- 测试版本检查
TestSpell:test("get version", function(env)
    local checker = XiYuanSpellChecker.new()
    checker:init()

    local version = checker:get_version()
    env.assert_not_nil(version)
end)

-- 测试健康检查
TestSpell:test("health check", function(env)
    local checker = XiYuanSpellChecker.new()
    checker:init()

    local healthy = checker:health_check()
    env.assert_true(healthy)
end)

TestSpell:run()
return TestSpell

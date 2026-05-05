--[[
test_index.lua - XiYuanIndex 单元测试
汐源邮箱 - 潮汐之源，连接无限
]]
package.path = "./src/?.lua;./src/?/init.lua;" .. package.path

local Test = require("xiyan.test.XiYuanTest")
local Index = require("xiyan.storage.XiYuanIndex")

Test:suite("XiYuanIndex", function()
    local idx

    Test:before_each(function()
        idx = Index.new({ db_path = ":memory:" })
    end)

    -- 构造函数
    Test:test("new creates instance", function(env)
        env.assert_not_nil(idx)
        env.assert_type(idx, "table")
    end)

    Test:test("new with default config", function(env)
        local default_idx = Index.new()
        env.assert_eq(default_idx._config.db_path, "xiyuan_index.db")
    end)

    Test:test("new with custom db_path", function(env)
        local custom = Index.new({ db_path = "custom.db" })
        env.assert_eq(custom._config.db_path, "custom.db")
    end)

    -- FIELD 常量
    Test:test("FIELD constants", function(env)
        env.assert_eq(Index.FIELD.FROM, "from")
        env.assert_eq(Index.FIELD.TO, "to")
        env.assert_eq(Index.FIELD.CC, "cc")
        env.assert_eq(Index.FIELD.SUBJECT, "subject")
        env.assert_eq(Index.FIELD.BODY, "body")
        env.assert_eq(Index.FIELD.DATE, "date")
        env.assert_eq(Index.FIELD.ATTACHMENTS, "attachments")
        env.assert_eq(Index.FIELD.ALL, "all")
    end)

    -- OPERATOR 常量
    Test:test("OPERATOR constants", function(env)
        env.assert_eq(Index.OPERATOR.AND, "AND")
        env.assert_eq(Index.OPERATOR.OR, "OR")
        env.assert_eq(Index.OPERATOR.NOT, "NOT")
        env.assert_eq(Index.OPERATOR.PHRASE, "PHRASE")
        env.assert_eq(Index.OPERATOR.WILDCARD, "WILDCARD")
        env.assert_eq(Index.OPERATOR.FUZZY, "FUZZY")
    end)

    -- 配置验证
    Test:test("min_word_length default", function(env)
        env.assert_eq(idx._config.min_word_length, 2)
    end)

    Test:test("max_word_length default", function(env)
        env.assert_eq(idx._config.max_word_length, 100)
    end)

    Test:test("case_sensitive default is false", function(env)
        env.assert_false(idx._config.case_sensitive)
    end)

    Test:test("stemming default is false", function(env)
        env.assert_false(idx._config.stemming)
    end)

    Test:test("diacritics_insensitive default is true", function(env)
        env.assert_true(idx._config.diacritics_insensitive)
    end)

    -- 停用词
    Test:test("stop words are configured", function(env)
        env.assert_type(idx._config.stop_words, "table")
        env.assert_true(#idx._config.stop_words > 0)
    end)

    Test:test("common stop words included", function(env)
        local sw = idx._config.stop_words
        local function has(word)
            for _, w in ipairs(sw) do
                if w == word then return true end
            end
            return false
        end
        env.assert_true(has("the"))
        env.assert_true(has("and"))
        env.assert_true(has("of"))
    end)

    -- 自定义停用词
    Test:test("custom stop words", function(env)
        local custom = Index.new({ stop_words = { "spam", "noreply" } })
        env.assert_eq(#custom._config.stop_words, 2)
        env.assert_eq(custom._config.stop_words[1], "spam")
    end)

    -- min/max word length 自定义
    Test:test("custom word lengths", function(env)
        local custom = Index.new({ min_word_length = 3, max_word_length = 50 })
        env.assert_eq(custom._config.min_word_length, 3)
        env.assert_eq(custom._config.max_word_length, 50)
    end)

end)

Test:run()
return Test

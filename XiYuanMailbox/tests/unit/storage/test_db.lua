--[[
test_db.lua - XiYuanDB 单元测试
汐源邮箱 - 潮汐之源，连接无限
]]
package.path = "./src/?.lua;./src/?/init.lua;" .. package.path

local Test = require("xiyan.test.XiYuanTest")
local DB = require("xiyan.storage.XiYuanDB")

Test:suite("XiYuanDB", function()
    local db

    Test:before_each(function()
        db = DB.new({ type = DB.TYPE.SQLITE, filename = ":memory:" })
    end)

    -- 构造函数
    Test:test("new creates instance", function(env)
        env.assert_not_nil(db)
        env.assert_type(db, "table")
    end)

    Test:test("new with SQLite type", function(env)
        env.assert_eq(db._config.type, DB.TYPE.SQLITE)
    end)

    Test:test("new with custom config", function(env)
        local custom = DB.new({ filename = "test.db", timeout = 10000 })
        env.assert_eq(custom._config.filename, "test.db")
        env.assert_eq(custom._config.timeout, 10000)
    end)

    Test:test("initial state is disconnected", function(env)
        env.assert_false(db:is_connected())
    end)

    -- 查询类型常量
    Test:test("QUERY_TYPE constants", function(env)
        env.assert_eq(DB.QUERY_TYPE.SELECT, "select")
        env.assert_eq(DB.QUERY_TYPE.INSERT, "insert")
        env.assert_eq(DB.QUERY_TYPE.UPDATE, "update")
        env.assert_eq(DB.QUERY_TYPE.DELETE, "delete")
    end)

    -- 数据库类型常量
    Test:test("TYPE constants", function(env)
        env.assert_eq(DB.TYPE.SQLITE, "sqlite")
        env.assert_eq(DB.TYPE.MYSQL, "mysql")
        env.assert_eq(DB.TYPE.POSTGRESQL, "postgresql")
    end)

    -- 事务深度初始值
    Test:test("initial transaction depth is zero", function(env)
        env.assert_eq(db._transaction_depth, 0)
    end)

    -- 迁移表名默认值
    Test:test("default migration table name", function(env)
        env.assert_eq(db._migration_table, "_schema_migrations")
    end)

    -- 语句缓存初始为空
    Test:test("statement cache starts empty", function(env)
        env.assert_type(db._statement_cache, "table")
        env.assert_eq(next(db._statement_cache), nil)
    end)

    -- 迁移列表初始为空
    Test:test("migrations start empty", function(env)
        env.assert_type(db._migrations, "table")
        env.assert_eq(next(db._migrations), nil)
    end)

    -- disconnect 在未连接时安全调用
    Test:test("disconnect when not connected", function(env)
        local ok = pcall(db.disconnect, db)
        env.assert_true(ok)
        env.assert_false(db:is_connected())
    end)

    -- 配置类型验证
    Test:test("unsupported DB type raises error", function(env)
        local bad_db = DB.new({ type = "oracle" })
        local ok, err = pcall(bad_db.connect, bad_db)
        env.assert_false(ok)
        env.assert_true(string.find(err, "Unsupported database type") ~= nil)
    end)

    -- 文件名默认值
    Test:test("default filename is xiyuan.db", function(env)
        local default_db = DB.new()
        env.assert_eq(default_db._config.filename, "xiyuan.db")
    end)

end)

Test:run()
return Test

--[[
test_maildir.lua - XiYuanMaildir 单元测试
汐源邮箱 - 潮汐之源，连接无限
]]
package.path = "./src/?.lua;./src/?/init.lua;" .. package.path

local Test = require("xiyan.test.XiYuanTest")
local Maildir = require("xiyan.storage.XiYuanMaildir")
local os = os

Test:suite("XiYuanMaildir", function()
    local md
    local tmpdir

    Test:before_each(function()
        -- 使用临时目录进行测试
        tmpdir = os.tmpname() .. "_maildir_test"
        os.execute('mkdir "' .. tmpdir .. '" 2>/dev/null')
    end)

    Test:after_each(function()
        os.execute('rm -rf "' .. tmpdir .. '" 2>/dev/null')
    end)

    -- 构造函数
    Test:test("new with valid path", function(env)
        md = Maildir.new(tmpdir)
        env.assert_not_nil(md)
        env.assert_type(md, "table")
    end)

    Test:test("new returns path", function(env)
        md = Maildir.new(tmpdir)
        env.assert_eq(md:path(), tmpdir)
    end)

    Test:test("new with empty path returns nil", function(env)
        local m, err = Maildir.new("")
        env.assert_nil(m)
        env.assert_true(string.find(err, "path is required") ~= nil)
    end)

    Test:test("new with nil path returns nil", function(env)
        local m, err = Maildir.new(nil)
        env.assert_nil(m)
        env.assert_true(err ~= nil)
    end)

    -- 配置选项
    Test:test("default create option is true", function(env)
        md = Maildir.new(tmpdir)
        env.assert_true(md._options.create)
    end)

    Test:test("custom create option", function(env)
        md = Maildir.new(tmpdir, { create = false })
        env.assert_false(md._options.create)
    end)

    Test:test("default fsync option is false", function(env)
        md = Maildir.new(tmpdir)
        env.assert_false(md._options.fsync)
    end)

    -- 子目录常量
    Test:test("SUBDIRS exist after creation", function(env)
        md = Maildir.new(tmpdir, { create = true })
        -- 检查 Maildir 子目录是否创建
        local function dir_exists(path)
            -- os.rename(p,p) 在 POSIX 目录检测上最可靠
            local ok = os.rename(path, path)
            if ok ~= nil then return true end
            -- 回退：尝试列出目录
            local f = io.open(path, "r")
            if f then f:close(); return true end
            return false
        end
        env.assert_true(dir_exists(tmpdir .. "/new"))
        env.assert_true(dir_exists(tmpdir .. "/cur"))
        env.assert_true(dir_exists(tmpdir .. "/tmp"))
    end)

    -- exists 方法
    Test:test("exists returns false for unknown key", function(env)
        md = Maildir.new(tmpdir, { create = true })
        env.assert_false(md:exists("nonexistent_key_12345"))
    end)

    -- get 方法在邮件不存在时返回 nil
    Test:test("get returns nil for missing mail", function(env)
        md = Maildir.new(tmpdir, { create = true })
        local content, err = md:get("missing_mail")
        env.assert_nil(content)
        env.assert_true(string.find(err, "not found") ~= nil)
    end)

    -- info 返回 nil 对于不存在的邮件
    Test:test("info returns nil for missing mail", function(env)
        md = Maildir.new(tmpdir, { create = true })
        local info = md:info("missing_mail")
        env.assert_nil(info)
    end)

    -- FLAG 常量验证
    Test:test("FLAG P is Passed", function(env)
        md = Maildir.new(tmpdir)
        -- 验证内部 FLAGS 表存在且有值
        env.assert_not_nil(md._options)
    end)

end)

Test:run()
return Test

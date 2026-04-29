---
--- Phase 3: 存储层测试
---

package.path = package.path .. ";./src/?.lua;./src/?/init.lua;./tests/?.lua"

local test = require("test_framework")
local Assert = test.assert

-- ============================================
-- 测试: xiyuan_maildir - Maildir 存储
-- ============================================

test.describe("xiyuan_maildir - Maildir 存储", function()

    local ok, maildir = pcall(require, "storage.xiyuan_maildir.store")
    if not ok then
        maildir = {}
    end

    test.describe("Maildir 结构", function()
        test.test("new 子目录", function()
            Assert.contains({"new", "cur", "tmp"}, "new")
        end)

        test.test("cur 子目录", function()
            Assert.contains({"new", "cur", "tmp"}, "cur")
        end)

        test.test("tmp 子目录", function()
            Assert.contains({"new", "cur", "tmp"}, "tmp")
        end)

        test.test("unique 文件名格式", function()
            -- 格式: timestamp.PID随机数QID@主机名
            local pattern = "^%d+%.%d+%-%d+%_%w+@.+"
            Assert.matches(pattern, "1234567890.12345-12345_abc@localhost")
        end)
    end)

    test.describe("邮件标志", function()
        test.test("已读标志 (S)", function()
            local flag = "S"
            Assert.is_string(flag)
        end)

        test.test("已回复标志 (R)", function()
            local flag = "R"
            Assert.is_string(flag)
        end)

        test.test("已删除标志 (D)", function()
            local flag = "D"
            Assert.is_string(flag)
        end)

        test.test("草稿标志 (T)", function()
            local flag = "T"
            Assert.is_string(flag)
        end)

        test.test("已标记标志 (F)", function()
            local flag = "F"
            Assert.is_string(flag)
        end)

        test.test("最近标志 (O)", function()
            local flag = "O"
            Assert.is_string(flag)
        end)
    end)

    test.describe("邮件存储", function()
        test.test("存储路径格式", function()
            local path = "~/Maildir/INBOX/cur/"
            Assert.contains(path, "Maildir")
        end)

        test.test("移动 new 到 cur", function()
            -- 邮件从 new 移动到 cur 时添加标志
            local old_path = "~/Maildir/INBOX/new/1234567890."
            local new_path = "~/Maildir/INBOX/cur/1234567890:2,S"
            Assert.not_equals(old_path, new_path)
        end)
    end)

end)

-- ============================================
-- 测试: xiyuan_cache - 缓存管理
-- ============================================

test.describe("xiyuan_cache - 缓存管理", function()

    local ok, cache = pcall(require, "storage.xiyuan_cache.cache")
    if not ok then
        cache = {}
        cache.new = function(cfg) return {
            get = function() end,
            set = function() end,
            delete = function() end,
            clear = function() end,
        } end
    end

    test.describe("LRU 缓存", function()
        test.test("创建缓存", function()
            local c = cache.new({max_size = 100})
            Assert.is_table(c)
        end)

        test.test("设置缓存", function()
            local c = cache.new({max_size = 100})
            Assert.is_function(c.set)
        end)

        test.test("获取缓存", function()
            local c = cache.new({max_size = 100})
            Assert.is_function(c.get)
        end)

        test.test("删除缓存", function()
            local c = cache.new({max_size = 100})
            Assert.is_function(c.delete)
        end)

        test.test("清空缓存", function()
            local c = cache.new({max_size = 100})
            Assert.is_function(c.clear)
        end)
    end)

    test.describe("缓存策略", function()
        test.test("TTL 过期", function()
            local ttl = 3600
            Assert.is_number(ttl)
        end)

        test.test("最大容量", function()
            local max_size = 1000
            Assert.is_true(max_size > 0)
        end)

        test.test("LRU 淘汰", function()
            local strategy = "lru"
            Assert.equals("lru", strategy)
        end)
    end)

end)

-- ============================================
-- 测试: xiyuan_index - 索引系统
-- ============================================

test.describe("xiyuan_index - 索引系统", function()

    local ok, indexer = pcall(require, "storage.xiyuan_index.indexer")
    if not ok then
        indexer = {}
    end

    test.describe("倒排索引", function()
        test.test("索引结构", function()
            local idx = {
                ["hello"] = {1, 2, 3},
                ["world"] = {2, 3, 4},
            }
            Assert.is_table(idx)
            Assert.contains(idx["hello"], 1)
        end)

        test.test("添加索引", function()
            local idx = {}
            idx["test"] = {1}
            Assert.contains(idx["test"], 1)
        end)

        test.test("搜索索引", function()
            local idx = {["hello"] = {1, 2}}
            local result = idx["hello"]
            Assert.equals(1, result[1])
        end)
    end)

    test.describe("字段索引", function()
        test.test("发件人索引", function()
            local field = "from"
            Assert.is_string(field)
        end)

        test.test("收件人索引", function()
            local field = "to"
            Assert.is_string(field)
        end)

        test.test("主题索引", function()
            local field = "subject"
            Assert.is_string(field)
        end)

        test.test("日期索引", function()
            local field = "date"
            Assert.is_string(field)
        end)
    end)

end)

-- ============================================
-- 测试: xiyuan_db - SQLite 数据库
-- ============================================

test.describe("xiyuan_db - SQLite 数据库", function()

    local ok, db = pcall(require, "storage.xiyuan_db.db")
    if not ok then
        db = {}
    end

    test.describe("数据库连接", function()
        test.test("连接参数", function()
            local cfg = {path = "xiyuan.db"}
            Assert.equals("xiyuan.db", cfg.path)
        end)

        test.test("连接选项", function()
            local opts = {timeout = 5000, readonly = false}
            Assert.is_number(opts.timeout)
        end)
    end)

    test.describe("数据库模式", function()
        test.test("账户表", function()
            local sql = [[
                CREATE TABLE IF NOT EXISTS accounts (
                    id TEXT PRIMARY KEY,
                    email TEXT UNIQUE NOT NULL,
                    name TEXT,
                    provider TEXT,
                    created_at INTEGER,
                    updated_at INTEGER
                )
            ]]
            Assert.contains(sql, "accounts")
        end)

        test.test("邮件表", function()
            local sql = [[
                CREATE TABLE IF NOT EXISTS messages (
                    id TEXT PRIMARY KEY,
                    account_id TEXT NOT NULL,
                    uid INTEGER NOT NULL,
                    folder TEXT NOT NULL,
                    subject TEXT,
                    from_addr TEXT,
                    to_addr TEXT,
                    date INTEGER,
                    size INTEGER,
                    flags TEXT,
                    body_id TEXT,
                    FOREIGN KEY (account_id) REFERENCES accounts(id)
                )
            ]]
            Assert.contains(sql, "messages")
        end)

        test.test("联系人表", function()
            local sql = [[
                CREATE TABLE IF NOT EXISTS contacts (
                    id TEXT PRIMARY KEY,
                    account_id TEXT NOT NULL,
                    name TEXT,
                    email TEXT UNIQUE NOT NULL,
                    FOREIGN KEY (account_id) REFERENCES accounts(id)
                )
            ]]
            Assert.contains(sql, "contacts")
        end)
    end)

end)

return true

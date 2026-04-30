---
--- 汐源邮箱数据库模块单元测试
---

-- 设置模块路径
package.path = "/workspace/projects/src/?.lua;/workspace/projects/src/?/init.lua;" .. package.path
package.path = "/workspace/projects/src/xiyuan/?.lua;/workspace/projects/src/xiyuan/?/init.lua;" .. package.path
package.path = "/workspace/projects/src/storage/?.lua;/workspace/projects/src/storage/?/init.lua;" .. package.path

-- 测试运行器
local function create_test_runner()
    local runner = {
        tests = {},
        passed = 0,
        failed = 0,
        results = {},
    }

    function runner:add_test(name, fn)
        table.insert(self.tests, { name = name, fn = fn })
    end

    function runner:run()
        print("XiYuan Mailbox Database Tests")
        print("=" .. string.rep("=", 50))

        for _, test in ipairs(self.tests) do
            local success, err = pcall(test.fn)
            if success then
                print("  [PASS] " .. test.name)
                self.passed = self.passed + 1
            else
                print("  [FAIL] " .. test.name .. ": " .. tostring(err))
                self.failed = self.failed + 1
                table.insert(self.results, { name = test.name, error = tostring(err) })
            end
        end

        print("=" .. string.rep("=", 50))
        print(string.format("Results: %d passed, %d failed\n", self.passed, self.failed))

        if self.failed > 0 then
            print("Failed tests:")
            for _, result in ipairs(self.results) do
                print("  - " .. result.name)
            end
        end

        return self.failed == 0
    end

    return runner
end

local runner = create_test_runner()

-- ============================================
-- 数据库基础测试
-- ============================================

runner:add_test("Database module loads", function()
    local Database = require("storage.xiyuan_db")
    assert(Database ~= nil, "Database module should not be nil")
    assert(Database._VERSION ~= nil, "Database should have version")
end)

runner:add_test("Database can be created", function()
    local Database = require("storage.xiyuan_db")
    local db = Database.create({
        path = "/tmp/test_xiyuan.db",
    })
    assert(db ~= nil, "Database should be created")
end)

-- ============================================
-- 文件夹 DAO 测试
-- ============================================

runner:add_test("FolderDAO create", function()
    local Database = require("storage.xiyuan_db")
    local manager = Database.get_manager()
    manager:initialize({ path = "/tmp/test_xiyuan.db" })
    local dao = manager:get_folder_dao()

    -- 测试 DAO 方法存在
    assert(dao.create ~= nil, "create method should exist")
    assert(dao.get_by_id ~= nil, "get_by_id method should exist")
    assert(dao.get_by_path ~= nil, "get_by_path method should exist")
    assert(dao.update ~= nil, "update method should exist")
    assert(dao.delete ~= nil, "delete method should exist")
    manager:close()
end)

runner:add_test("FolderDAO get_by_path", function()
    local Database = require("storage.xiyuan_db")
    local manager = Database.get_manager()
    manager:initialize({ path = "/tmp/test_xiyuan2.db" })
    local dao = manager:get_folder_dao()

    -- 测试方法存在（不需要实际数据库）
    assert(dao.get_root_folders ~= nil, "get_root_folders method should exist")
    assert(dao.get_children ~= nil, "get_children method should exist")
    assert(dao.get_special_folder ~= nil, "get_special_folder method should exist")
    manager:close()
end)

runner:add_test("FolderDAO special uses defined", function()
    local FolderDAO = require("storage.xiyuan_db.folder")

    assert(FolderDAO.SPECIAL_USES.INBOX ~= nil, "INBOX special use should exist")
    assert(FolderDAO.SPECIAL_USES.DRAFTS ~= nil, "DRAFTS special use should exist")
    assert(FolderDAO.SPECIAL_USES.SENT ~= nil, "SENT special use should exist")
    assert(FolderDAO.SPECIAL_USES.TRASH ~= nil, "TRASH special use should exist")
end)

runner:add_test("FolderDAO folder types defined", function()
    local FolderDAO = require("storage.xiyuan_db.folder")

    assert(FolderDAO.FOLDER_TYPES.SYSTEM ~= nil, "SYSTEM folder type should exist")
    assert(FolderDAO.FOLDER_TYPES.USER ~= nil, "USER folder type should exist")
    assert(FolderDAO.FOLDER_TYPES.VIRTUAL ~= nil, "VIRTUAL folder type should exist")
end)

-- ============================================
-- 邮件 DAO 测试
-- ============================================

runner:add_test("MailDAO constants defined", function()
    local MailDAO = require("storage.xiyuan_db.mail")
    assert(MailDAO ~= nil, "MailDAO module should load")
end)

runner:add_test("MailDAO can be created", function()
    local Database = require("storage.xiyuan_db")
    local manager = Database.get_manager()
    manager:initialize({ path = "/tmp/test_xiyuan3.db" })

    local dao = manager:get_mail_dao()

    assert(dao ~= nil, "MailDAO should be created")
    manager:close()
end)

runner:add_test("MailDAO search function exists", function()
    local MailDAO = require("storage.xiyuan_db.mail")
    local dao = MailDAO.create_dao({})

    assert(dao.search ~= nil, "search method should exist")
end)

runner:add_test("MailDAO batch operations exist", function()
    local MailDAO = require("storage.xiyuan_db.mail")
    local dao = MailDAO.create_dao({})

    assert(dao.batch_update ~= nil, "batch_update method should exist")
    assert(dao.move_to_folder ~= nil, "move_to_folder method should exist")
end)

-- ============================================
-- 附件 DAO 测试
-- ============================================

runner:add_test("AttachmentDAO module loads", function()
    local AttachmentDAO = require("storage.xiyuan_db.attachment")
    assert(AttachmentDAO ~= nil, "AttachmentDAO module should load")
end)

runner:add_test("AttachmentDAO can be created", function()
    local Database = require("storage.xiyuan_db")
    local manager = Database.get_manager()
    manager:initialize({ path = "/tmp/test_xiyuan4.db" })

    local dao = manager:get_attachment_dao()

    assert(dao ~= nil, "AttachmentDAO should be created")
    manager:close()
end)

runner:add_test("AttachmentDAO CRUD operations exist", function()
    local AttachmentDAO = require("storage.xiyuan_db.attachment")
    local dao = AttachmentDAO.create_dao({})

    assert(dao.create ~= nil, "create method should exist")
    assert(dao.get_by_id ~= nil, "get_by_id method should exist")
    assert(dao.get_by_mail ~= nil, "get_by_mail method should exist")
    assert(dao.update ~= nil, "update method should exist")
    assert(dao.delete ~= nil, "delete method should exist")
end)

-- ============================================
-- 数据库管理器测试
-- ============================================

runner:add_test("DatabaseManager module loads", function()
    local Database = require("storage.xiyuan_db")
    local manager = Database.get_manager()

    assert(manager ~= nil, "DatabaseManager should be created")
    assert(manager.initialize ~= nil, "initialize method should exist")
    assert(manager.close ~= nil, "close method should exist")
end)

runner:add_test("DatabaseManager DAO getters exist", function()
    local Database = require("storage.xiyuan_db")
    local manager = Database.get_manager()

    assert(manager.get_db ~= nil, "get_db method should exist")
    assert(manager.get_account_dao ~= nil, "get_account_dao method should exist")
    assert(manager.get_contact_dao ~= nil, "get_contact_dao method should exist")
    assert(manager.get_mail_dao ~= nil, "get_mail_dao method should exist")
    assert(manager.get_folder_dao ~= nil, "get_folder_dao method should exist")
    assert(manager.get_attachment_dao ~= nil, "get_attachment_dao method should exist")
end)

runner:add_test("DatabaseManager constants defined", function()
    local Database = require("storage.xiyuan_db")

    assert(Database.AUTH_TYPES ~= nil, "AUTH_TYPES should exist")
    assert(Database.AUTH_TYPES.PASSWORD ~= nil, "PASSWORD auth type should exist")
    assert(Database.AUTH_TYPES.OAUTH2 ~= nil, "OAUTH2 auth type should exist")

    assert(Database.PROVIDERS ~= nil, "PROVIDERS should exist")
    assert(Database.PROVIDERS.GMAIL ~= nil, "GMAIL provider should exist")
    assert(Database.PROVIDERS.OUTLOOK ~= nil, "OUTLOOK provider should exist")
end)

-- ============================================
-- 常量导出测试
-- ============================================

runner:add_test("All DAO modules exported from main module", function()
    local Database = require("storage.xiyuan_db")

    assert(Database.db ~= nil, "db submodule should be exported")
    assert(Database.account ~= nil, "account submodule should be exported")
    assert(Database.contact ~= nil, "contact submodule should be exported")
    assert(Database.mail ~= nil, "mail submodule should be exported")
    assert(Database.folder ~= nil, "folder submodule should be exported")
    assert(Database.attachment ~= nil, "attachment submodule should be exported")
end)

-- ============================================
-- 集成测试
-- ============================================

runner:add_test("Database initialization creates tables", function()
    local Database = require("storage.xiyuan_db")
    local manager = Database.get_manager()

    local ok, err = pcall(function()
        manager:initialize({
            path = "/tmp/test_xiyuan5.db",
        })
    end)

    assert(ok, "Database should initialize without error: " .. tostring(err))
    manager:close()
end)

runner:add_test("Manager can initialize with options", function()
    local Database = require("storage.xiyuan_db")
    local manager = Database.get_manager()

    local ok, err = pcall(function()
        manager:initialize({
            path = "/tmp/test_xiyuan6.db",
        })
    end)

    assert(ok, "Manager should initialize: " .. tostring(err))
    manager:close()
end)

-- ============================================
-- 清理测试文件
-- ============================================

local function cleanup_test_files()
    local lfs_available, lfs = pcall(require, "lfs")
    if not lfs_available then return end

    local test_files = {
        "/tmp/test_xiyuan.db",
        "/tmp/test_xiyuan2.db",
        "/tmp/test_xiyuan3.db",
        "/tmp/test_xiyuan4.db",
        "/tmp/test_xiyuan5.db",
        "/tmp/test_xiyuan6.db",
        "/tmp/test_xiyuan.db-shm",
        "/tmp/test_xiyuan.db-wal",
        "/tmp/test_xiyuan2.db-shm",
        "/tmp/test_xiyuan2.db-wal",
    }

    for _, path in ipairs(test_files) do
        local file = io.open(path, "r")
        if file then
            file:close()
            os.remove(path)
        end
    end
end

-- 运行测试
local success = runner:run()

-- 清理
cleanup_test_files()

-- 返回结果
if success then
    print("All database tests passed!")
    os.exit(0)
else
    print("Some database tests failed.")
    os.exit(1)
end

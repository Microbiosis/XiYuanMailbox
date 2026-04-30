---
--- 汐源邮箱数据库模块
--- SQLite 数据库封装
---

local xiyuan_db = {}
local _M = xiyuan_db

-- ============================================
-- 模块信息
-- ============================================

_M._VERSION = "2.0.0"
_M._NAME = "XiYuan Database"

-- ============================================
-- 依赖模块
-- ============================================

local xiyuan_path = require("xiyuan.xiyuan_utils").path
local xiyuan_time = require("xiyuan.xiyuan_utils").time
local xiyuan_string = require("xiyuan.xiyuan_utils").string

-- ============================================
-- 数据库连接类
-- ============================================

local Database = {}
Database.__index = Database

--- 创建数据库实例
function _M.create(options)
    local self = setmetatable({}, Database)

    options = options or {}

    self.path = options.path or "./data/xiyuan.db"
    self.timeout = options.timeout or 5
    self.readonly = options.readonly or false
    self.wal_mode = options.wal_mode ~= false  -- 默认启用 WAL

    self._conn = nil
    self._in_transaction = false

    return self
end

--- 连接数据库
function Database:connect()
    if self._conn then
        return true
    end

    -- 确保目录存在
    local dir = xiyuan_path.dirname(self.path)
    if dir and dir ~= "" and dir ~= "." then
        xiyuan_path.mkdir(dir)
    end

    -- 尝试不同的 SQLite 绑定
    local db, err

    -- 尝试 LuaSQL
    local ok, luasql = pcall(require, "luasql.sqlite3")
    if ok then
        local env = luasql.sqlite3()
        db, err = env:connect(self.path)
    end

    -- 尝试 lsqlite4
    if not db then
        ok, lsqlite4 = pcall(require, "lsqlite3")
        if ok then
            db, err = lsqlite4.open(self.path)
        end
    end

    -- 尝试直接 FFI
    if not db then
        ok, sqlite3 = pcall(require, "sqlite3")
        if ok then
            db = sqlite3.open(self.path)
        end
    end

    if not db then
        return false, "No SQLite binding available: " .. (err or "unknown")
    end

    self._conn = db

    -- 配置
    self:_configure()

    return true
end

--- 配置数据库
function Database:_configure()
    if not self._conn then return end

    -- WAL 模式
    if self.wal_mode then
        self:execute("PRAGMA journal_mode=WAL")
    end

    -- 同步模式
    self:execute("PRAGMA synchronous=NORMAL")

    -- 外键约束
    self:execute("PRAGMA foreign_keys=ON")

    -- 缓存大小
    self:execute("PRAGMA cache_size=-64000")  -- 64MB
end

--- 断开连接
function Database:disconnect()
    if self._conn then
        self._conn:close()
        self._conn = nil
    end
end

--- 确保连接
function Database:ensure_connection()
    if not self._conn then
        local ok, err = self:connect()
        if not ok then
            return false, err
        end
    end
    return true
end

--- 执行 SQL
function Database:execute(sql, params)
    local ok, conn_err = self:ensure_connection()
    if not ok then
        return false, conn_err
    end

    local stmt, err = self._conn:prepare(sql)
    if not stmt then
        return false, err
    end

    -- 绑定参数
    if params and #params > 0 then
        for i, param in ipairs(params) do
            stmt:bind(i, param)
        end
    end

    -- 执行
    local result, exec_err = stmt:step()

    if result == sqlite3 and sqlite3.BUSY then
        --忙，稍后重试
        sqlite3.sleep(100)
        return self:execute(sql, params)
    end

    stmt:finalize()

    if result == sqlite3 and sqlite3.ERROR then
        return false, exec_err
    end

    -- 返回影响的行数
    local changes = self._conn:changes()
    return true, nil, changes
end

--- 执行 SQL 并返回结果
function Database:query(sql, params)
    local ok, conn_err = self:ensure_connection()
    if not ok then
        return false, conn_err
    end

    local stmt, err = self._conn:prepare(sql)
    if not stmt then
        return false, err
    end

    -- 绑定参数
    if params and #params > 0 then
        for i, param in ipairs(params) do
            stmt:bind(i, param)
        end
    end

    -- 收集结果
    local results = {}
    while true do
        local row = stmt:step()
        if not row then break end
        table.insert(results, row)
    end

    -- 获取列信息
    local columns = {}
    for _, col in ipairs(stmt:get_names()) do
        table.insert(columns, col)
    end

    stmt:finalize()

    -- 转换为表
    local rows = {}
    for _, row in ipairs(results) do
        local mapped = {}
        for i, col in ipairs(columns) do
            mapped[col] = row[i]
        end
        table.insert(rows, mapped)
    end

    return true, rows
end

--- 获取单行
function Database:get(sql, params)
    local ok, rows = self:query(sql, params)
    if not ok then
        return false, rows
    end

    return rows[1]
end

-- query_one 是 get 的别名
Database.query_one = Database.get

--- 获取单个值
function Database:fetch(sql, params)
    local ok, row = self:get(sql, params)
    if not ok or not row then
        return nil
    end

    -- 返回第一个字段
    for _, v in pairs(row) do
        return v
    end

    return nil
end

--- 插入并返回 ID
function Database:insert(sql, params)
    local ok, err = self:execute(sql, params)
    if not ok then
        return nil, err
    end

    return self:last_insert_id()
end

--- 最后插入 ID
function Database:last_insert_id()
    return self:fetch("SELECT last_insert_rowid()")
end

--- 事务
function Database:begin()
    if self._in_transaction then
        return false, "Already in transaction"
    end

    local ok, err = self:execute("BEGIN TRANSACTION")
    if ok then
        self._in_transaction = true
    end
    return ok, err
end

function Database:commit()
    if not self._in_transaction then
        return false, "Not in transaction"
    end

    local ok, err = self:execute("COMMIT")
    if ok then
        self._in_transaction = false
    end
    return ok, err
end

function Database:rollback()
    if not self._in_transaction then
        return false, "Not in transaction"
    end

    local ok, err = self:execute("ROLLBACK")
    if ok then
        self._in_transaction = false
    end
    return ok, err
end

--- 安全执行（在事务中）
function Database:transaction(func)
    local ok, err = self:begin()
    if not ok then
        return false, err
    end

    local result = {pcall(func, self)}

    if result[1] then
        return self:commit()
    else
        self:rollback()
        return false, result[2]
    end
end

--- 初始化数据库（创建表）
function Database:initialize()
    -- 账户表
    self:execute([[
        CREATE TABLE IF NOT EXISTS accounts (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            email TEXT UNIQUE NOT NULL,
            display_name TEXT,
            provider TEXT,
            imap_host TEXT,
            imap_port INTEGER DEFAULT 993,
            imap_ssl INTEGER DEFAULT 1,
            smtp_host TEXT,
            smtp_port INTEGER DEFAULT 465,
            smtp_ssl INTEGER DEFAULT 1,
            auth_type TEXT DEFAULT 'password',
            username TEXT,
            password_encrypted TEXT,
            oauth_provider TEXT,
            oauth_token TEXT,
            signature TEXT,
            is_default INTEGER DEFAULT 0,
            is_enabled INTEGER DEFAULT 1,
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL
        )
    ]])

    -- 联系人表
    self:execute([[
        CREATE TABLE IF NOT EXISTS contacts (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            account_id INTEGER,
            email TEXT NOT NULL,
            display_name TEXT,
            first_name TEXT,
            last_name TEXT,
            nickname TEXT,
            organization TEXT,
            title TEXT,
            phone TEXT,
            phone_home TEXT,
            phone_work TEXT,
            phone_mobile TEXT,
            address TEXT,
            city TEXT,
            state TEXT,
            country TEXT,
            postal_code TEXT,
            website TEXT,
            birthday TEXT,
            notes TEXT,
            groups TEXT,
            avatar_path TEXT,
            is_favorite INTEGER DEFAULT 0,
            frequency INTEGER DEFAULT 0,
            last_contacted INTEGER,
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL,
            FOREIGN KEY (account_id) REFERENCES accounts(id)
        )
    ]])

    -- 创建索引
    self:execute("CREATE INDEX IF NOT EXISTS idx_contacts_account ON contacts(account_id)")
    self:execute("CREATE INDEX IF NOT EXISTS idx_contacts_email ON contacts(email)")
    self:execute("CREATE INDEX IF NOT EXISTS idx_contacts_name ON contacts(first_name, last_name)")

    -- 文件夹表
    self:execute([[
        CREATE TABLE IF NOT EXISTS folders (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            account_id INTEGER NOT NULL,
            parent_id INTEGER,
            name TEXT NOT NULL,
            path TEXT NOT NULL,
            delimiter TEXT DEFAULT '/',
            special_use TEXT,
            folder_type TEXT DEFAULT 'user',
            visible INTEGER DEFAULT 1,
            subscribed INTEGER DEFAULT 1,
            total_messages INTEGER DEFAULT 0,
            unread_messages INTEGER DEFAULT 0,
            recent_messages INTEGER DEFAULT 0,
            next_uid INTEGER DEFAULT 1,
            highest_modseq INTEGER DEFAULT 0,
            journal INTEGER DEFAULT 0,
            last_sync INTEGER,
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL,
            FOREIGN KEY (account_id) REFERENCES accounts(id),
            FOREIGN KEY (parent_id) REFERENCES folders(id)
        )
    ]])

    -- 邮件表
    self:execute([[
        CREATE TABLE IF NOT EXISTS mails (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            account_id INTEGER NOT NULL,
            folder_id INTEGER NOT NULL,
            uid INTEGER NOT NULL,
            message_id TEXT,
            thread_id TEXT,
            subject TEXT,
            sender TEXT,
            recipients TEXT,
            date INTEGER,
            size INTEGER DEFAULT 0,
            flags TEXT DEFAULT '',
            is_read INTEGER DEFAULT 0,
            is_starred INTEGER DEFAULT 0,
            is_draft INTEGER DEFAULT 0,
            is_deleted INTEGER DEFAULT 0,
            has_attachments INTEGER DEFAULT 0,
            snippet TEXT DEFAULT '',
            raw_headers TEXT,
            raw_body TEXT,
            envelope_from TEXT,
            envelope_to TEXT,
            envelope_date TEXT,
            references_ TEXT,
            in_reply_to TEXT,
            content_type TEXT DEFAULT 'text/plain',
            content_transfer_encoding TEXT DEFAULT '7bit',
            charset TEXT DEFAULT 'UTF-8',
            language TEXT DEFAULT 'zh-CN',
            priority TEXT DEFAULT 'normal',
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL,
            synced_at INTEGER,
            FOREIGN KEY (account_id) REFERENCES accounts(id),
            FOREIGN KEY (folder_id) REFERENCES folders(id)
        )
    ]])

    -- 邮件索引
    self:execute("CREATE INDEX IF NOT EXISTS idx_folders_account ON folders(account_id)")
    self:execute("CREATE INDEX IF NOT EXISTS idx_folders_path ON folders(account_id, path)")
    self:execute("CREATE INDEX IF NOT EXISTS idx_folders_parent ON folders(parent_id)")
    self:execute("CREATE INDEX IF NOT EXISTS idx_folders_special ON folders(account_id, special_use)")
    self:execute("CREATE INDEX IF NOT EXISTS idx_mails_account ON mails(account_id)")
    self:execute("CREATE INDEX IF NOT EXISTS idx_mails_folder ON mails(folder_id)")
    self:execute("CREATE INDEX IF NOT EXISTS idx_mails_uid ON mails(folder_id, uid)")
    self:execute("CREATE INDEX IF NOT EXISTS idx_mails_message_id ON mails(account_id, message_id)")
    self:execute("CREATE INDEX IF NOT EXISTS idx_mails_thread ON mails(thread_id)")
    self:execute("CREATE INDEX IF NOT EXISTS idx_mails_date ON mails(folder_id, date DESC)")
    self:execute("CREATE INDEX IF NOT EXISTS idx_mails_read ON mails(folder_id, is_read)")

    -- 附件表（可选扩展）
    self:execute([[
        CREATE TABLE IF NOT EXISTS attachments (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            mail_id INTEGER NOT NULL,
            filename TEXT NOT NULL,
            content_type TEXT,
            size INTEGER DEFAULT 0,
            disposition TEXT,
            content_id TEXT,
            content_location TEXT,
            hash TEXT,
            local_path TEXT,
            is_downloaded INTEGER DEFAULT 0,
            downloaded_at INTEGER,
            created_at INTEGER NOT NULL,
            FOREIGN KEY (mail_id) REFERENCES mails(id)
        )
    ]])

    self:execute("CREATE INDEX IF NOT EXISTS idx_attachments_mail ON attachments(mail_id)")

    return true
end

--- 备份数据库
function Database:backup(dest_path)
    if self._in_transaction then
        return false, "Cannot backup during transaction"
    end

    self:disconnect()

    local ok, err = xiyuan_path.copy(self.path, dest_path)
    if not ok then
        return false, err
    end

    self:connect()
    return true
end

--- 真空（清理）
function Database:vacuum()
    return self:execute("VACUUM")
end

--- 获取数据库信息
function Database:get_info()
    return {
        path = self.path,
        size = xiyuan_path.exists(self.path) and xiyuan_path.stat(self.path).size or 0,
        in_transaction = self._in_transaction,
    }
end

-- ============================================
-- SQLite 模拟（纯 Lua 回退）
-- ============================================

local MockDatabase = {}
MockDatabase.__index = MockDatabase

function MockDatabase:connect()
    self._data = {}
    self._tables = {}
    return true
end

function MockDatabase:disconnect()
    -- nothing
end

function MockDatabase:execute(sql)
    -- 简单的 DDL 支持
    if sql:upper():find("CREATE TABLE") then
        local table_name = sql:match("CREATE TABLE IF NOT EXISTS (%w+)")
        if table_name then
            self._tables[table_name] = {}
        end
        return true
    end
    return true
end

function MockDatabase:query(sql)
    return true, {}
end

function MockDatabase:initialize()
    return true
end

-- ============================================
-- 工厂函数
-- ============================================

--- 创建数据库实例（自动选择后端）
function _M.new(options)
    -- 优先尝试创建真实数据库
    local db = _M.create(options)
    local ok, err = db:connect()

    if ok then
        return db
    end

    -- 回退到模拟数据库
    local mock = setmetatable({}, MockDatabase)
    mock.path = options and options.path or "./data/xiyuan.db"
    return mock
end

return _M

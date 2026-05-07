--[[
XiYuanDB.lua - XiYuan Mailbox 数据库抽象模块

汐源邮箱 - 潮汐之源，连接无限

数据库抽象层，支持 SQLite，提供：
- 连接管理
- 事务支持
- 查询构建
- 迁移系统
- 缓存
]]

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

--- XiYuanDB 数据库抽象类
-- @type XiYuanDB
local XiYuanDB = {}
XiYuanDB.__index = XiYuanDB

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- 数据库类型
XiYuanDB.TYPE = {
    SQLITE = "sqlite",
    MYSQL = "mysql",
    POSTGRESQL = "postgresql",
}

--- 查询类型
XiYuanDB.QUERY_TYPE = {
    SELECT = "select",
    INSERT = "insert",
    UPDATE = "update",
    DELETE = "delete",
    OTHER = "other",
}

--- 默认配置
local DEFAULT_CONFIG = {
    type = XiYuanDB.TYPE.SQLITE,
    filename = "xiyuan.db",
    timeout = 5000,
    check_same_thread = true,
    verbose = nil,
}

--- SQL 类型映射
local SQL_TYPE_MAP = {
    string = "TEXT",
    number = "REAL",
    boolean = "INTEGER",
    ["nil"] = "NULL",
    table = "TEXT",
    ["function"] = "TEXT",
}

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------

--- 创建数据库实例 @en Create new instance
-- @function new @en Create new instance
-- @tparam[opt] table config 配置 @en Create new instance
-- @treturn XiYuanDB 数据库实例 @en Create new instance
--- 初始化数据库 @en Initialize database
--- 创建数据库实例 @en Create database instance
-- @tparam[opt] table config 配置 @en Configuration
-- @treturn XiYuanDB 数据库实例 @en Database instance
function XiYuanDB.new(config)
    local self = setmetatable({}, XiYuanDB)

    self._config = {}
    for key, value in pairs(DEFAULT_CONFIG) do
        self._config[key] = config and config[key] or value
    end

    self._connection = nil
    self._connected = false
    self._transaction_depth = 0
    self._statement_cache = {}
    self._migrations = {}
    self._migration_table = "_schema_migrations"

    return self
end

------------------------------------------------------------------------------
-- 连接管理
------------------------------------------------------------------------------

--- 连接到数据库
-- @function connect @en Connect
-- @tparam[opt] table config 配置
-- @treturn boolean 是否成功
--- 连接到数据库 @en Connect to database
--- 连接数据库 @en Connect to database
-- @tparam[opt] table config 连接配置 @en Connection config
-- @treturn boolean 是否成功 @en Success
function XiYuanDB:connect(config)
    if config then
        for key, value in pairs(config) do
            self._config[key] = value
        end
    end

    if self._connected then
        return true
    end

    if self._config.type == XiYuanDB.TYPE.SQLITE then
        return self:_connect_sqlite()
    else
        error("Unsupported database type: " .. self._config.type)
    end
end

--- SQLite 连接
-- @function _connect_sqlite
-- @treturn boolean 是否成功
-- @local
--- 连接 SQLite @en Connect SQLite
--- 连接 SQLite @en Connect to SQLite
-- @treturn boolean 是否成功 @en Success
function XiYuanDB:_connect_sqlite()
    -- 检查是否已有 sqlite3 模块
    local sqlite3 = package.loaded.sqlite3 or require("sqlite3")
    if not sqlite3 then
        error("sqlite3 module not available")
    end

    local flags = sqlite3.OPEN_READWRITE + sqlite3.OPEN_CREATE
    local db, err = sqlite3.open(self._config.filename, flags)

    if not db then
        error("Failed to open database: " .. tostring(err))
    end

    -- WAL 模式：一写多读，避免 SQLITE_BUSY 锁冲突
    db:exec("PRAGMA journal_mode = WAL")

    -- 忙等超时 + 后续 Lua 层指数退避重试兜底
    local timeout = self._config.timeout or 5000
    db:exec("PRAGMA busy_timeout = " .. timeout)

    -- 启用外键约束
    db:exec("PRAGMA foreign_keys = ON")

    -- 同步模式（WAL 下 NORMAL 已足够安全，平衡性能与持久性）
    local sync = self._config.synchronous or "NORMAL"
    db:exec("PRAGMA synchronous = " .. sync)

    self._connection = db
    self._connected = true

    -- 创建迁移表
    self:_ensure_migration_table()

    return true
end

--- 断开连接 @en Disconnect
-- @function disconnect
--- 断开连接 @en Disconnect
--- 断开连接 @en Disconnect from database
function XiYuanDB:disconnect()
    if self._connection then
        self._connection:close()
        self._connection = nil
    end
    self._connected = false
    self._statement_cache = {}
end

--- 检查是否已连接
-- @function is_connected
-- @treturn boolean 是否已连接
--- 检查连接状态 @en Check if connected
--- 检查连接状态 @en Check if connected
-- @treturn boolean 是否已连接 @en Is connected
function XiYuanDB:is_connected()
    return self._connected
end

------------------------------------------------------------------------------
-- 执行 SQL
------------------------------------------------------------------------------

--- 执行 SQL @en Execute
-- @function execute @en Execute
-- @tparam string sql SQL 语句 @en Execute
-- @tparam[opt] mixed ... 参数 @en Execute
-- @treturn boolean, table 是否成功, 结果 @en Execute
--- 执行 SQL @en Execute SQL
--- 执行 SQL @en Execute SQL statement
-- @tparam string sql SQL 语句 @en SQL statement
-- @param ... 查询参数 @en Query parameters
-- @treturn boolean 是否成功 @en Success
function XiYuanDB:execute(sql, ...)
    if not self._connected then
        self:connect()
    end

    return self:_execute_internal(sql, {...}, self._config.max_retries or 3)
end

--- 内部执行（带指数退避重试，防范 WAL 写锁冲突）
function XiYuanDB:_execute_internal(sql, args, retries)
    local dbg = self._config.verbose

    if dbg then
        dbg("Execute: " .. sql)
    end

    local stmt, err = self._connection:prepare(sql)
    if not stmt then
        return false, { error = err, sql = sql }
    end

    -- 绑定参数
    if #args > 0 then
        for i, arg in ipairs(args) do
            local bind_ok, bind_err = stmt:bind(i, arg)
            if not bind_ok then
                stmt:finalize()
                return false, { error = bind_err, sql = sql }
            end
        end
    end

    -- 带指数退避的步骤执行
    local result = {
        changes = 0,
        last_insert_rowid = 0,
        rows = {},
    }

    local step_ok, err = stmt:step()
    if not step_ok then
        if err and err:find("BUSY") and retries > 0 then
            stmt:reset()
            -- 指数退避: 10ms, 40ms, 160ms
            local delay = (4 ^ (self._config.max_retries - retries)) * 10
            -- 简单的忙等（生产环境应使用 socket.sleep 或定时器）
            local deadline = os.clock() + delay / 1000
            while os.clock() < deadline do end
            stmt:finalize()
            return self:_execute_internal(sql, args, retries - 1)
        end
        stmt:finalize()
        return false, { error = err, sql = sql }
    end

    -- 获取结果
    local column_count = stmt:columns()
    while step_ok do
        if column_count > 0 then
            local row = {}
            for i = 0, column_count - 1 do
                local name = stmt:get_name(i)
                local value = stmt:get_value(i)
                row[name] = value
            end
            table.insert(result.rows, row)
        end
        result.changes = self._connection:changes()
        result.last_insert_rowid = self._connection:last_insert_rowid()
        step_ok, err = stmt:step()
    end

    stmt:finalize()

    if err and err ~= sqlite3.DONE then
        return false, { error = err, sql = sql }
    end

    return true, result
end

--- 执行查询
-- @function query
-- @tparam string sql SQL 语句 @en Query
-- @tparam[opt] mixed ... 参数
-- @treturn table 结果集
--- 查询数据 @en Query data
--- 查询数据 @en Query data
-- @tparam string sql SQL 语句 @en SQL statement
-- @param ... 查询参数 @en Query parameters
-- @treturn table 查询结果 @en Query results
function XiYuanDB:query(sql, ...)
    local ok, result = self:execute(sql, ...)
    if not ok then
        error(result.error or "Query failed")
    end
    return result.rows
end

--- 执行插入
-- @function insert
-- @tparam string table 表名
-- @tparam table data 数据
-- @treturn number 新记录 ID
--- 插入数据 @en Insert data
--- 插入数据 @en Insert data
-- @tparam string table_name 表名 @en Table name
-- @tparam table data 数据 @en Data
-- @treturn boolean 是否成功 @en Success
function XiYuanDB:insert(table_name, data)
    local columns = {}
    local placeholders = {}
    local values = {}

    for key, value in pairs(data) do
        table.insert(columns, self:quote_identifier(key))
        table.insert(placeholders, "?")
        table.insert(values, value)
    end

    local sql = string.format(
        "INSERT INTO %s (%s) VALUES (%s)",
        self:quote_identifier(table_name),
        table.concat(columns, ", "),
        table.concat(placeholders, ", ")
    )

    local ok, result = self:execute(sql, table.unpack(values))
    if not ok then
        error(result.error or "Insert failed")
    end

    return result.last_insert_rowid
end

--- 执行更新
-- @function update @en Update
-- @tparam string table 表名 @en Update
-- @tparam table data 数据 @en Update
-- @tparam[opt] table where 条件 @en Update
-- @treturn number 影响的行数 @en Update
--- 更新数据 @en Update data
--- 更新数据 @en Update data
-- @tparam string table_name 表名 @en Table name
-- @tparam table data 数据 @en Data
-- @tparam[opt] table where 条件 @en Where clause
-- @treturn boolean 是否成功 @en Success
function XiYuanDB:update(table_name, data, where)
    local set_parts = {}
    local values = {}

    for key, value in pairs(data) do
        table.insert(set_parts, self:quote_identifier(key) .. " = ?")
        table.insert(values, value)
    end

    local sql = string.format(
        "UPDATE %s SET %s",
        self:quote_identifier(table_name),
        table.concat(set_parts, ", ")
    )

    if where and next(where) then
        local where_sql, where_args = self:_build_where(where)
        sql = sql .. " WHERE " .. where_sql
        for _, arg in ipairs(where_args) do
            table.insert(values, arg)
        end
    end

    local ok, result = self:execute(sql, table.unpack(values))
    if not ok then
        error(result.error or "Update failed")
    end

    return result.changes
end

--- 执行删除 @en Delete
-- @function delete @en Delete
-- @tparam string table 表名 @en Delete
-- @tparam[opt] table where 条件 @en Delete
-- @treturn number 影响的行数 @en Delete
--- 删除数据 @en Delete data
--- 删除数据 @en Delete data
-- @tparam string table_name 表名 @en Table name
-- @tparam[opt] table where 条件 @en Where clause
-- @treturn boolean 是否成功 @en Success
function XiYuanDB:delete(table_name, where)
    local sql = "DELETE FROM " .. self:quote_identifier(table_name)
    local values = {}

    if where and next(where) then
        local where_sql, where_args = self:_build_where(where)
        sql = sql .. " WHERE " .. where_sql
        values = where_args
    end

    local ok, result = self:execute(sql, table.unpack(values))
    if not ok then
        error(result.error or "Delete failed")
    end

    return result.changes
end

------------------------------------------------------------------------------
-- 查询构建器
------------------------------------------------------------------------------

--- 创建查询构建器
-- @function builder
-- @treturn XiYuanQueryBuilder 查询构建器
--- 获取查询构建器 @en Get query builder
-- @treturn XiYuanQueryBuilder 查询构建器 @en Query builder
function XiYuanDB:builder()
    return XiYuanQueryBuilder.new(self)
end

--- 查询构建器 @en Create new instance
XiYuanQueryBuilder = {}
XiYuanQueryBuilder.__index = XiYuanQueryBuilder

--- 创建查询构建器 @en Create query builder
-- @tparam XiYuanDB db 数据库实例 @en Database instance
-- @treturn XiYuanQueryBuilder 查询构建器 @en Query builder
function XiYuanQueryBuilder.new(db)
    local self = setmetatable({}, XiYuanQueryBuilder)
    self._db = db
    self._type = nil
    self._table = nil
    self._columns = nil
    self._values = nil
    self._where = nil
    self._order_by = nil
    self._limit = nil
    self._offset = nil
    self._join = nil
    self._group_by = nil
    self._having = nil
    return self
end

--- 选择字段 @en Select columns
-- @tparam ... 字段列表 @en Column names
-- @treturn self 查询构建器 @en Query builder
function XiYuanQueryBuilder:select(...)
    self._type = XiYuanDB.QUERY_TYPE.SELECT
    self._columns = {...}
    return self
end

--- 指定表 @en Set FROM table
-- @tparam string table_name 表名 @en Table name
-- @treturn self 查询构建器 @en Query builder
function XiYuanQueryBuilder:from(table_name)
    self._table = table_name
    return self
end

--- 添加 WHERE 条件 @en Add WHERE condition
-- @tparam table conditions 条件 @en Conditions
-- @treturn self 查询构建器 @en Query builder
function XiYuanQueryBuilder:where(conditions)
    self._where = conditions
    return self
end

--- 排序 @en Add ORDER BY clause
-- @tparam string column 列名 @en Column name
-- @tparam[opt] string direction 方向 @en Direction
-- @treturn self 查询构建器 @en Query builder
function XiYuanQueryBuilder:order_by(column, direction)
    self._order_by = { column = column, direction = direction or "ASC" }
    return self
end

--- 限制数量 @en Add LIMIT clause
-- @tparam number count 数量 @en Count
-- @treturn self 查询构建器 @en Query builder
function XiYuanQueryBuilder:limit(count)
    self._limit = count
    return self
end

--- 偏移 @en Add OFFSET clause
-- @tparam number count 数量 @en Count
-- @treturn self 查询构建器 @en Query builder
function XiYuanQueryBuilder:offset(count)
    self._offset = count
    return self
end

--- 连接表 @en Add JOIN clause
-- @tparam string table_name 表名 @en Table name
-- @tparam string condition 条件 @en Condition
-- @tparam[opt] string join_type 连接类型 @en Join type
-- @treturn self 查询构建器 @en Query builder
function XiYuanQueryBuilder:join(table_name, condition, join_type)
    self._join = self._join or {}
    table.insert(self._join, {
        table = table_name,
        condition = condition,
        type = join_type or "INNER JOIN",
    })
    return self
end

--- 执行查询 @en Execute query
-- @treturn table 查询结果 @en Query results
function XiYuanQueryBuilder:execute()
    local sql, values = self:_build_sql()

    if self._type == XiYuanDB.QUERY_TYPE.SELECT then
        local ok, result = self._db:execute(sql, table.unpack(values))
        if not ok then
            error(result.error or "Query failed")
        end
        return result.rows
    else
        local ok, result = self._db:execute(sql, table.unpack(values))
        if not ok then
            error(result.error or "Query failed")
        end
        return result
    end
end

--- 构建 SQL @en Build SQL string
-- @treturn string SQL 语句 @en SQL statement
function XiYuanQueryBuilder:_build_sql()
    local sql_parts = {}
    local values = {}

    if self._type == XiYuanDB.QUERY_TYPE.SELECT then
        table.insert(sql_parts, "SELECT")
        if self._columns and #self._columns > 0 then
            table.insert(sql_parts, table.concat(self._columns, ", "))
        else
            table.insert(sql_parts, "*")
        end
        table.insert(sql_parts, "FROM")
        table.insert(sql_parts, self._db:quote_identifier(self._table))

        if self._join then
            for _, j in ipairs(self._join) do
                table.insert(sql_parts, j.type)
                table.insert(sql_parts, self._db:quote_identifier(j.table))
                table.insert(sql_parts, "ON")
                table.insert(sql_parts, j.condition)
            end
        end

        if self._where then
            table.insert(sql_parts, "WHERE")
            local where_sql, where_args = self._db:_build_where(self._where)
            table.insert(sql_parts, where_sql)
            for _, v in ipairs(where_args) do
                table.insert(values, v)
            end
        end

        if self._order_by then
            table.insert(sql_parts, "ORDER BY")
            table.insert(sql_parts, self._db:quote_identifier(self._order_by.column))
            table.insert(sql_parts, self._order_by.direction)
        end

        if self._limit then
            table.insert(sql_parts, "LIMIT")
            table.insert(sql_parts, tostring(self._limit))
        end

        if self._offset then
            table.insert(sql_parts, "OFFSET")
            table.insert(sql_parts, tostring(self._offset))
        end
    end

    return table.concat(sql_parts, " "), values
end

------------------------------------------------------------------------------
-- 事务
------------------------------------------------------------------------------

--- 开始事务
-- @function begin @en Begin
-- @tparam[opt] string type 事务类型: deferred|immediate|exclusive
-- @treturn boolean 是否成功
--- 开始事务 @en Begin transaction
-- @tparam[opt] string type 事务类型 @en Transaction type
-- @treturn boolean 是否成功 @en Success
function XiYuanDB:begin(type)
    if not self._connected then
        self:connect()
    end

    if self._transaction_depth > 0 then
        self._transaction_depth = self._transaction_depth + 1
        return true
    end

    type = type or "DEFERRED"
    local sql = "BEGIN " .. type .. " TRANSACTION"

    local ok, err = self._connection:exec(sql)
    if ok == sqlite3.OK or ok == sqlite3.DONE then
        self._transaction_depth = 1
        return true
    end

    return false, err
end

--- 提交事务 @en Commit
-- @function commit
-- @treturn boolean 是否成功
--- 提交事务 @en Commit transaction
-- @treturn boolean 是否成功 @en Success
function XiYuanDB:commit()
    if self._transaction_depth > 1 then
        self._transaction_depth = self._transaction_depth - 1
        return true
    end

    local ok, err = self._connection:exec("COMMIT")
    if ok == sqlite3.OK or ok == sqlite3.DONE then
        self._transaction_depth = 0
        return true
    end

    return false, err
end

--- 回滚事务 @en Rollback
-- @function rollback
-- @treturn boolean 是否成功
--- 回滚事务 @en Rollback transaction
-- @treturn boolean 是否成功 @en Success
function XiYuanDB:rollback()
    if self._transaction_depth > 1 then
        self._transaction_depth = self._transaction_depth - 1
        local ok, err = self._connection:exec("ROLLBACK")
        return ok == sqlite3.OK
    end

    local ok, err = self._connection:exec("ROLLBACK")
    if ok == sqlite3.OK then
        self._transaction_depth = 0
        return true
    end

    return false, err
end

--- 事务包装
-- @function transaction
-- @tparam function fn 事务函数
-- @treturn boolean, ... 是否成功, 结果
--- 执行事务 @en Execute function in transaction
-- @tparam function fn 执行函数 @en Function
-- @treturn boolean 是否成功 @en Success
-- @treturn string|nil 错误信息 @en Error message
function XiYuanDB:transaction(fn)
    local ok, err = self:begin()
    if not ok then
        return false, err
    end

    local success, result = pcall(fn)

    if success then
        ok, err = self:commit()
        if not ok then
            return false, err
        end
        return true, result
    else
        self:rollback()
        return false, result
    end
end

------------------------------------------------------------------------------
-- 迁移
------------------------------------------------------------------------------

--- 注册迁移
-- @function register_migration
-- @tparam number version 版本
-- @tparam string name 名称
-- @tparam function up 上移函数
-- @tparam[opt] function down 下移函数
--- 注册迁移 @en Register migration
-- @tparam number version 版本号 @en Version
-- @tparam string name 名称 @en Name
-- @tparam function up 升级函数 @en Up function
-- @tparam[opt] function down 降级函数 @en Down function
function XiYuanDB:register_migration(version, name, up, down)
    self._migrations[version] = {
        version = version,
        name = name,
        up = up,
        down = down,
    }
end

--- 确保迁移表存在
-- @function _ensure_migration_table
-- @local
--- 确保迁移表存在 @en Ensure migration table exists
function XiYuanDB:_ensure_migration_table()
    local sql = string.format([[
        CREATE TABLE IF NOT EXISTS %s (
            version INTEGER PRIMARY KEY,
            name TEXT NOT NULL,
            applied_at TEXT NOT NULL DEFAULT (datetime('now'))
        )
    ]], self._migration_table)

    self._connection:exec(sql)
end

--- 运行迁移
-- @function migrate @en Migrate
-- @tparam[opt] number target_version 目标版本
-- @treturn table 迁移结果
--- 执行迁移 @en Run migrations
-- @tparam[opt] number target_version 目标版本 @en Target version
-- @treturn boolean 是否成功 @en Success
function XiYuanDB:migrate(target_version)
    if not self._connected then
        self:connect()
    end

    -- 获取当前版本
    local current_version = self:get_current_version()

    -- 获取待应用的迁移
    local pending = {}
    for version, migration in pairs(self._migrations) do
        if version > current_version and (not target_version or version <= target_version) then
            table.insert(pending, migration)
        end
    end

    -- 按版本排序
    table.sort(pending, function(a, b)
        return a.version < b.version
    end)

    local results = {
        applied = {},
        errors = {},
    }

    -- 应用迁移
    for _, migration in ipairs(pending) do
        local ok, err = self:transaction(function()
            migration.up(self)
            self:execute(
                "INSERT OR REPLACE INTO " .. self._migration_table .. " (version, name) VALUES (?, ?)",
                migration.version,
                migration.name
            )
        end)

        if ok then
            table.insert(results.applied, migration)
        else
            table.insert(results.errors, {
                migration = migration,
                error = err,
            })
            break
        end
    end

    return results
end

--- 获取当前版本
-- @function get_current_version
-- @treturn number 当前版本
--- 获取当前版本 @en Get current version
-- @treturn number 版本号 @en Version
function XiYuanDB:get_current_version()
    local rows = self:query("SELECT MAX(version) as version FROM " .. self._migration_table)
    return rows and rows[1] and rows[1].version or 0
end

--- 回滚迁移
-- @function rollback @en Rollback
-- @tparam number steps 回滚步数
-- @treturn table 回滚结果
--- 回滚迁移 @en Rollback migrations
-- @tparam[opt] number steps 回滚步数 @en Steps
-- @treturn boolean 是否成功 @en Success
function XiYuanDB:rollback(steps)
    steps = steps or 1

    local results = {
        rolled_back = {},
        errors = {},
    }

    for i = 1, steps do
        local rows = self:query(
            "SELECT version, name FROM " .. self._migration_table .. " ORDER BY version DESC LIMIT 1"
        )

        if not rows or #rows == 0 then
            break
        end

        local current = rows[1]
        local migration = self._migrations[current.version]

        if not migration or not migration.down then
            table.insert(results.errors, {
                version = current.version,
                error = "No down migration available",
            })
            break
        end

        local ok, err = self:transaction(function()
            migration.down(self)
            self:execute("DELETE FROM " .. self._migration_table .. " WHERE version = ?", current.version)
        end)

        if ok then
            table.insert(results.rolled_back, migration)
        else
            table.insert(results.errors, {
                migration = migration,
                error = err,
            })
            break
        end
    end

    return results
end

------------------------------------------------------------------------------
-- 工具方法
------------------------------------------------------------------------------

--- 转义标识符
-- @function quote_identifier
-- @tparam string identifier 标识符
-- @treturn string 转义后的标识符
--- 转义标识符 @en Quote identifier
-- @tparam string identifier 标识符 @en Identifier
-- @treturn string 转义后的标识符 @en Quoted identifier
function XiYuanDB:quote_identifier(identifier)
    if self._config.type == XiYuanDB.TYPE.SQLITE then
        return '"' .. identifier:gsub('"', '""') .. '"'
    end
    return "`" .. identifier:gsub("`", "``") .. "`"
end

--- 转义值
-- @function quote
-- @tparam mixed value 值
-- @treturn string 转义后的值
--- 转义值 @en Quote value
-- @tparam mixed value 值 @en Value
-- @treturn string 转义后的值 @en Quoted value
function XiYuanDB:quote(value)
    if value == nil then
        return "NULL"
    elseif type(value) == "boolean" then
        return value and "1" or "0"
    elseif type(value) == "number" then
        return tostring(value)
    else
        return "'" .. tostring(value):gsub("'", "''") .. "'"
    end
end

--- 获取 SQL 类型
-- @function get_sql_type
-- @tparam mixed value 值
-- @treturn string SQL 类型
--- 获取 SQL 类型 @en Get SQL type
-- @tparam mixed value 值 @en Value
-- @treturn string SQL 类型 @en SQL type
function XiYuanDB:get_sql_type(value)
    local lua_type = type(value)
    return SQL_TYPE_MAP[lua_type] or "TEXT"
end

--- 构建 WHERE 条件
-- @function _build_where
-- @tparam table conditions 条件
-- @treturn string, table SQL, 参数
-- @local
--- 构建 WHERE 条件 @en Build WHERE clause
-- @tparam table conditions 条件 @en Conditions
-- @treturn string WHERE 子句 @en WHERE clause
function XiYuanDB:_build_where(conditions)
    local parts = {}
    local values = {}

    for raw_key, value in pairs(conditions) do
        local op = "="
        local key = raw_key

        -- 解析操作符
        if type(key) == "string" then
            if key:match("%s+$") then
                local last_space = key:find("%s+%w+$")
                if last_space then
                    op = key:sub(last_space + 1)
                    key = key:sub(1, last_space - 1)
                end
            end
        end

        local column = self:quote_identifier(key)

        if value == nil then
            if op == "=" then
                table.insert(parts, column .. " IS NULL")
            else
                table.insert(parts, column .. " IS NOT NULL")
            end
        elseif type(value) == "table" then
            -- IN 或 BETWEEN
            if #value > 0 then
                local placeholders = {}
                for _, v in ipairs(value) do
                    table.insert(placeholders, "?")
                    table.insert(values, v)
                end
                table.insert(parts, column .. " IN (" .. table.concat(placeholders, ", ") .. ")")
            end
        else
            table.insert(parts, column .. " " .. op .. " ?")
            table.insert(values, value)
        end
    end

    return table.concat(parts, " AND "), values
end

--- 创建表
-- @function create_table
-- @tparam string name 表名
-- @tparam table columns 列定义
-- @tparam[opt] table options 选项
--- 创建表 @en Create table
-- @tparam string name 表名 @en Table name
-- @tparam table columns 列定义 @en Column definitions
-- @tparam[opt] table options 选项 @en Options
-- @treturn boolean 是否成功 @en Success
function XiYuanDB:create_table(name, columns, options)
    options = options or {}

    local column_defs = {}
    for col_name, col_def in pairs(columns) do
        local def = self:quote_identifier(col_name) .. " " .. col_def.type
        if col_def.primary_key then
            def = def .. " PRIMARY KEY"
            if col_def.auto_increment then
                def = def .. " AUTOINCREMENT"
            end
        end
        if col_def.not_null then
            def = def .. " NOT NULL"
        end
        if col_def.unique then
            def = def .. " UNIQUE"
        end
        if col_def.default ~= nil then
            def = def .. " DEFAULT " .. self:quote(col_def.default)
        end
        table.insert(column_defs, def)
    end

    local sql = "CREATE TABLE IF NOT EXISTS " .. self:quote_identifier(name) .. " (\n"
    sql = sql .. "  " .. table.concat(column_defs, ",\n  ")
    sql = sql .. "\n)"

    if options.without_rowid then
        sql = sql .. " WITHOUT ROWID"
    end

    return self:execute(sql)
end

--- 删除表
-- @function drop_table
-- @tparam string name 表名
-- @tparam[opt] boolean if_exists IF EXISTS
--- 删除表 @en Drop table
-- @tparam string name 表名 @en Table name
-- @tparam[opt] boolean if_exists 是否存在才删除 @en IF EXISTS
-- @treturn boolean 是否成功 @en Success
function XiYuanDB:drop_table(name, if_exists)
    local sql = "DROP TABLE"
    if if_exists then
        sql = sql .. " IF EXISTS"
    end
    sql = sql .. " " .. self:quote_identifier(name)
    return self:execute(sql)
end

--- 检查表是否存在
-- @function table_exists
-- @tparam string name 表名
-- @treturn boolean 是否存在
--- 检查表是否存在 @en Check if table exists
-- @tparam string name 表名 @en Table name
-- @treturn boolean 是否存在 @en Exists
function XiYuanDB:table_exists(name)
    local rows = self:query(
        "SELECT name FROM sqlite_master WHERE type='table' AND name=?",
        name
    )
    return rows and #rows > 0
end

--- 获取表信息
-- @function get_table_info
-- @tparam string name 表名
-- @treturn table 表信息
--- 获取表信息 @en Get table info
-- @tparam string name 表名 @en Table name
-- @treturn table 表信息 @en Table info
function XiYuanDB:get_table_info(name)
    return self:query("PRAGMA table_info(" .. self:quote_identifier(name) .. ")")
end

------------------------------------------------------------------------------
-- 缓存
------------------------------------------------------------------------------

--- 清除语句缓存
-- @function clear_cache
--- 清空缓存 @en Clear statement cache
function XiYuanDB:clear_cache()
    self._statement_cache = {}
end

--- 获取缓存语句
-- @function get_cached_statement
-- @tparam string sql SQL
-- @treturn userdata|nil 语句
--- 获取缓存的语句 @en Get cached statement
-- @tparam string sql SQL 语句 @en SQL statement
-- @treturn userdata|nil 预处理语句 @en Prepared statement
function XiYuanDB:get_cached_statement(sql)
    return self._statement_cache[sql]
end

--- 缓存语句
-- @function cache_statement
-- @tparam string sql SQL
-- @tparam userdata stmt 语句
--- 缓存语句 @en Cache statement
-- @tparam string sql SQL 语句 @en SQL statement
-- @tparam userdata stmt 预处理语句 @en Prepared statement
function XiYuanDB:cache_statement(sql, stmt)
    self._statement_cache[sql] = stmt
end

------------------------------------------------------------------------------
-- 元方法
------------------------------------------------------------------------------

--- 转为字符串 @en Convert to string
-- @treturn string 字符串表示 @en String representation
function XiYuanDB:__tostring()
    return string.format("XiYuanDB<%s, connected=%s>",
        self._config.type,
        tostring(self._connected)
    )
end

--- 垃圾回收 @en Garbage collection
function XiYuanDB:__gc()
    self:disconnect()
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanDB

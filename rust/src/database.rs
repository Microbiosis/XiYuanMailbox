// database.rs — WAL 模式 SQLite 数据库
//
// 强制开启 WAL (Write-Ahead Logging) 模式，
// 为邮件元数据查询提供 Rust 原生性能路径。
// 未来 api.rs 可直接调用本模块，绕过 Lua 层的 LuaSQL。

use rusqlite::{Connection, OpenFlags, Result as SqlResult, params};
use std::path::Path;
use std::sync::{Arc, Mutex};
use tracing::{info, debug, error};

/// 数据库连接（线程安全包装）
pub struct Database {
    conn: Arc<Mutex<Connection>>,
    path: String,
}

/// 邮件元数据行
#[derive(Debug, Clone)]
pub struct MailRow {
    pub id: String,
    pub message_id: Option<String>,
    pub from: String,
    pub to_: String,
    pub cc: Option<String>,
    pub subject: String,
    pub body_text: Option<String>,
    pub date: Option<String>,
    pub is_read: bool,
    pub is_starred: bool,
    pub folder: String,
    pub size: u64,
}

impl Database {
    /// 打开数据库，强制启用 WAL 模式和性能优化
    pub fn open(path: impl AsRef<Path>) -> Result<Self, String> {
        let path = path.as_ref();
        let path_str = path.to_string_lossy().to_string();

        info!("打开数据库: {}", path_str);

        let conn = Connection::open(path).map_err(|e| {
            error!("无法打开数据库 {}: {}", path_str, e);
            e.to_string()
        })?;

        // ═══════════════════════════════════════════════════
        // WAL 模式 — 读写并发，避免读阻塞写
        // ═══════════════════════════════════════════════════
        conn.pragma_update(None, "journal_mode", "WAL")
            .map_err(|e| format!("启用 WAL 失败: {}", e))?;
        info!("  journal_mode = WAL");

        // synchronous=NORMAL — 安全性与性能的平衡点
        // WAL 模式下 NORMAL 不会导致损坏，仅丢失最近一次事务
        conn.pragma_update(None, "synchronous", "NORMAL")
            .map_err(|e| format!("设置 synchronous 失败: {}", e))?;
        debug!("  synchronous = NORMAL");

        // cache_size 负值表示 KB，-64000 ≈ 64MB 页缓存
        conn.pragma_update(None, "cache_size", -64000)
            .map_err(|e| format!("设置 cache_size 失败: {}", e))?;
        debug!("  cache_size = 64MB");

        // 启用外键约束
        conn.execute("PRAGMA foreign_keys = ON", [])
            .map_err(|e| format!("启用外键失败: {}", e))?;
        debug!("  foreign_keys = ON");

        // 启用内存映射 I/O
        conn.pragma_update(None, "mmap_size", 268435456_i64) // 256MB
            .map_err(|e| format!("设置 mmap_size 失败: {}", e))?;
        debug!("  mmap_size = 256MB");

        // WAL 自动检查点阈值
        conn.pragma_update(None, "wal_autocheckpoint", 1000)
            .map_err(|e| format!("设置 wal_autocheckpoint 失败: {}", e))?;
        debug!("  wal_autocheckpoint = 1000");

        info!("数据库初始化完成: {}", path_str);

        Ok(Self {
            conn: Arc::new(Mutex::new(conn)),
            path: path_str,
        })
    }

    /// 执行写操作（INSERT/UPDATE/DELETE）
    pub fn execute(&self, sql: &str, params: &[&dyn rusqlite::types::ToSql]) -> Result<usize, String> {
        let conn = self.conn.lock().map_err(|e| format!("获取数据库锁失败: {}", e))?;
        conn.execute(sql, params)
            .map_err(|e| format!("SQL 执行失败: {}", e))
    }

    /// 查询单行
    pub fn query_row<T, F>(&self, sql: &str, params: &[&dyn rusqlite::types::ToSql], f: F) -> Result<T, String>
    where
        F: FnOnce(&rusqlite::Row) -> SqlResult<T>,
    {
        let conn = self.conn.lock().map_err(|e| format!("获取数据库锁失败: {}", e))?;
        conn.query_row(sql, params, f)
            .map_err(|e| format!("查询失败: {}", e))
    }

    /// 查询多行
    pub fn query_map<T, F>(&self, sql: &str, params: &[&dyn rusqlite::types::ToSql], f: F) -> Result<Vec<T>, String>
    where
        F: Fn(&rusqlite::Row) -> SqlResult<T>,
    {
        let conn = self.conn.lock().map_err(|e| format!("获取数据库锁失败: {}", e))?;
        let mut stmt = conn.prepare(sql).map_err(|e| format!("准备语句失败: {}", e))?;
        let rows = stmt.query_map(params, f)
            .map_err(|e| format!("执行查询失败: {}", e))?;

        let mut results = Vec::new();
        for row in rows {
            results.push(row.map_err(|e| format!("读取行失败: {}", e))?);
        }
        Ok(results)
    }

    /// 批量插入（事务包装）
    pub fn batch_execute(&self, statements: &[&str]) -> Result<(), String> {
        let conn = self.conn.lock().map_err(|e| format!("获取数据库锁失败: {}", e))?;
        conn.execute("BEGIN IMMEDIATE", [])
            .map_err(|e| format!("开始事务失败: {}", e))?;

        for (i, sql) in statements.iter().enumerate() {
            if let Err(e) = conn.execute(sql, []) {
                let _ = conn.execute("ROLLBACK", []);
                return Err(format!("语句 {} 失败: {} (SQL: {})", i, e, sql));
            }
        }

        conn.execute("COMMIT", [])
            .map_err(|e| format!("提交事务失败: {}", e))?;
        Ok(())
    }

    /// 获取数据库文件路径
    pub fn path(&self) -> &str {
        &self.path
    }

    /// 获取数据库文件大小（字节）
    pub fn file_size(&self) -> Result<u64, String> {
        std::fs::metadata(&self.path)
            .map(|m| m.len())
            .map_err(|e| format!("获取文件大小失败: {}", e))
    }

    /// 获取 WAL 文件大小
    pub fn wal_size(&self) -> Option<u64> {
        let wal_path = format!("{}-wal", self.path);
        std::fs::metadata(&wal_path).map(|m| m.len()).ok()
    }

    /// WAL 检查点（主动截断 WAL 文件）
    pub fn checkpoint(&self) -> Result<(), String> {
        let conn = self.conn.lock().map_err(|e| format!("获取数据库锁失败: {}", e))?;
        conn.execute("PRAGMA wal_checkpoint(TRUNCATE)", [])
            .map_err(|e| format!("WAL checkpoint 失败: {}", e))?;
        debug!("WAL checkpoint 完成");
        Ok(())
    }

    /// 关闭数据库连接
    pub fn close(self) -> Result<(), String> {
        // 关闭前执行 checkpoint
        self.checkpoint()?;

        let conn = Arc::try_unwrap(self.conn)
            .map_err(|_| "仍有其他引用持有数据库连接".to_string())?
            .into_inner()
            .map_err(|e| format!("获取内部连接失败: {}", e))?;

        conn.close().map_err(|(_, e)| format!("关闭数据库失败: {}", e))?;
        info!("数据库已关闭: {}", self.path);
        Ok(())
    }
}

// ═══════════════════════════════════════════════════════════
// 测试
// ═══════════════════════════════════════════════════════════

#[cfg(test)]
mod tests {
    use super::*;
    use std::fs;

    #[test]
    fn test_open_and_wal_mode() {
        let path = "test_wal.db";
        let _ = fs::remove_file(path);

        let db = Database::open(path).unwrap();

        // 验证 WAL 模式
        let journal_mode: String = db.query_row(
            "PRAGMA journal_mode",
            rusqlite::params![],
            |row| row.get(0),
        ).unwrap();
        assert_eq!(journal_mode.to_lowercase(), "wal");

        db.close().unwrap();
        let _ = fs::remove_file(path);
        let _ = fs::remove_file(format!("{}-wal", path));
        let _ = fs::remove_file(format!("{}-shm", path));
    }

    #[test]
    fn test_execute_and_query() {
        let path = "test_crud.db";
        let _ = fs::remove_file(path);

        let db = Database::open(path).unwrap();

        db.execute(
            "CREATE TABLE IF NOT EXISTS test (id INTEGER PRIMARY KEY, name TEXT NOT NULL)",
            &[],
        ).unwrap();

        let rows = db.execute(
            "INSERT INTO test (name) VALUES (?1)",
            &[&"hello"],
        ).unwrap();
        assert_eq!(rows, 1);

        let name: String = db.query_row(
            "SELECT name FROM test WHERE id = 1",
            rusqlite::params![],
            |row| row.get(0),
        ).unwrap();
        assert_eq!(name, "hello");

        db.close().unwrap();
        let _ = fs::remove_file(path);
        let _ = fs::remove_file(format!("{}-wal", path));
        let _ = fs::remove_file(format!("{}-shm", path));
    }
}

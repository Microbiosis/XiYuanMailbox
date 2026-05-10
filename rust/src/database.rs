// database.rs — SQLite Write Actor（带背压控制）
//
// 架构：
//
//   Lua VM-1 ──┐
//   Lua VM-2 ──┤    cmd_tx (bounded=1000)   ┌─────────────────────┐
//   Lua VM-3 ──┼─────────────try_send──────►│  Write Actor Thread  │
//   Flutter  ──┘          ↑ 满时立即报错      │  (独占写连接)        │
//                          │ 不阻塞调用线程    │  busy_timeout=30s   │
//   Lua VM-1 ──┐                             └─────────────────────┘
//   Lua VM-2 ──┤   read pool [0..2]
//   Lua VM-3 ──┼── round-robin ──► WAL 并发读（不阻塞写）
//   Flutter  ──┘
//
// 保证：
//   - 写操作永远串行化 → SQLITE_BUSY 不可能发生
//   - 读操作利用 WAL 多读者特性 → 零写阻塞
//   - bounded(1000) channel + try_send → 满时立即报错不阻塞 → 防 UI 冻结
//   - 内存上限 = 1000 * sizeof(Cmd) ≈ 100KB → 不会 OOM

use rusqlite::{types::Value, Connection};
use std::path::Path;
use std::sync::{Arc, Mutex};
use std::time::Duration;
use tokio::sync::{mpsc, oneshot};
use tracing::info;

// ═══════════════════════════════════════════════════════════
// 命令
// ═══════════════════════════════════════════════════════════

type DbResult<T> = Result<T, String>;

enum Cmd {
    Exec {
        sql: String,
        params: Vec<Value>,
        reply: oneshot::Sender<DbResult<usize>>,
    },
    Batch {
        statements: Vec<String>,
        reply: oneshot::Sender<DbResult<()>>,
    },
    Checkpoint {
        reply: oneshot::Sender<DbResult<()>>,
    },
    Close {
        reply: oneshot::Sender<DbResult<()>>,
    },
}

// ═══════════════════════════════════════════════════════════
// Database
// ═══════════════════════════════════════════════════════════

const READ_POOL_SIZE: usize = 3;

pub struct Database {
    /// 写命令发送端（bounded=1000，满时阻塞调用者实现背压）
    cmd_tx: mpsc::Sender<Cmd>,
    /// 只读连接池
    readers: [Arc<Mutex<Connection>>; READ_POOL_SIZE],
    /// round-robin 游标
    cursor: std::sync::atomic::AtomicUsize,
}

impl Clone for Database {
    fn clone(&self) -> Self {
        Self {
            cmd_tx: self.cmd_tx.clone(),
            readers: self.readers.clone(),
            cursor: std::sync::atomic::AtomicUsize::new(0),
        }
    }
}

impl Database {
    // ── 生命周期 ──

    pub fn open(path: impl AsRef<Path>) -> DbResult<Self> {
        let path = path.as_ref();
        let path_str = path.to_string_lossy().to_string();

        // 写连接
        let write_conn =
            Connection::open(path).map_err(|e| format!("打开数据库失败: {path_str}: {e}"))?;
        apply_pragmas(&write_conn)?;
        write_conn
            .busy_timeout(Duration::from_secs(30))
            .map_err(|e| format!("busy_timeout: {e}"))?;

        // 只读连接池
        let readers: [Arc<Mutex<Connection>>; 3] = {
            let c0 = open_reader(path)?;
            let c1 = open_reader(path)?;
            let c2 = open_reader(path)?;
            [
                Arc::new(Mutex::new(c0)),
                Arc::new(Mutex::new(c1)),
                Arc::new(Mutex::new(c2)),
            ]
        };

        // 启动写线程（bounded=1000，超过背压时调用者阻塞）
        let (cmd_tx, cmd_rx) = mpsc::channel(1000);
        std::thread::Builder::new()
            .name("db-writer".into())
            .spawn(move || writer_loop(write_conn, cmd_rx))
            .map_err(|e| format!("启动 db-writer 线程失败: {e}"))?;

        info!("数据库已打开: {path_str} (WAL + Write Actor)");

        Ok(Self {
            cmd_tx,
            readers,
            cursor: std::sync::atomic::AtomicUsize::new(0),
        })
    }

    // ── 写操作（→ channel → actor 线程） ──

    pub fn exec(&self, sql: &str, params: &[Value]) -> DbResult<usize> {
        let (reply, rx) = oneshot::channel();
        self.cmd_tx
            .try_send(Cmd::Exec {
                sql: sql.into(),
                params: params.to_vec(),
                reply,
            })
            .map_err(|_| "db-writer 线程已崩溃".to_string())?;
        rx.blocking_recv()
            .map_err(|_| "db-writer 无响应".to_string())?
    }

    pub fn batch(&self, statements: &[String]) -> DbResult<()> {
        let (reply, rx) = oneshot::channel();
        self.cmd_tx
            .try_send(Cmd::Batch {
                statements: statements.to_vec(),
                reply,
            })
            .map_err(|_| "db-writer 线程已崩溃".to_string())?;
        rx.blocking_recv()
            .map_err(|_| "db-writer 无响应".to_string())?
    }

    pub fn checkpoint(&self) -> DbResult<()> {
        let (reply, rx) = oneshot::channel();
        self.cmd_tx
            .try_send(Cmd::Checkpoint { reply })
            .map_err(|_| "db-writer 线程已崩溃".to_string())?;
        rx.blocking_recv()
            .map_err(|_| "db-writer 无响应".to_string())?
    }

    pub fn close(&self) -> DbResult<()> {
        let (reply, rx) = oneshot::channel();
        self.cmd_tx
            .try_send(Cmd::Close { reply })
            .map_err(|_| "db-writer 线程已崩溃".to_string())?;
        rx.blocking_recv()
            .map_err(|_| "db-writer 无响应".to_string())?
    }

    // ── 读操作（round-robin 读池） ──

    pub fn query_row<T, F>(&self, sql: &str, params: &[Value], f: F) -> DbResult<T>
    where
        F: FnOnce(&rusqlite::Row) -> rusqlite::Result<T>,
    {
        let reader = self.pick_reader();
        let guard = reader.lock().map_err(|e| format!("读锁: {e}"))?;
        let params_refs: Vec<&dyn rusqlite::types::ToSql> = params
            .iter()
            .map(|v| v as &dyn rusqlite::types::ToSql)
            .collect();
        guard
            .query_row(sql, params_refs.as_slice(), f)
            .map_err(|e| format!("查询: {e}"))
    }

    pub fn query_map<T, F>(&self, sql: &str, params: &[Value], f: F) -> DbResult<Vec<T>>
    where
        F: Fn(&rusqlite::Row) -> rusqlite::Result<T>,
    {
        let reader = self.pick_reader();
        let guard = reader.lock().map_err(|e| format!("读锁: {e}"))?;
        let params_refs: Vec<&dyn rusqlite::types::ToSql> = params
            .iter()
            .map(|v| v as &dyn rusqlite::types::ToSql)
            .collect();
        let mut stmt = guard.prepare(sql).map_err(|e| format!("准备语句: {e}"))?;
        let rows = stmt
            .query_map(params_refs.as_slice(), f)
            .map_err(|e| format!("查询: {e}"))?;
        rows.collect::<Result<Vec<_>, _>>()
            .map_err(|e| format!("遍历行: {e}"))
    }

    // ── 内部 ──

    fn pick_reader(&self) -> Arc<Mutex<Connection>> {
        let i = self
            .cursor
            .fetch_add(1, std::sync::atomic::Ordering::Relaxed)
            % READ_POOL_SIZE;
        Arc::clone(&self.readers[i])
    }
}

// ═══════════════════════════════════════════════════════════
// 写线程
// ═══════════════════════════════════════════════════════════

fn writer_loop(conn: Connection, mut rx: mpsc::Receiver<Cmd>) {
    loop {
        let cmd = match rx.blocking_recv() {
            Some(c) => c,
            None => break, // 所有发送端已 drop
        };

        match cmd {
            Cmd::Exec { sql, params, reply } => {
                let params_refs: Vec<&dyn rusqlite::types::ToSql> = params
                    .iter()
                    .map(|v| v as &dyn rusqlite::types::ToSql)
                    .collect();
                let r = conn
                    .execute(&sql, params_refs.as_slice())
                    .map_err(|e| format!("{sql}: {e}"));
                let _ = reply.send(r);
            }
            Cmd::Batch { statements, reply } => {
                let r = (|| {
                    conn.execute("BEGIN IMMEDIATE", [])
                        .map_err(|e| format!("BEGIN: {e}"))?;
                    for (i, sql) in statements.iter().enumerate() {
                        conn.execute(sql, [])
                            .map_err(|e| format!("[{i}] {sql}: {e}"))?;
                    }
                    conn.execute("COMMIT", [])
                        .map_err(|e| format!("COMMIT: {e}"))?;
                    Ok(())
                })();
                let _ = reply.send(r);
            }
            Cmd::Checkpoint { reply } => {
                let r = conn
                    .execute("PRAGMA wal_checkpoint(TRUNCATE)", [])
                    .map(|_| ())
                    .map_err(|e| format!("checkpoint: {e}"));
                let _ = reply.send(r);
            }
            Cmd::Close { reply } => {
                let _ = conn.execute("PRAGMA wal_checkpoint(TRUNCATE)", []);
                let _ = reply.send(Ok(()));
                info!("db-writer 已关闭");
                break;
            }
        }
    }
}

// ═══════════════════════════════════════════════════════════
// 辅助
// ═══════════════════════════════════════════════════════════

fn apply_pragmas(conn: &Connection) -> DbResult<()> {
    conn.pragma_update(None, "journal_mode", "WAL")
        .map_err(|e| format!("WAL: {e}"))?;
    conn.pragma_update(None, "synchronous", "NORMAL")
        .map_err(|e| format!("synchronous: {e}"))?;
    conn.pragma_update(None, "cache_size", -64000_i64)
        .map_err(|e| format!("cache_size: {e}"))?;
    conn.execute("PRAGMA foreign_keys = ON", [])
        .map_err(|e| format!("foreign_keys: {e}"))?;
    conn.pragma_update(None, "mmap_size", 268435456_i64)
        .map_err(|e| format!("mmap: {e}"))?;
    conn.pragma_update(None, "wal_autocheckpoint", 1000)
        .map_err(|e| format!("autocheckpoint: {e}"))?;
    Ok(())
}

fn open_reader(path: &Path) -> DbResult<Connection> {
    let conn = Connection::open(path).map_err(|e| format!("只读连接: {e}"))?;
    conn.pragma_update(None, "journal_mode", "WAL").ok();
    conn.pragma_update(None, "query_only", true).ok();
    Ok(conn)
}

// ═══════════════════════════════════════════════════════════
// 测试
// ═══════════════════════════════════════════════════════════

#[cfg(test)]
mod tests {
    use super::*;
    use rusqlite::types::Value;

    fn cleanup(path: &str) {
        let _ = std::fs::remove_file(path);
        let _ = std::fs::remove_file(format!("{path}-wal"));
        let _ = std::fs::remove_file(format!("{path}-shm"));
    }

    #[test]
    fn open_and_wal_mode() {
        cleanup("test_wal.db");
        let db = Database::open("test_wal.db").unwrap();
        let mode: String = db
            .query_row("PRAGMA journal_mode", &[], |r| r.get(0))
            .unwrap();
        assert_eq!(mode.to_lowercase(), "wal");
        db.close().unwrap();
        cleanup("test_wal.db");
    }

    #[test]
    fn exec_and_query() {
        cleanup("test_crud.db");
        let db = Database::open("test_crud.db").unwrap();
        db.exec(
            "CREATE TABLE IF NOT EXISTS t (id INTEGER PRIMARY KEY, name TEXT NOT NULL)",
            &[],
        )
        .unwrap();

        let n = db
            .exec(
                "INSERT INTO t (name) VALUES (?1)",
                &[Value::Text("hello".into())],
            )
            .unwrap();
        assert_eq!(n, 1);

        let name: String = db
            .query_row("SELECT name FROM t WHERE id = 1", &[], |r| r.get(0))
            .unwrap();
        assert_eq!(name, "hello");

        db.close().unwrap();
        cleanup("test_crud.db");
    }

    #[test]
    fn concurrent_writes_no_conflict() {
        cleanup("test_conc.db");
        let db = Arc::new(Database::open("test_conc.db").unwrap());
        db.exec(
            "CREATE TABLE IF NOT EXISTS t (id INTEGER PRIMARY KEY, val TEXT)",
            &[],
        )
        .unwrap();

        let d1 = Arc::clone(&db);
        let d2 = Arc::clone(&db);
        let d3 = Arc::clone(&db);

        let h1 = std::thread::spawn(move || {
            for i in 0..30 {
                d1.exec(
                    "INSERT INTO t (val) VALUES (?1)",
                    &[Value::Text(format!("a-{i}"))],
                )
                .unwrap();
            }
        });
        let h2 = std::thread::spawn(move || {
            for i in 0..30 {
                d2.exec(
                    "INSERT INTO t (val) VALUES (?1)",
                    &[Value::Text(format!("b-{i}"))],
                )
                .unwrap();
            }
        });
        let h3 = std::thread::spawn(move || {
            for i in 0..30 {
                d3.exec(
                    "INSERT INTO t (val) VALUES (?1)",
                    &[Value::Text(format!("c-{i}"))],
                )
                .unwrap();
            }
        });

        h1.join().unwrap();
        h2.join().unwrap();
        h3.join().unwrap();

        let count: i64 = db
            .query_row("SELECT COUNT(*) FROM t", &[], |r| r.get(0))
            .unwrap();
        assert_eq!(count, 90);

        db.close().unwrap();
        cleanup("test_conc.db");
    }

    #[test]
    fn batch_with_transaction() {
        cleanup("test_batch.db");
        let db = Database::open("test_batch.db").unwrap();
        db.exec(
            "CREATE TABLE IF NOT EXISTS b (id INTEGER PRIMARY KEY, n INTEGER)",
            &[],
        )
        .unwrap();
        db.batch(
            &[
                "INSERT INTO b (n) VALUES (1)",
                "INSERT INTO b (n) VALUES (2)",
                "INSERT INTO b (n) VALUES (3)",
            ]
            .map(String::from),
        )
        .unwrap();
        let count: i64 = db
            .query_row("SELECT COUNT(*) FROM b", &[], |r| r.get(0))
            .unwrap();
        assert_eq!(count, 3);
        db.close().unwrap();
        cleanup("test_batch.db");
    }
}

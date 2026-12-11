// store.rs — 双核写引擎 (Write Actor 模式)
//
// 红写 (redb):   同步落盘，立即 commit，断电不丢
// 蓝写 (Tantivy): 异步微批，Indexer 守护 500ms/1000 条触发

use redb::{Database, ReadableDatabase, ReadableTable}; // redb 4.x: begin_read() 是 trait 方法, 须显式导入
// Source: https://docs.rs/redb/4.1.0/redb/trait.ReadableDatabase.html
use std::path::Path;
use std::sync::Arc;
use std::time::Duration;
use tantivy::{Index, Term};
use tokio::sync::{mpsc, oneshot};
use tracing::{info, warn};

use crate::storage::schema::{
    CURRENT_VERSION, MailSchema, TABLE_ACCOUNTS, TABLE_CONTACTS, TABLE_MAILS, TABLE_META,
    TABLE_OFFLINE, TABLE_RULES, TABLE_SENTINEL_ACTIVITIES, TABLE_SENTINEL_POLICIES, TABLE_SETTINGS,
};
use crate::storage::types::{Account, Contact, Mail, MailPatch};

#[derive(Debug, thiserror::Error)]
pub enum StoreError {
    #[error("redb: {0}")]
    Redb(String),
    #[error("tantivy: {0}")]
    Tantivy(String),
    #[error("写通道已满")]
    ChannelFull,
    #[error("写 Actor 已退出")]
    ActorGone,
    #[error("不能在 Tokio 运行时上下文中阻塞等待存储")]
    BlockingInAsyncContext,
    #[error("序列化: {0}")]
    Serialize(String),
    #[error("未找到: {0}")]
    NotFound(String),
}

impl From<redb::TransactionError> for StoreError {
    fn from(e: redb::TransactionError) -> Self {
        Self::Redb(e.to_string())
    }
}
impl From<redb::TableError> for StoreError {
    fn from(e: redb::TableError) -> Self {
        Self::Redb(e.to_string())
    }
}
impl From<redb::StorageError> for StoreError {
    fn from(e: redb::StorageError) -> Self {
        Self::Redb(e.to_string())
    }
}
impl From<redb::CommitError> for StoreError {
    fn from(e: redb::CommitError) -> Self {
        Self::Redb(e.to_string())
    }
}

pub type StoreResult<T> = Result<T, StoreError>;

pub enum WriteCmd {
    PutMail {
        mail: Mail,
        reply: oneshot::Sender<StoreResult<()>>,
    },
    PutMailBatch {
        mails: Vec<Mail>,
        reply: oneshot::Sender<StoreResult<()>>,
    },
    PatchMailMeta {
        patch: MailPatch,
        reply: oneshot::Sender<StoreResult<()>>,
    },
    DeleteMail {
        id: String,
        reply: oneshot::Sender<StoreResult<()>>,
    },
    PutAccount {
        account: Account,
        reply: oneshot::Sender<StoreResult<()>>,
    },
    DeleteAccount {
        id: String,
        reply: oneshot::Sender<StoreResult<()>>,
    },
    /// 仅更新 redb 中的元数据，不触发 Tantivy 索引更新
    /// 用于 is_read / is_starred 等高频状态字段
    PatchMailMetaRedbOnly {
        patch: MailPatch,
        reply: oneshot::Sender<StoreResult<()>>,
    },
    Shutdown {
        reply: oneshot::Sender<StoreResult<()>>,
    },
}

enum IndexCmd {
    Reindex { mail: Box<Mail> },
    ReindexBatch { mails: Vec<Mail> },
    Delete { id: String },
}

pub struct Store {
    cmd_tx: mpsc::Sender<WriteCmd>,
    redb: Arc<Database>,
    pub schema: Arc<MailSchema>,
}

impl Store {
    /// 低阶构造 — 接受已构建的组件（可测试缝）
    pub fn spawn(db: Arc<Database>, index: Index, schema: Arc<MailSchema>) -> StoreResult<Self> {
        {
            let txn = db.begin_write()?;
            // 确保所有表在首次运行时被创建（redb 的 open_table 在写事务中自动建表）
            txn.open_table(TABLE_META)?
                .insert("schema_version", CURRENT_VERSION)?;
            let _ = txn.open_table(TABLE_MAILS)?;
            let _ = txn.open_table(TABLE_ACCOUNTS)?;
            let _ = txn.open_table(TABLE_CONTACTS)?;
            let _ = txn.open_table(TABLE_OFFLINE)?;
            let _ = txn.open_table(TABLE_RULES)?;
            let _ = txn.open_table(TABLE_SETTINGS)?;
            let _ = txn.open_table(TABLE_SENTINEL_ACTIVITIES)?;
            let _ = txn.open_table(TABLE_SENTINEL_POLICIES)?;
            txn.commit()?;
        }

        let (cmd_tx, cmd_rx) = mpsc::channel::<WriteCmd>(1000);
        let (idx_tx, idx_rx) = crossbeam::channel::bounded::<IndexCmd>(500);

        let actor = WriteActor {
            redb: db.clone(),
            idx_tx: idx_tx.clone(),
        };
        std::thread::spawn(move || actor.run(cmd_rx));

        let indexer = IndexActor {
            idx_rx,
            index,
            schema: schema.clone(),
        };
        std::thread::spawn(move || indexer.run());

        info!("双核存储引擎已就绪");
        Ok(Self {
            redb: db,
            cmd_tx,
            schema,
        })
    }

    /// 便捷工厂 — 从 data 目录创建一切（生产路径）
    pub fn open(data_dir: &Path) -> StoreResult<Self> {
        let redb_path = data_dir.join("xiyuan.redb");
        let db =
            Arc::new(Database::create(&redb_path).map_err(|e| StoreError::Redb(e.to_string()))?);

        let index_path = data_dir.join("xiyuan_index");
        std::fs::create_dir_all(&index_path).map_err(|e| StoreError::Tantivy(e.to_string()))?;
        let schema = Arc::new(MailSchema::new());
        let index = if index_path.join("meta.json").exists() {
            Index::open_in_dir(&index_path).map_err(|e| StoreError::Tantivy(e.to_string()))?
        } else {
            Index::create_in_dir(&index_path, schema.tantivy.clone())
                .map_err(|e| StoreError::Tantivy(e.to_string()))?
        };

        info!(
            "双核存储引擎已就绪: {} (redb) + {} (Tantivy)",
            redb_path.display(),
            index_path.display()
        );

        Self::spawn(db, index, schema)
    }

    pub fn redb(&self) -> &Arc<Database> {
        &self.redb
    }

    fn send_cmd(
        &self,
        make: impl FnOnce(oneshot::Sender<StoreResult<()>>) -> WriteCmd,
    ) -> StoreResult<()> {
        // 在 Tokio 运行时内 blocking_recv 会 panic，提前返回明确错误
        if tokio::runtime::Handle::try_current().is_ok() {
            return Err(StoreError::BlockingInAsyncContext);
        }
        let (tx, rx) = oneshot::channel();
        match self.cmd_tx.try_send(make(tx)) {
            Ok(()) => {}
            // 通道满：退化为阻塞发送，形成真实背压
            Err(mpsc::error::TrySendError::Full(cmd)) => self
                .cmd_tx
                .blocking_send(cmd)
                .map_err(|_| StoreError::ActorGone)?,
            Err(mpsc::error::TrySendError::Closed(_)) => {
                return Err(StoreError::ActorGone);
            }
        }
        rx.blocking_recv().unwrap_or(Err(StoreError::ActorGone))
    }

    pub fn put_mail(&self, mail: Mail) -> StoreResult<()> {
        self.send_cmd(|reply| WriteCmd::PutMail { mail, reply })
    }

    pub fn put_mail_batch(&self, mails: Vec<Mail>) -> StoreResult<()> {
        self.send_cmd(|reply| WriteCmd::PutMailBatch { mails, reply })
    }

    pub fn patch_mail_meta(&self, patch: MailPatch) -> StoreResult<()> {
        // 仅影响 is_read / is_starred 的 patch 不需要 Tantivy 索引更新
        // red 是 source of truth，搜索回表时取最新值
        if patch.folder.is_none() && patch.imap_flags.is_none() && patch.tags.is_none() {
            return self.send_cmd(|reply| WriteCmd::PatchMailMetaRedbOnly { patch, reply });
        }
        self.send_cmd(|reply| WriteCmd::PatchMailMeta { patch, reply })
    }

    pub fn delete_mail(&self, id: String) -> StoreResult<()> {
        self.send_cmd(|reply| WriteCmd::DeleteMail { id, reply })
    }

    pub fn get_mail(&self, id: &str) -> StoreResult<Option<Mail>> {
        let txn = self.redb.begin_read()?;
        let table = txn.open_table(TABLE_MAILS)?;
        match table.get(id)? {
            Some(blob) => {
                bincode::serde::decode_from_slice(blob.value(), bincode::config::standard())
                    .map(|(m, _)| Some(m))
                    .map_err(|e| StoreError::Serialize(e.to_string()))
            }
            None => Ok(None),
        }
    }

    pub fn put_account(&self, account: Account) -> StoreResult<()> {
        self.send_cmd(|reply| WriteCmd::PutAccount { account, reply })
    }

    pub fn delete_account(&self, id: String) -> StoreResult<()> {
        self.send_cmd(|reply| WriteCmd::DeleteAccount { id, reply })
    }

    pub fn get_account(&self, id: &str) -> StoreResult<Option<Account>> {
        let txn = self.redb.begin_read()?;
        let table = txn.open_table(TABLE_ACCOUNTS)?;
        match table.get(id)? {
            Some(blob) => {
                bincode::serde::decode_from_slice(blob.value(), bincode::config::standard())
                    .map(|(a, _)| Some(a))
                    .map_err(|e| StoreError::Serialize(e.to_string()))
            }
            None => Ok(None),
        }
    }

    pub fn list_accounts(&self) -> StoreResult<Vec<Account>> {
        let txn = self.redb.begin_read()?;
        let table = txn.open_table(TABLE_ACCOUNTS)?;
        let mut accounts = Vec::new();
        let iter = table.iter().map_err(|e| StoreError::Redb(e.to_string()))?;
        for entry in iter {
            let entry = entry.map_err(|e| StoreError::Redb(e.to_string()))?;
            let blob = entry.1;
            let account: Account =
                bincode::serde::decode_from_slice(blob.value(), bincode::config::standard())
                    .map(|(a, _)| a)
                    .map_err(|e| StoreError::Serialize(e.to_string()))?;
            accounts.push(account);
        }
        Ok(accounts)
    }

    pub fn get_setting(&self, key: &str) -> StoreResult<Option<String>> {
        let txn = self.redb.begin_read()?;
        let table = txn.open_table(TABLE_SETTINGS)?;
        Ok(table.get(key)?.map(|v| v.value().to_string()))
    }

    pub fn set_setting(&self, key: &str, value: &str) -> StoreResult<()> {
        let txn = self.redb.begin_write()?;
        txn.open_table(TABLE_SETTINGS)?.insert(key, value)?;
        txn.commit()?;
        Ok(())
    }

    // ── 联系人 CRUD ──

    pub fn get_contacts(&self) -> StoreResult<Vec<Contact>> {
        let txn = self.redb.begin_read()?;
        let table = txn.open_table(TABLE_CONTACTS)?;
        let mut contacts = Vec::new();
        let iter = table.iter().map_err(|e| StoreError::Redb(e.to_string()))?;
        for entry in iter {
            let entry = entry.map_err(|e| StoreError::Redb(e.to_string()))?;
            let blob = entry.1;
            let contact: Contact =
                bincode::serde::decode_from_slice(blob.value(), bincode::config::standard())
                    .map(|(c, _)| c)
                    .map_err(|e| StoreError::Serialize(e.to_string()))?;
            contacts.push(contact);
        }
        Ok(contacts)
    }

    pub fn put_contact(&self, contact: &Contact) -> StoreResult<()> {
        let val = serialize(contact)?;
        let txn = self.redb.begin_write()?;
        txn.open_table(TABLE_CONTACTS)?
            .insert(contact.id.as_str(), val.as_slice())?;
        txn.commit()?;
        Ok(())
    }

    pub fn delete_contact(&self, id: &str) -> StoreResult<()> {
        let txn = self.redb.begin_write()?;
        txn.open_table(TABLE_CONTACTS)?.remove(id)?;
        txn.commit()?;
        Ok(())
    }

    // ── 离线队列持久化 ──

    pub fn get_offline_ops(&self) -> StoreResult<Vec<crate::offline::OfflineOp>> {
        let txn = self.redb.begin_read()?;
        let table = txn.open_table(TABLE_OFFLINE)?;
        let mut ops = Vec::new();
        let iter = table.iter().map_err(|e| StoreError::Redb(e.to_string()))?;
        for entry in iter {
            let entry = entry.map_err(|e| StoreError::Redb(e.to_string()))?;
            let blob = entry.1;
            let op: crate::offline::OfflineOp =
                bincode::serde::decode_from_slice(blob.value(), bincode::config::standard())
                    .map(|(o, _)| o)
                    .map_err(|e| StoreError::Serialize(e.to_string()))?;
            ops.push(op);
        }
        Ok(ops)
    }

    pub fn put_offline_op(&self, op: &crate::offline::OfflineOp) -> StoreResult<()> {
        let val = serialize(op)?;
        let txn = self.redb.begin_write()?;
        txn.open_table(TABLE_OFFLINE)?
            .insert(op.id.as_str(), val.as_slice())?;
        txn.commit()?;
        Ok(())
    }

    pub fn delete_offline_op(&self, id: &str) -> StoreResult<()> {
        let txn = self.redb.begin_write()?;
        txn.open_table(TABLE_OFFLINE)?.remove(id)?;
        txn.commit()?;
        Ok(())
    }

    pub fn clear_offline_ops(&self) -> StoreResult<()> {
        let keys: Vec<String> = {
            let txn = self.redb.begin_read()?;
            let table = txn.open_table(TABLE_OFFLINE)?;
            let mut k = Vec::new();
            let iter = table.iter().map_err(|e| StoreError::Redb(e.to_string()))?;
            for entry in iter {
                let entry = entry.map_err(|e| StoreError::Redb(e.to_string()))?;
                k.push(entry.0.value().to_string());
            }
            k
        };
        let txn = self.redb.begin_write()?;
        {
            let mut table = txn.open_table(TABLE_OFFLINE)?;
            for key in &keys {
                table.remove(key.as_str())?;
            }
        }
        txn.commit()?;
        Ok(())
    }

    // ── 规则引擎持久化 ──

    pub fn get_rules(&self) -> StoreResult<Vec<crate::rule::Rule>> {
        let txn = self.redb.begin_read()?;
        let table = txn.open_table(TABLE_RULES)?;
        let mut rules = Vec::new();
        let iter = table.iter().map_err(|e| StoreError::Redb(e.to_string()))?;
        for entry in iter {
            let entry = entry.map_err(|e| StoreError::Redb(e.to_string()))?;
            let blob = entry.1;
            let rule: crate::rule::Rule =
                bincode::serde::decode_from_slice(blob.value(), bincode::config::standard())
                    .map(|(r, _)| r)
                    .map_err(|e| StoreError::Serialize(e.to_string()))?;
            rules.push(rule);
        }
        Ok(rules)
    }

    pub fn put_rule(&self, rule: &crate::rule::Rule) -> StoreResult<()> {
        let val = serialize(rule)?;
        let txn = self.redb.begin_write()?;
        txn.open_table(TABLE_RULES)?
            .insert(rule.id.as_str(), val.as_slice())?;
        txn.commit()?;
        Ok(())
    }

    pub fn delete_rule(&self, id: &str) -> StoreResult<()> {
        let txn = self.redb.begin_write()?;
        txn.open_table(TABLE_RULES)?.remove(id)?;
        txn.commit()?;
        Ok(())
    }
}

// ── Write Actor ──

// bincode 2.x: serde 变为可选 feature, 需要用 bincode::serde:: 命名空间
// Source: https://docs.rs/bincode/2.0.1/bincode/serde/index.html
// Source: https://rustsec.org/advisories/RUSTSEC-2025-0141 (bincode 1.x unmaintained)
fn serialize<T: serde::Serialize>(val: &T) -> StoreResult<Vec<u8>> {
    bincode::serde::encode_to_vec(val, bincode::config::standard())
        .map_err(|e| StoreError::Serialize(e.to_string()))
}

/// 将 patch 的字段应用到邮件上（`handle_patch` 与 `handle_patch_redb_only` 共用）。
fn apply_patch(mail: &mut Mail, patch: &MailPatch) {
    if let Some(v) = patch.is_read {
        mail.is_read = v;
    }
    if let Some(v) = patch.is_starred {
        mail.is_starred = v;
    }
    if let Some(v) = patch.imap_flags.clone() {
        mail.imap_flags = v;
    }
    if let Some(v) = patch.folder.clone() {
        mail.folder = v;
    }
    if let Some(v) = patch.tags.clone() {
        mail.tags = v;
    }
}

struct WriteActor {
    redb: Arc<Database>,
    idx_tx: crossbeam::channel::Sender<IndexCmd>,
}

impl WriteActor {
    fn run(mut self, mut rx: mpsc::Receiver<WriteCmd>) {
        while let Some(cmd) = rx.blocking_recv() {
            match cmd {
                WriteCmd::PutMail { mail, reply } => {
                    let _ = reply.send(self.handle_put_mail(mail));
                }
                WriteCmd::PutMailBatch { mails, reply } => {
                    let _ = reply.send(self.handle_put_batch(mails));
                }
                WriteCmd::PatchMailMeta { patch, reply } => {
                    let _ = reply.send(self.handle_patch(patch));
                }
                WriteCmd::DeleteMail { id, reply } => {
                    let _ = reply.send(self.handle_delete(&id));
                }
                WriteCmd::PatchMailMetaRedbOnly { patch, reply } => {
                    let _ = reply.send(self.handle_patch_redb_only(patch));
                }
                WriteCmd::PutAccount { account, reply } => {
                    let _ = reply.send(self.handle_put_account(account));
                }
                WriteCmd::DeleteAccount { id, reply } => {
                    let _ = reply.send(self.handle_delete_account(&id));
                }
                WriteCmd::Shutdown { reply } => {
                    drop(self.idx_tx); // 通知 IndexActor 退出
                    let _ = reply.send(Ok(()));
                    return;
                }
            }
        }
    }

    fn write_to_redb(&self, key: &str, val: &[u8]) -> StoreResult<()> {
        let txn = self.redb.begin_write()?;
        txn.open_table(TABLE_MAILS)?.insert(key, val)?;
        txn.commit()?;
        Ok(())
    }

    fn handle_put_mail(&mut self, mail: Mail) -> StoreResult<()> {
        let key = mail.id.clone();
        let val = serialize(&mail)?;
        self.write_to_redb(&key, &val)?;
        self.idx_tx
            .try_send(IndexCmd::Reindex {
                mail: Box::new(mail),
            })
            .ok();
        Ok(())
    }

    fn handle_put_batch(&mut self, mails: Vec<Mail>) -> StoreResult<()> {
        {
            let txn = self.redb.begin_write()?;
            {
                let mut table = txn.open_table(TABLE_MAILS)?;
                for mail in &mails {
                    let val = serialize(mail)?;
                    table.insert(mail.id.as_str(), val.as_slice())?;
                }
            }
            txn.commit()?;
        }
        self.idx_tx.try_send(IndexCmd::ReindexBatch { mails }).ok();
        Ok(())
    }

    fn handle_patch(&mut self, patch: MailPatch) -> StoreResult<()> {
        let mut mail: Mail = {
            let txn = self.redb.begin_read()?;
            let table = txn.open_table(TABLE_MAILS)?;
            let blob = table
                .get(patch.id.as_str())?
                .ok_or_else(|| StoreError::NotFound(patch.id.clone()))?;
            bincode::serde::decode_from_slice(blob.value(), bincode::config::standard())
                .map(|(m, _)| m)
                .map_err(|e| StoreError::Serialize(e.to_string()))?
        };

        apply_patch(&mut mail, &patch);

        let val = serialize(&mail)?;
        self.write_to_redb(&patch.id, &val)?;
        self.idx_tx
            .try_send(IndexCmd::Reindex {
                mail: Box::new(mail),
            })
            .ok();
        Ok(())
    }

    /// 仅更新 redb 中的状态字段，跳过 Tantivy 索引更新
    /// 用于 is_read / is_starred 等高频变更，避免段合并税
    fn handle_patch_redb_only(&mut self, patch: MailPatch) -> StoreResult<()> {
        let mut mail: Mail = {
            let txn = self.redb.begin_read()?;
            let table = txn.open_table(TABLE_MAILS)?;
            let blob = table
                .get(patch.id.as_str())?
                .ok_or_else(|| StoreError::NotFound(patch.id.clone()))?;
            bincode::serde::decode_from_slice(blob.value(), bincode::config::standard())
                .map(|(m, _)| m)
                .map_err(|e| StoreError::Serialize(e.to_string()))?
        };

        apply_patch(&mut mail, &patch);

        let val = serialize(&mail)?;
        self.write_to_redb(&patch.id, &val)?;
        // 不发送 IndexCmd — redb 是 source of truth
        Ok(())
    }

    fn handle_delete(&mut self, id: &str) -> StoreResult<()> {
        let txn = self.redb.begin_write()?;
        txn.open_table(TABLE_MAILS)?.remove(id)?;
        txn.commit()?;
        self.idx_tx
            .try_send(IndexCmd::Delete { id: id.to_string() })
            .ok();
        Ok(())
    }

    fn handle_put_account(&mut self, account: Account) -> StoreResult<()> {
        let key = account.id.clone();
        let val = serialize(&account)?;
        let txn = self.redb.begin_write()?;
        txn.open_table(TABLE_ACCOUNTS)?
            .insert(key.as_str(), val.as_slice())?;
        txn.commit()?;
        Ok(())
    }

    fn handle_delete_account(&mut self, id: &str) -> StoreResult<()> {
        let txn = self.redb.begin_write()?;
        txn.open_table(TABLE_ACCOUNTS)?.remove(id)?;
        txn.commit()?;
        Ok(())
    }
}

// ── Index Actor (蓝写守护线程) ──

struct IndexActor {
    idx_rx: crossbeam::channel::Receiver<IndexCmd>,
    index: Index,
    schema: Arc<MailSchema>,
}

impl IndexActor {
    fn run(self) {
        let mut writer = self
            .index
            .writer_with_num_threads(1, 50_000_000)
            .expect("IndexActor: 无法创建 IndexWriter");
        let mut batch_count: u64 = 0;
        let mut dirty = false;
        let tick = crossbeam::channel::tick(Duration::from_millis(500));

        loop {
            crossbeam::select! {
                recv(self.idx_rx) -> msg => match msg {
                    Ok(cmd) => match cmd {
                        IndexCmd::Reindex { mail } => {
                            let mail = *mail;
                            let id_term = Term::from_field_text(self.schema.f_id, &mail.id);
                            let _ = writer.delete_term(id_term);
                            match self.schema.build_doc(&mail) {
                                Ok(doc) => {
                                    if writer.add_document(doc).is_err() {
                                        warn!("索引写入失败: {}", mail.id);
                                    }
                                }
                                Err(e) => warn!("索引文档构建失败 {}: {e}", mail.id),
                            }
                            batch_count += 1;
                            dirty = true;
                        }
                        IndexCmd::ReindexBatch { mails } => {
                            for mail in &mails {
                                let id_term = Term::from_field_text(self.schema.f_id, &mail.id);
                                let _ = writer.delete_term(id_term);
                                match self.schema.build_doc(mail) {
                                    Ok(doc) => {
                                        if writer.add_document(doc).is_err() {
                                            warn!("索引写入失败: {}", mail.id);
                                        }
                                    }
                                    Err(e) => warn!("索引文档构建失败 {}: {e}", mail.id),
                                }
                            }
                            batch_count += mails.len() as u64;
                            dirty = true;
                        }
                        IndexCmd::Delete { id } => {
                            let id_term = Term::from_field_text(self.schema.f_id, &id);
                            let _ = writer.delete_term(id_term);
                            batch_count += 1;
                            dirty = true;
                        }
                    },
                    Err(_) => {
                        let _ = writer.commit();
                        return;
                    }
                },
                // 定时提交：空闲时也能及时让写入可见
                recv(tick) -> _ => {
                    if dirty {
                        if let Err(e) = writer.commit() {
                            warn!("索引提交失败: {e}");
                        }
                        batch_count = 0;
                        dirty = false;
                    }
                }
            }

            if batch_count >= 1000 && dirty {
                if let Err(e) = writer.commit() {
                    warn!("索引提交失败: {e}");
                }
                batch_count = 0;
                dirty = false;
            }
        }
    }
}

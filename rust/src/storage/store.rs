// store.rs — 双核写引擎 (Write Actor 模式)
//
// 红写 (redb):   同步落盘，立即 commit，断电不丢
// 蓝写 (Tantivy): 异步微批，Indexer 守护 500ms/1000 条触发

use redb::Database;
use tantivy::{Index, IndexWriter, TantivyDocument, Term};
use std::path::Path;
use std::sync::Arc;
use std::time::Duration;
use tokio::sync::{mpsc, oneshot};
use tracing::info;

use crate::storage::schema::{
    MailSchema,
    TABLE_MAILS, TABLE_ACCOUNTS, TABLE_META, TABLE_SETTINGS, CURRENT_VERSION,
};
use crate::storage::types::{Mail, Account, MailPatch};

#[derive(Debug, thiserror::Error)]
pub enum StoreError {
    #[error("redb: {0}")]
    Redb(String),
    #[error("tantivy: {0}")]
    Tantivy(String),
    #[error("写通道已满")]
    ChannelFull,
    #[error("序列化: {0}")]
    Serialize(String),
    #[error("未找到: {0}")]
    NotFound(String),
}

impl From<redb::TransactionError> for StoreError {
    fn from(e: redb::TransactionError) -> Self { Self::Redb(e.to_string()) }
}
impl From<redb::TableError> for StoreError {
    fn from(e: redb::TableError) -> Self { Self::Redb(e.to_string()) }
}
impl From<redb::StorageError> for StoreError {
    fn from(e: redb::StorageError) -> Self { Self::Redb(e.to_string()) }
}
impl From<redb::CommitError> for StoreError {
    fn from(e: redb::CommitError) -> Self { Self::Redb(e.to_string()) }
}

pub type StoreResult<T> = Result<T, StoreError>;

pub enum WriteCmd {
    PutMail { mail: Mail, reply: oneshot::Sender<StoreResult<()>> },
    PutMailBatch { mails: Vec<Mail>, reply: oneshot::Sender<StoreResult<()>> },
    PatchMailMeta { patch: MailPatch, reply: oneshot::Sender<StoreResult<()>> },
    DeleteMail { id: String, reply: oneshot::Sender<StoreResult<()>> },
    PutAccount { account: Account, reply: oneshot::Sender<StoreResult<()>> },
    Shutdown { reply: oneshot::Sender<StoreResult<()>> },
}

enum IndexCmd {
    Reindex { mail: Mail },
    ReindexBatch { mails: Vec<Mail> },
    Delete { id: String },
}

pub struct Store {
    cmd_tx: mpsc::Sender<WriteCmd>,
    redb: Arc<Database>,
    pub schema: Arc<MailSchema>,
}

impl Store {
    pub fn open(data_dir: &Path) -> StoreResult<Self> {
        let redb_path = data_dir.join("xiyuan.redb");
        let redb = Arc::new(
            Database::create(&redb_path)
                .map_err(|e| StoreError::Redb(e.to_string()))?
        );
        {
            let txn = redb.begin_write()?;
            txn.open_table(TABLE_META)?
                .insert("schema_version", CURRENT_VERSION)?;
            txn.commit()?;
        }

        let index_path = data_dir.join("xiyuan_index");
        std::fs::create_dir_all(&index_path)
            .map_err(|e| StoreError::Tantivy(e.to_string()))?;
        let schema = Arc::new(MailSchema::new());
        let index = if index_path.join("meta.json").exists() {
            Index::open_in_dir(&index_path)
                .map_err(|e| StoreError::Tantivy(e.to_string()))?
        } else {
            Index::create_in_dir(&index_path, schema.tantivy.clone())
                .map_err(|e| StoreError::Tantivy(e.to_string()))?
        };

        let (cmd_tx, cmd_rx) = mpsc::channel::<WriteCmd>(1000);
        let (idx_tx, idx_rx) = mpsc::channel::<IndexCmd>(500);

        let index_writer = index.writer_with_num_threads(1, 50_000_000)
            .map_err(|e| StoreError::Tantivy(e.to_string()))?;

        let actor = WriteActor {
            redb: redb.clone(),
            index_writer,
            idx_tx: idx_tx.clone(),
            schema: schema.clone(),
        };
        std::thread::spawn(move || actor.run(cmd_rx));

        let indexer = IndexActor { idx_rx, index, schema: schema.clone() };
        std::thread::spawn(move || indexer.run());

        info!("双核存储引擎已就绪: {} (redb) + {} (Tantivy)",
            redb_path.display(), index_path.display());

        Ok(Self { redb, cmd_tx, schema })
    }

    pub fn redb(&self) -> &Arc<Database> { &self.redb }

    fn send_cmd(&self, make: impl FnOnce(oneshot::Sender<StoreResult<()>>) -> WriteCmd) -> StoreResult<()> {
        let (tx, rx) = oneshot::channel();
        self.cmd_tx.try_send(make(tx)).map_err(|_| StoreError::ChannelFull)?;
        rx.blocking_recv().unwrap_or(Err(StoreError::ChannelFull))
    }

    pub fn put_mail(&self, mail: Mail) -> StoreResult<()> {
        self.send_cmd(|reply| WriteCmd::PutMail { mail, reply })
    }

    pub fn put_mail_batch(&self, mails: Vec<Mail>) -> StoreResult<()> {
        self.send_cmd(|reply| WriteCmd::PutMailBatch { mails, reply })
    }

    pub fn patch_mail_meta(&self, patch: MailPatch) -> StoreResult<()> {
        self.send_cmd(|reply| WriteCmd::PatchMailMeta { patch, reply })
    }

    pub fn delete_mail(&self, id: String) -> StoreResult<()> {
        self.send_cmd(|reply| WriteCmd::DeleteMail { id, reply })
    }

    pub fn get_mail(&self, id: &str) -> StoreResult<Option<Mail>> {
        let txn = self.redb.begin_read()?;
        let table = txn.open_table(TABLE_MAILS)?;
        match table.get(id)? {
            Some(blob) => bincode::deserialize(blob.value())
                .map(Some)
                .map_err(|e| StoreError::Serialize(e.to_string())),
            None => Ok(None),
        }
    }

    pub fn put_account(&self, account: Account) -> StoreResult<()> {
        self.send_cmd(|reply| WriteCmd::PutAccount { account, reply })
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
}

// ── Write Actor ──

fn serialize<T: serde::Serialize>(val: &T) -> StoreResult<Vec<u8>> {
    bincode::serialize(val).map_err(|e| StoreError::Serialize(e.to_string()))
}

struct WriteActor {
    redb: Arc<Database>,
    index_writer: IndexWriter,
    idx_tx: mpsc::Sender<IndexCmd>,
    schema: Arc<MailSchema>,
}

impl WriteActor {
    fn run(mut self, mut rx: mpsc::Receiver<WriteCmd>) {
        while let Some(cmd) = rx.blocking_recv() {
            match cmd {
                WriteCmd::PutMail { mail, reply } => { let _ = reply.send(self.handle_put_mail(mail)); }
                WriteCmd::PutMailBatch { mails, reply } => { let _ = reply.send(self.handle_put_batch(mails)); }
                WriteCmd::PatchMailMeta { patch, reply } => { let _ = reply.send(self.handle_patch(patch)); }
                WriteCmd::DeleteMail { id, reply } => { let _ = reply.send(self.handle_delete(&id)); }
                WriteCmd::PutAccount { account, reply } => { let _ = reply.send(self.handle_put_account(account)); }
                WriteCmd::Shutdown { reply } => {
                    let _ = self.index_writer.commit();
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
        self.idx_tx.try_send(IndexCmd::Reindex { mail }).ok();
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
            let blob = table.get(patch.id.as_str())?
                .ok_or_else(|| StoreError::NotFound(patch.id.clone()))?;
            bincode::deserialize(blob.value())
                .map_err(|e| StoreError::Serialize(e.to_string()))?
        };

        if let Some(v) = patch.is_read { mail.is_read = v; }
        if let Some(v) = patch.is_starred { mail.is_starred = v; }
        if let Some(v) = patch.imap_flags { mail.imap_flags = v; }
        if let Some(v) = patch.folder { mail.folder = v; }
        if let Some(v) = patch.tags { mail.tags = v; }

        let val = serialize(&mail)?;
        self.write_to_redb(&patch.id, &val)?;
        self.idx_tx.try_send(IndexCmd::Reindex { mail }).ok();
        Ok(())
    }

    fn handle_delete(&mut self, id: &str) -> StoreResult<()> {
        let txn = self.redb.begin_write()?;
        txn.open_table(TABLE_MAILS)?.remove(id)?;
        txn.commit()?;
        self.idx_tx.try_send(IndexCmd::Delete { id: id.to_string() }).ok();
        Ok(())
    }

    fn handle_put_account(&mut self, account: Account) -> StoreResult<()> {
        let key = account.id.clone();
        let val = serialize(&account)?;
        let txn = self.redb.begin_write()?;
        txn.open_table(TABLE_ACCOUNTS)?.insert(key.as_str(), val.as_slice())?;
        txn.commit()?;
        Ok(())
    }
}

// ── Index Actor (蓝写守护线程) ──

struct IndexActor {
    idx_rx: mpsc::Receiver<IndexCmd>,
    index: Index,
    schema: Arc<MailSchema>,
}

impl IndexActor {
    fn run(mut self) {
        let mut writer = self.index.writer_with_num_threads(1, 50_000_000)
            .expect("IndexActor: 无法创建 IndexWriter");
        let mut batch_count: u64 = 0;
        let mut last_commit = std::time::Instant::now();

        loop {
            match self.idx_rx.blocking_recv() {
                Some(cmd) => {
                    match cmd {
                        IndexCmd::Reindex { mail } => {
                            let id_term = Term::from_field_text(self.schema.f_id, &mail.id);
                            let _ = writer.delete_term(id_term);
                            if let Ok(doc) = build_tantivy_doc(&self.schema, &mail) {
                                let _ = writer.add_document(doc);
                            }
                            batch_count += 1;
                        }
                        IndexCmd::ReindexBatch { mails } => {
                            for mail in &mails {
                                let id_term = Term::from_field_text(self.schema.f_id, &mail.id);
                                let _ = writer.delete_term(id_term);
                                if let Ok(doc) = build_tantivy_doc(&self.schema, mail) {
                                    let _ = writer.add_document(doc);
                                }
                            }
                            batch_count += mails.len() as u64;
                        }
                        IndexCmd::Delete { id } => {
                            let id_term = Term::from_field_text(self.schema.f_id, &id);
                            let _ = writer.delete_term(id_term);
                            batch_count += 1;
                        }
                    }
                }
                None => {
                    let _ = writer.commit();
                    return;
                }
            }

            if batch_count >= 1000 || last_commit.elapsed() >= Duration::from_millis(500) {
                if batch_count > 0 {
                    let _ = writer.commit();
                    batch_count = 0;
                    last_commit = std::time::Instant::now();
                }
            }
        }
    }
}

pub(crate) fn build_tantivy_doc(schema: &MailSchema, mail: &Mail)
    -> tantivy::Result<TantivyDocument>
{
    let mut doc = TantivyDocument::new();

    doc.add_text(schema.f_id, &mail.id);
    doc.add_u64(schema.f_uid, mail.uid);
    doc.add_u64(schema.f_uid_validity, mail.uid_validity);
    doc.add_text(schema.f_imap_flags, &mail.imap_flags);
    doc.add_text(schema.f_folder, &mail.folder);
    doc.add_text(schema.f_account_id, &mail.account_id);
    doc.add_text(schema.f_from, &mail.from_field);
    doc.add_text(schema.f_to, &mail.to_field);
    doc.add_text(schema.f_cc, &mail.cc_field);
    doc.add_text(schema.f_subject, &mail.subject_field);
    doc.add_text(schema.f_body, &mail.body_text);

    let date_ts = parse_iso8601_to_ts(&mail.date);
    doc.add_i64(schema.f_date, date_ts);
    doc.add_u64(schema.f_size, mail.size);

    doc.add_bool(schema.f_is_read, mail.is_read);
    doc.add_bool(schema.f_is_starred, mail.is_starred);
    doc.add_bool(schema.f_has_attachments, mail.has_attachments);

    for tag in &mail.tags {
        doc.add_text(schema.f_tags, tag);
    }

    Ok(doc)
}

fn parse_iso8601_to_ts(s: &str) -> i64 {
    if s.len() != 20 || s.as_bytes()[19] != b'Z' { return 0; }
    let bytes = s.as_bytes();
    let y  = ((bytes[0] as i64 - 48) * 1000) + ((bytes[1] as i64 - 48) * 100) + ((bytes[2] as i64 - 48) * 10) + (bytes[3] as i64 - 48);
    let mo = ((bytes[5] as i64 - 48) * 10) + (bytes[6] as i64 - 48);
    let d  = ((bytes[8] as i64 - 48) * 10) + (bytes[9] as i64 - 48);
    let h  = ((bytes[11] as i64 - 48) * 10) + (bytes[12] as i64 - 48);
    let mi = ((bytes[14] as i64 - 48) * 10) + (bytes[15] as i64 - 48);
    let sec= ((bytes[17] as i64 - 48) * 10) + (bytes[18] as i64 - 48);

    let mut days = d - 1;
    let mdays: [i64; 13] = [0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334, 365];
    days += mdays[(mo - 1) as usize];
    if mo > 2 {
        let leap = (y % 4 == 0 && y % 100 != 0) || (y % 400 == 0);
        if leap { days += 1; }
    }
    days += 365 * (y - 1970);
    let leaps = (y - 1969) / 4;

    ((days + leaps) * 86400) + (h * 3600) + (mi * 60) + sec
}

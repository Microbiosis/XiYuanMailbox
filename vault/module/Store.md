# Store

> 存储引擎 — Write Actor（redb 写入）+ Index Actor（Tantivy 索引）双线程

> 最后核对：2026-12-12（依据：rust/src/storage/store.rs）

## 文件

`storage/store.rs` (682 行)（相对 `rust/src/`）

## 核心结构

```rust
pub struct Store {
    cmd_tx: mpsc::Sender<WriteCmd>,
    redb: Arc<Database>,
    pub schema: Arc<MailSchema>,
}

// 每个变体携带 oneshot::Sender<StoreResult<()>> 回复通道
enum WriteCmd {
    PutMail { mail: Mail, reply: oneshot::Sender<StoreResult<()>> },
    PutMailBatch { mails: Vec<Mail>, reply: oneshot::Sender<StoreResult<()>> },
    PatchMailMeta { patch: MailPatch, reply: oneshot::Sender<StoreResult<()>> },
    PatchMailMetaRedbOnly { patch: MailPatch, reply: oneshot::Sender<StoreResult<()>> },
    DeleteMail { id: String, reply: oneshot::Sender<StoreResult<()>> },
    PutAccount { account: Account, reply: oneshot::Sender<StoreResult<()>> },
    DeleteAccount { id: String, reply: oneshot::Sender<StoreResult<()>> },
    Shutdown { reply: oneshot::Sender<StoreResult<()>> },
}
```

`StoreResult<T> = Result<T, StoreError>`。Tantivy 索引更新不在 `Store` 结构里：另起 `IndexActor` 线程，通过 crossbeam channel 收 `IndexCmd::{Reindex, ReindexBatch, Delete}`。

## 方法

| 方法 | 功能 |
|------|------|
| open(data_dir) | 便捷工厂，创建 Store + Writer actor |
| spawn(db, index, schema) | 启动 Store + Writer actor |
| put_mail(mail) | 写入单封邮件 |
| put_mail_batch(mails) | 批量写入 |
| patch_mail_meta(patch) | 更新元数据（`MailPatch` 自带 `id`；仅改 is_read / is_starred 时走 `PatchMailMetaRedbOnly`，不触发 Tantivy 更新） |
| delete_mail(id) | 删除邮件 |
| get_mail(id) | 读取邮件（直接 redb 事务） |
| put_account(account) | 写入账户 |
| delete_account(id) / get_account(id) / list_accounts() | 账户读写 |
| get_contacts() / put_contact(contact) / delete_contact(id) | 联系人读写 |
| get_offline_ops() / put_offline_op(op) / delete_offline_op(id) / clear_offline_ops() | 离线队列持久化 |
| get_rules() / put_rule(rule) / delete_rule(id) | 规则持久化 |
| get_setting / set_setting | 键值设置 |

## 关联

- [[storage]] — 父模块
- [[Searcher]] — 搜索读取
- [[MailMessage]] — 关联结构（注意：redb 里存的是 `storage::types::Mail`，与 `mail::types::MailMessage` 是两套类型）

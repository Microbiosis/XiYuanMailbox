# Store

> Write Actor 模式存储引擎

## 文件

`storage/store.rs` (421 行)

## 核心结构

```rust
pub struct Store {
    cmd_tx: mpsc::Sender<WriteCmd>,
    redb: Arc<Database>,
    schema: Arc<MailSchema>,
    index: Arc<Index>,       // tantivy 索引
    index_writer: Mutex<IndexWriter>,
}

// 每个变体携带 oneshot::Sender 回复通道
enum WriteCmd {
    PutMail { mail: Mail, reply: oneshot::Sender<Result<()>> },
    PutMailBatch { mails: Vec<Mail>, reply: oneshot::Sender<Result<()>> },
    PatchMailMeta { patch: MailPatch, reply: oneshot::Sender<Result<()>> },
    DeleteMail { id: String, reply: oneshot::Sender<Result<()>> },
    PutAccount { account: Account, reply: oneshot::Sender<Result<()>> },
    Shutdown,
}
```

## 方法

| 方法 | 功能 |
|------|------|
| open(data_dir) | 便捷工厂，创建 Store + Writer actor |
| spawn(db, index, schema) | 启动 Store + Writer actor |
| put_mail(mail) | 写入单封邮件 |
| put_mail_batch(mails) | 批量写入 |
| patch_mail_meta(id, patch) | 更新元数据 |
| delete_mail(id) | 删除邮件 |
| get_mail(id) | 读取邮件（直接 redb 事务） |
| put_account(account) | 写入账户 |
| get_setting / set_setting | 键值设置 |

## 关联

- [[storage]] — 父模块
- [[Searcher]] — 搜索读取
- [[MailMessage]] — 数据来源

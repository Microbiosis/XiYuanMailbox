# maildir

> 最后核对：2026-12-12（依据：`rust/src/maildir/mod.rs`）

> Maildir 格式邮件存储

## 文件

`rust/src/maildir/mod.rs` (235 行)

## Rust API

Lua 绑定已移除，当前为纯 Rust 模块。`rust/src/api/` 无对应桥接接口（Dart 侧无 maildir 绑定），且仓库内无其他模块调用。

函数签名以 `(root, folder)` 为主：`list_mails(root, folder, limit, offset)`、`write_mail(root, folder, content)`、`unread_count(root, folder)`、`list_folders(root)`、`create_maildir(root, folder)`、`read_mail(mail_path)`、`delete_mail(path)`；另有 `parse_key(name)`、`parse_flags_from_name(name)`、`folder_to_path(root, folder)`。

## 关联

无外部模块依赖（self-contained）

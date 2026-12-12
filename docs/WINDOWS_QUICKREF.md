# XiYuan Mailbox Windows Quick Reference

**Version**: V3.5.3 "Pearl"

> 最后核对：2026-12-12（依据：`rust/Cargo.toml`；文档状态见 [DOC_INVENTORY.md](./DOC_INVENTORY.md)）

---

## Quick Start

```batch
cd XiYuanMailbox\rust
cargo build --release
target\release\xiyuan.exe
```

---

## Flutter UI

```batch
cd XiYuanMailbox\flutter
flutter run -d windows
```

---

## Test

```batch
cd rust
cargo test
```

---

## Common Errors

| Error | Solution |
|-------|----------|
| `rustc: not found` | Install Rust via rustup.rs |
| `linker not found` | Install VS Build Tools |
| Garbled text | `chcp 65001` |

---

## Entry Points

- `rust\src\main.rs` - Rust binary entry
- `flutter\lib\main.dart` - Flutter UI entry

---

See [WINDOWS.md](WINDOWS.md) for details.

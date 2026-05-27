# XiYuan Mailbox Windows Quick Reference

**Version**: V3.5.2 "Pearl"

---

## Quick Start

```batch
cd XiYuanMailbox\rust
cargo build --release
target\release\xiyuan-core.exe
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

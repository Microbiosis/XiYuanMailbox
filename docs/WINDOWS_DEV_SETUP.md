# XiYuan Mailbox Windows Development Setup

**Version**: V3.5.3 "Pearl"

> 最后核对：2026-12-12（依据：`rust/Cargo.toml`；文档状态见 [DOC_INVENTORY.md](./DOC_INVENTORY.md)）

---

## Entry Points

| File | Description |
|------|-------------|
| `rust\src\main.rs` | Rust binary entry point |
| `rust\src\lib.rs` | Library entry (module registration) |
| `flutter\lib\main.dart` | Flutter UI entry |

---

## Install Git

```powershell
choco install git
```

---

## Install Rust

### Download

https://rustup.rs/

### Verify

```batch
rustc --version
cargo --version
```

---

## IDE Setup

### VS Code

Install extensions:
- rust-analyzer
- Flutter
- EditorConfig

### RustRover / CLion

Built-in Rust support with cargo integration.

---

## Project Config

### Build Commands

| Command | Description |
|---------|-------------|
| `cargo build` | Debug build |
| `cargo build --release` | Release build |
| `cargo test` | Run Rust tests |
| `cargo clippy --all-targets -- -D warnings` | Lint（CI 门禁） |
| `flutter run -d windows` | Run Flutter UI |

### Manual Run

```batch
cd rust
cargo run --release
```

---

## Debug

```batch
cd rust
cargo run -- --help
```

---

## Common Issues

### Q1: rustc not found

```powershell
where.exe rustc
```

Install via rustup.rs if missing.

### Q2: MSVC linker not found

Install Visual Studio Build Tools with "C++ build tools" workload.

### Q3: Garbled text

```batch
chcp 65001
```

---

## Links

- Docs: [WINDOWS.md](WINDOWS.md)
- Quick Ref: [WINDOWS_QUICKREF.md](WINDOWS_QUICKREF.md)

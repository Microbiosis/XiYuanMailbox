# XiYuan Mailbox Windows Development Setup

**Version**: V3.5.2 "Pearl"

---

## Entry Points

| File | Description |
|------|-------------|
| `rust\src\main.rs` | Rust binary entry point |
| `rust\src\lib.rs` | Library entry (VM pool + module registration) |
| `flutter\lib\main.dart` | Flutter UI entry |
| `tests\run.lua` | Lua test entry |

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
| `cargo clippy` | Lint |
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

# XiYuan Mailbox Windows Guide

**Version**: V3.5.2 "Pearl"
**Last Updated**: 2026-05-26
**OS**: Windows 10 / Windows 11

---

## Quick Start

### Method 1: Build and Run (Recommended)

```batch
cd XiYuanMailbox\rust
cargo build --release
target\release\xiyuan-core.exe
```

### Method 2: Flutter UI

```batch
cd XiYuanMailbox\flutter
flutter run -d windows
```

---

## System Requirements

| Item | Requirement |
|------|-------------|
| OS | Windows 10 (1809+) or Windows 11 |
| RAM | 4 GB |
| Disk | 200 MB free |
| Toolchain | Rust 1.95 (rust-toolchain.toml locked) |
| Flutter | Flutter SDK (for UI) |

---

## Install Rust

### Download

https://rustup.rs/

### Install

```powershell
# Download and run rustup-init.exe
# Or via winget:
winget install Rustlang.Rust.MSVC

# Verify
rustc --version
cargo --version
```

---

## Directory Structure

```
XiYuanMailbox\
|-- rust\               # Rust host (94 .rs files)
|   |-- Cargo.toml
|   |-- rust-toolchain.toml
|   \-- src\
|       |-- main.rs     # Binary entry point
|       \-- lib.rs      # Library entry (VM pool + module registration)
|-- src\xiyan\          # Lua shim layer (6 files, 238 lines)
|-- flutter\            # Flutter UI (Dart)
|-- tests\              # Tests
|-- config\             # Runtime config
|-- docs\               # Documentation
\-- Makefile            # Build automation
```

---

## Build & Run

### Rust Host

```batch
cd rust
cargo build --release    # Build release binary
cargo test               # Run Rust tests (291)
cargo clippy             # Lint
cargo fmt --check        # Format check
```

### Flutter UI

```batch
cd flutter
flutter pub get
flutter run -d windows
```

---

## Common Issues

### Q1: "rustc: not found"

Rust not installed or not in PATH.

**Solution**: Install via https://rustup.rs/ and restart terminal.

### Q2: "linker `link.exe` not found"

MSVC build tools not installed.

**Solution**: Install Visual Studio Build Tools with "C++ build tools" workload.

### Q3: Chinese text garbled

Console encoding issue.

**Solution**:
```batch
chcp 65001
```

---

## Entry Point

| File | Description |
|------|-------------|
| `rust\src\main.rs` | Rust binary entry point |
| `rust\src\lib.rs` | Library entry (module registration) |
| `flutter\lib\main.dart` | Flutter UI entry |

---

## Links

- Project: https://github.com/Microbiosis/XiYuanMailbox
- Issues: https://github.com/Microbiosis/XiYuanMailbox/issues

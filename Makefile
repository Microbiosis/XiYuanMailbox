# XiYuan Mailbox Makefile
# 汐源邮箱 - 潮汐之源，连接无限
# V3.5.3 "Pearl"

.PHONY: help test test-unit test-integration test-all lint format clean benchmark docs

# Color codes
GREEN := \033[0;32m
YELLOW := \033[0;33m
RED := \033[0;31m
NC := \033[0m # No Color

RUST_DIR := rust

# Help
help:
	@echo "$(GREEN)XiYuan Mailbox V3.5.3$(NC)"
	@echo ""
	@echo "Usage: make [target]"
	@echo ""
	@echo "Targets:"
	@echo "  $(YELLOW)test$(NC)              Run Rust tests (214)"
	@echo "  $(YELLOW)lint$(NC)              Run clippy + fmt check"
	@echo "  $(YELLOW)format$(NC)            Format Rust code"
	@echo "  $(YELLOW)clean$(NC)             Clean build artifacts"
	@echo "  $(YELLOW)benchmark$(NC)         Run Rust benchmarks"
	@echo "  $(YELLOW)rust-build$(NC)        Build Rust release"
	@echo "  $(YELLOW)flutter-windows$(NC)   Build Flutter Windows app"
	@echo "  $(YELLOW)flutter-android$(NC)   Build Flutter Android APK"
	@echo ""

# Test targets
test test-all:
	@echo "$(GREEN)Running Rust tests...$(NC)"
	@cd $(RUST_DIR) && cargo test
	@echo "$(GREEN)All tests passed!$(NC)"

test-unit:
	@echo "$(GREEN)Running Rust unit tests...$(NC)"
	@cd $(RUST_DIR) && cargo test --lib
	@echo "$(GREEN)Unit tests passed!$(NC)"

test-integration:
	@echo "$(GREEN)Running Rust integration tests...$(NC)"
	@cd $(RUST_DIR) && cargo test --test '*'
	@echo "$(GREEN)Integration tests passed!$(NC)"

# Linting
lint:
	@echo "$(GREEN)Running clippy...$(NC)"
	@cd $(RUST_DIR) && cargo clippy --all-targets -- -D warnings
	@echo "$(GREEN)Running fmt check...$(NC)"
	@cd $(RUST_DIR) && cargo fmt --check
	@echo "$(GREEN)Running lock-unwrap audit...$(NC)"
	@$(MAKE) --no-print-directory audit-locks
	@echo "$(GREEN)Lint check complete!$(NC)"

# 锁 unwrap 审计：非测试代码不允许 .lock()/.read()/.write().unwrap()
# 允许的白名单：注释（lib.rs 说明）与测试中故意毒化锁的代码（bayes.rs）
audit-locks:
	@cd $(RUST_DIR) && hits=$$(grep -rn '\.\(read\|write\|lock\)()\.unwrap()' src --include='*.rs' \
		| grep -v '^src/bayes.rs:.*let _guard = ' \
		| grep -v '^src/lib.rs:.*//' || true); \
	if [ -n "$$hits" ]; then echo "$$hits"; echo "$(YELLOW)发现非测试代码中的锁 unwrap$(NC)"; exit 1; fi
	@echo "$(GREEN)Lock-unwrap audit passed$(NC)"

# Code formatting
format:
	@echo "$(GREEN)Formatting Rust...$(NC)"
	@cd $(RUST_DIR) && cargo fmt
	@echo "$(GREEN)Formatting complete!$(NC)"

# Clean
clean:
	@echo "$(GREEN)Cleaning...$(NC)"
	@rm -rf *.log
	@rm -rf coverage/
	@rm -rf test-results/
	@rm -rf release/
	@echo "$(GREEN)Clean complete!$(NC)"

# Benchmark
benchmark:
	@echo "$(GREEN)Running Rust benchmarks...$(NC)"
	@cd $(RUST_DIR) && cargo bench 2>/dev/null || echo "$(YELLOW)No benchmarks defined$(NC)"

# Documentation
docs:
	@echo "$(GREEN)Generating Rust documentation...$(NC)"
	@cd $(RUST_DIR) && cargo doc --open
	@echo "$(GREEN)Documentation generated!$(NC)"

# ── Rust 构建 ──

ZIGBUILD := cargo zigbuild

rust-build:
	@echo "$(GREEN)编译 Rust (Windows MSVC) + CDylib DLL...$(NC)"
	@cd $(RUST_DIR) && cargo build --release
	@echo "$(GREEN)Rust 编译完成: $(RUST_DIR)/target/release/xiyuan.exe + xiyuan_core.dll$(NC)"

# Flutter Windows 完整构建（Rust DLL + Flutter exe）
flutter-windows: rust-build
	@echo "$(GREEN)放置 Rust DLL 到 Flutter 期望路径...$(NC)"
	@mkdir -p flutter/build/windows/x64/runner/rust/target/release
	@cp $(RUST_DIR)/target/release/xiyuan_core.dll flutter/build/windows/x64/runner/rust/target/release/
	@echo "$(GREEN)编译 Flutter Windows...$(NC)"
	@cd flutter && flutter build windows
	@echo "$(GREEN)产出: flutter/build/windows/x64/runner/Release/xiyuan_mailbox.exe$(NC)"

# ── Rust 交叉编译目标（需要 cargo-zigbuild + Zig ≥ 0.13）──

rust-linux-x86_64:
	@echo "$(GREEN)交叉编译 Linux x86_64 (cargo-zigbuild)...$(NC)"
	@cd $(RUST_DIR) && $(ZIGBUILD) --target x86_64-unknown-linux-gnu --release
	@echo "$(GREEN)产出: $(RUST_DIR)/target/x86_64-unknown-linux-gnu/release/xiyuan$(NC)"

rust-linux-arm64:
	@echo "$(GREEN)交叉编译 Linux ARM64 (cargo-zigbuild)...$(NC)"
	@cd $(RUST_DIR) && $(ZIGBUILD) --target aarch64-unknown-linux-gnu --release
	@echo "$(GREEN)产出: $(RUST_DIR)/target/aarch64-unknown-linux-gnu/release/xiyuan$(NC)"

rust-riscv64:
	@echo "$(GREEN)交叉编译 RISC-V Linux (需 Zig ≥ 0.14)...$(NC)"
	@cd $(RUST_DIR) && $(ZIGBUILD) --target riscv64gc-unknown-linux-gnu --release
	@echo "$(GREEN)产出: $(RUST_DIR)/target/riscv64gc-unknown-linux-gnu/release/xiyuan$(NC)"

rust-macos-arm64:
	@echo "$(YELLOW)交叉编译 macOS ARM64 — 仅 macOS 宿主机可用$(NC)"
	@echo "$(GREEN)需在 macOS 上执行: cargo zigbuild --target aarch64-apple-darwin --release$(NC)"

# Android 交叉编译（需 cargo-ndk + Android NDK r26+）
rust-android-arm64:
	@echo "$(GREEN)交叉编译 Android ARM64 (cargo-ndk)...$(NC)"
	@cd $(RUST_DIR) && cargo ndk --target aarch64-linux-android --platform 26 -- build --release
	@mkdir -p flutter/android/app/src/main/jniLibs/arm64-v8a
	@cp $(RUST_DIR)/target/aarch64-linux-android/release/libxiyuan_core.so \
	    flutter/android/app/src/main/jniLibs/arm64-v8a/
	@echo "$(GREEN)产出: flutter/android/app/src/main/jniLibs/arm64-v8a/libxiyuan_core.so$(NC)"

rust-cross-all: rust-linux-x86_64 rust-linux-arm64 rust-riscv64 rust-android-arm64
	@echo "$(GREEN)全部交叉编译完成！$(NC)"

# Flutter Android APK
flutter-android:
	@echo "$(GREEN)编译 Flutter Android APK (debug)...$(NC)"
	@cd flutter && flutter build apk --debug
	@echo "$(GREEN)产出: flutter/build/app/outputs/flutter-apk/app-debug.apk$(NC)"

flutter-android-release:
	@echo "$(GREEN)编译 Flutter Android APK (release)...$(NC)"
	@cd flutter && flutter build apk --release
	@echo "$(GREEN)产出: flutter/build/app/outputs/flutter-apk/app-release.apk$(NC)"

# Flutter bridge DLL
flutter-dll:
	@echo "$(GREEN)编译 Flutter 桥接 DLL...$(NC)"
	@cd flutter/rust && cargo build --release
	@echo "$(GREEN)产出: flutter/rust/target/release/xiyuan_flutter_bridge.dll$(NC)"

# Flutter App
flutter-run:
	@echo "$(GREEN)启动 Flutter 应用...$(NC)"
	@cd flutter && flutter run -d windows

# Version info
version:
	@echo "XiYuan Mailbox V3.5.3"
	@rustc -V 2>/dev/null || echo "Rust 未安装"

# XiYuan Mailbox Makefile
# 汐源邮箱 - 潮汐之源，连接无限
# V3.5.2 "Pearl"

.PHONY: help test test-unit test-integration test-all lint format clean install benchmark coverage docs

# Default Lua interpreter
LUA := lua

# Color codes
GREEN := \033[0;32m
YELLOW := \033[0;33m
RED := \033[0;31m
NC := \033[0m # No Color

# Help
help:
	@echo "$(GREEN)XiYuan Mailbox V3.5.2$(NC)"
	@echo ""
	@echo "Usage: make [target]"
	@echo ""
	@echo "Targets:"
	@echo "  $(YELLOW)test$(NC)           Run all unit tests"
	@echo "  $(YELLOW)test-unit$(NC)      Run unit tests"
	@echo "  $(YELLOW)test-integration$(NC) Run integration tests"
	@echo "  $(YELLOW)test-all$(NC)       Run all tests"
	@echo "  $(YELLOW)check$(NC)          Run architecture compliance checks"
	@echo "  $(YELLOW)lint$(NC)           Run linter + compliance checks"
	@echo "  $(YELLOW)format$(NC)         Format code"
	@echo "  $(YELLOW)clean$(NC)          Clean build artifacts"
	@echo "  $(YELLOW)install$(NC)        Install dependencies"
	@echo "  $(YELLOW)benchmark$(NC)       Run benchmarks"
	@echo "  $(YELLOW)coverage$(NC)       Generate coverage report"
	@echo "  $(YELLOW)docs$(NC)           Generate documentation"
	@echo ""

# Test targets
test test-all: test-unit
	@echo "$(GREEN)Running all tests...$(NC)"
	@for dir in tests/unit/*/; do \
		test_name=$$(basename $$dir); \
		echo "$(YELLOW)Testing $$test_name...$(NC)"; \
		$(LUA) $$dir/test_*.lua || exit 1; \
	done
	@echo "$(GREEN)All tests passed!$(NC)"

test-unit:
	@echo "$(GREEN)Running unit tests...$(NC)"
	@$(LUA) tests/unit/optimize/test_optimize.lua || exit 1
	@$(LUA) tests/unit/io/test_io.lua || exit 1
	@$(LUA) tests/unit/cache/test_offline.lua || exit 1
	@echo "$(GREEN)Unit tests passed!$(NC)"

test-integration:
	@echo "$(GREEN)Running integration tests...$(NC)"
	@if [ -d "tests/integration" ]; then \
		for dir in tests/integration/*/; do \
			test_name=$$(basename $$dir); \
			echo "$(YELLOW)Testing $$test_name...$(NC)"; \
			$(LUA) $$dir/test_*.lua || exit 1; \
		done \
	else \
		echo "$(YELLOW)No integration tests found$(NC)"; \
	fi
	@echo "$(GREEN)Integration tests passed!$(NC)"

# Linting + compliance checks
lint: check
	@echo "$(GREEN)Running linter...$(NC)"
	@which luacheck > /dev/null 2>&1 && luacheck src/ tests/ --max-line-length 120 || echo "$(YELLOW)luacheck not installed, skipping...$(NC)"
	@echo "$(GREEN)Lint check complete!$(NC)"

# Architecture compliance checks
check:
	@echo "$(GREEN)Running architecture compliance checks...$(NC)"
	@echo "$(YELLOW)[1/5] Module size check...$(NC)"
	@$(LUA) scripts/check_module_sizes.lua || echo "$(RED)Module size violations found!$(NC)"
	@echo "$(YELLOW)[2/5] Module uniqueness check...$(NC)"
	@$(LUA) scripts/check_duplicates.lua || echo "$(RED)Duplicate modules found!$(NC)"
	@echo "$(YELLOW)[3/5] Documentation consistency check...$(NC)"
	@$(LUA) scripts/verify_docs.lua || echo "$(RED)Documentation inconsistencies found!$(NC)"
	@echo "$(YELLOW)[4/5] Cross-platform compatibility check...$(NC)"
	@$(LUA) scripts/check_platform.lua || echo "$(RED)Cross-platform issues found!$(NC)"
	@echo "$(YELLOW)[5/5] Module comment coverage check...$(NC)"
	@$(LUA) scripts/check_coverage.lua --min=50 --verbose 2>/dev/null || echo "$(YELLOW)Coverage check skipped (script not available)$(NC)"
	@echo "$(GREEN)Compliance checks complete!$(NC)"

# Code formatting
format: format-rust format-lua
	@echo "$(GREEN)Formatting complete!$(NC)"

format-rust:
	@echo "$(GREEN)Formatting Rust...$(NC)"
	@cd rust && cargo fmt --check || (cargo fmt && echo "$(YELLOW)Rust code formatted$(NC)")

format-lua:
	@echo "$(GREEN)Formatting Lua...$(NC)"
	@which stylua > /dev/null 2>&1 && stylua src/ tests/ || echo "$(YELLOW)stylua not installed, skipping Lua format$(NC)"

# Clean
clean:
	@echo "$(GREEN)Cleaning...$(NC)"
	@rm -rf *.log
	@rm -rf coverage/
	@rm -rf .luacov
	@rm -rf test-results/
	@rm -rf release/
	@find . -name "*.luac" -delete 2>/dev/null || true
	@echo "$(GREEN)Clean complete!$(NC)"

# Install dependencies
install:
	@echo "$(GREEN)Installing dependencies...$(NC)"
	@if command -v luarocks > /dev/null 2>&1; then \
		luarocks install busted; \
		luarocks install luacheck; \
	else \
		echo "$(YELLOW)luarocks not found, skipping...$(NC)"; \
	fi
	@echo "$(GREEN)Dependencies installed!$(NC)"

# Benchmark
benchmark:
	@echo "$(GREEN)Running benchmarks...$(NC)"
	@$(LUA) benchmarks/benchmark.lua

# Coverage
coverage:
	@echo "$(GREEN)Generating coverage report...$(NC)"
	@mkdir -p coverage
	@$(LUA) -e "
		local runner = require('src.xiyan.qa.XiYuanTestRunner')
		local r = runner.new({
			coverage = true,
			coverage_output = 'coverage/coverage.json',
			include = {'src/'},
			output = 'coverage/test.log'
		})
		local results = r:run({'tests/unit/'})
		print('Coverage report generated at coverage/coverage.json')
	"
	@echo "$(GREEN)Coverage report generated!$(NC)"

# Documentation
docs:
	@echo "$(GREEN)Generating documentation...$(NC)"
	@if command -v ldoc > /dev/null 2>&1; then \
		ldoc .; \
	else \
		echo "$(YELLOW)ldoc not installed, skipping...$(NC)"; \
	fi
	@echo "$(GREEN)Documentation generated!$(NC)"

# Quick test (runs fast unit tests)
quick:
	@echo "$(GREEN)Running quick tests...$(NC)"
	@$(LUA) tests/unit/optimize/test_optimize.lua
	@echo "$(GREEN)Quick tests passed!$(NC)"

# Watch mode (requires inotify-tools)
watch:
	@echo "$(GREEN)Watching for changes...$(NC)"
	@which inotifywait > /dev/null 2>&1 && \
		inotifywait -e modify -r src/ tests/ --quiet && \
		$(MAKE) test || \
		echo "$(YELLOW)inotify-tools not installed, skipping watch mode...$(NC)"

# Docker build
docker-build:
	@echo "$(GREEN)Building Docker image...$(NC)"
	@docker build -t xiyuan-mailbox:latest .

# Docker test
docker-test:
	@echo "$(GREEN)Running tests in Docker...$(NC)"
	@docker run --rm xiyuan-mailbox:latest make test

# Release
release:
	@echo "$(GREEN)Creating release package...$(NC)"
	@VERSION=$$(git describe --tags 2>/dev/null || echo "dev"); \
	mkdir -p release; \
	tar -czf release/xiyuan-mailbox-$$VERSION.tar.gz \
		--exclude='.git' \
		--exclude='tests' \
		--exclude='benchmarks' \
		--exclude='.github' \
		.; \
	echo "$(GREEN)Release package created: release/xiyuan-mailbox-$$VERSION.tar.gz$(NC)"

# ── Rust 交叉编译目标（需要 cargo-zigbuild + Zig ≥ 0.13）──

RUST_DIR := rust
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
# 前置: cargo install cargo-ndk && rustup target add aarch64-linux-android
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
	@echo "XiYuan Mailbox V3.5.2"
	@rustc -V 2>/dev/null || echo "Rust 未安装"
	@$(LUA) -v 2>/dev/null || echo "Lua 未安装"

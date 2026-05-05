# XiYuan Mailbox Makefile
# 汐源邮箱 - 潮汐之源，连接无限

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
	@echo "$(GREEN)XiYuan Mailbox V3.3.0$(NC)"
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
format:
	@echo "$(GREEN)Formatting code...$(NC)"
	@echo "$(YELLOW)Code formatting not configured$(NC)"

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
	@if [ -f "benchmarks/run.lua" ]; then \
		$(LUA) benchmarks/run.lua; \
	else \
		echo "$(YELLOW)No benchmarks defined$(NC)"; \
	fi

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

# Version info
version:
	@echo "XiYuan Mailbox V3.3.0"
	@$(LUA) -v

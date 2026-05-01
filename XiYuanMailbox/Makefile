# XiYuan Mailbox Makefile
# 汐源邮箱 - 潮汐之源，连接无限

# 版本信息
VERSION = 3.1.0
CODENAME = Ocean

.PHONY: all help test bench clean install uninstall build ext docs

# 默认目标
all: help

# 帮助信息
help:
	@echo "XiYuan Mailbox v$(VERSION) \"$(CODENAME)\" - 汐源邮箱"
	@echo ""
	@echo "可用目标:"
	@echo "  build      - 构建项目"
	@echo "  ext        - 编译 C 扩展"
	@echo "  test       - 运行单元测试"
	@echo "  bench      - 运行性能测试"
	@echo "  compat     - 运行兼容性测试"
	@echo "  clean      - 清理构建产物"
	@echo "  install    - 安装到系统"
	@echo "  uninstall  - 从系统卸载"
	@echo "  docs       - 生成文档"
	@echo "  lint       - 代码检查"
	@echo ""

# 构建项目
build:
	@echo "构建 XiYuan Mailbox..."
	@lua -c "package.path = './src/?.lua;./src/?/init.lua;' .. package.path" src/xiyan/init.lua
	@echo "构建完成!"

# 编译 C 扩展
ext:
	@echo "编译 C 扩展..."
	@make -C ext
	@echo "C 扩展编译完成!"

# 运行单元测试
test:
	@echo "运行单元测试..."
	@lua tests/run.lua

# 运行性能测试
bench:
	@echo "运行性能测试..."
	@lua benchmarks/benchmark.lua

# 运行兼容性测试
compat:
	@echo "运行兼容性测试..."
	@lua tests/compat.lua

# 清理构建产物
clean:
	@echo "清理构建产物..."
	@rm -rf src/*.lua.out
	@rm -rf ext/*.o
	@rm -rf ext/*.so
	@rm -rf ext/*.dll
	@make -C ext clean
	@echo "清理完成!"

# 安装
install:
	@echo "安装 XiYuan Mailbox..."
	@lua scripts/install.lua

# 卸载
uninstall:
	@echo "卸载 XiYuan Mailbox..."
	@lua scripts/install.lua uninstall

# 生成文档
docs:
	@echo "生成文档..."
	@lua scripts/gen_docs.lua
	@echo "文档生成完成!"

# 代码检查
lint:
	@echo "代码检查..."
	@luac -p src/xiyan/init.lua
	@find src/xiyan -name "*.lua" -exec luac -p {} \;
	@echo "代码检查完成!"

# 完整构建
full: build ext test
	@echo ""
	@echo "✓ 完整构建成功!"
	@echo "  - Lua 模块: 已构建"
	@echo "  - C 扩展: 已编译"
	@echo "  - 单元测试: 已通过"

# 发布构建
dist: clean build ext docs
	@echo ""
	@echo "✓ 发布构建完成!"
	@echo "  请查看 dist/ 目录"

# 开发环境
dev: build ext test bench compat
	@echo ""
	@echo "✓ 开发环境就绪!"

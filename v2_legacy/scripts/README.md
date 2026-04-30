# 汐源邮箱 脚本工具

本目录包含汐源邮箱（XiYuan Mailbox）的构建、测试和部署脚本。

## 脚本列表

### build_ext.sh - C/C++ 扩展编译脚本

编译汐源邮箱的 C/C++ 扩展模块（zlib、crypto、thread 等）。

```bash
# 编译所有扩展
./build_ext.sh

# 调试模式编译
./build_ext.sh --debug

# 清理编译文件
./build_ext.sh --clean

# 编译特定模块
./build_ext.sh --zlib
```

### setup.sh - 安装脚本

安装汐源邮箱的依赖项和配置。

```bash
# 安装所有依赖
./setup.sh

# 开发模式安装
./setup.sh --dev

# 仅配置（不安装依赖）
./setup.sh --config

# 跳过 C 扩展编译
./setup.sh --skip-ext

# 卸载
./setup.sh --uninstall
```

### test.sh - 测试脚本

运行汐源邮箱的单元测试和集成测试。

```bash
# 运行所有测试
./test.sh

# 仅运行单元测试
./test.sh --unit

# 带覆盖率报告
./test.sh --coverage

# 详细输出
./test.sh --verbose

# 遇到错误停止
./test.sh --stop

# 运行指定模块测试
./test.sh --module=crypto
```

### package.sh - 打包脚本

将汐源邮箱打包为可分发格式。

```bash
# 创建 tar.gz 包
./package.sh --tar

# 创建 zip 包
./package.sh --zip

# 打包所有平台
./package.sh --all

# 指定版本
./package.sh --version=2.0.0

# 指定输出目录
./package.sh --output=/tmp/dist

# 清理构建目录
./package.sh --clean
```

## 快速开始

### 首次安装

```bash
# 1. 克隆项目
git clone https://github.com/xiyuan/xiyuan-mailbox.git
cd xiyuan-mailbox

# 2. 运行安装脚本
./scripts/setup.sh

# 3. 配置账户
vim ~/.xiyuan/account.toml

# 4. 启动汐源邮箱
lua src/init.lua
```

### 日常开发

```bash
# 编译 C 扩展
./scripts/build_ext.sh

# 运行测试
./scripts/test.sh

# 运行特定模块测试
./scripts/test.sh --module=xiyuan_crypto

# 打包发布
./scripts/package.sh --all
```

### 创建发布包

```bash
# 设置版本
export VERSION=2.0.0

# 打包所有平台
./scripts/package.sh --all --version=$VERSION

# 上传发布
gh release create v$VERSION \
  --title "汐源邮箱 v$VERSION" \
  dist/*.tar.gz \
  dist/*.zip
```

## 依赖项

### 系统依赖

- Lua 5.4+ 或 LuaJIT 2.1+
- OpenSSL 开发库
- GCC/Clang 编译器
- CMake 3.10+（用于 C 扩展）

### Lua 依赖

- luasocket - 网络通信
- luafilesystem - 文件系统操作
- luasec - SSL/TLS 支持
- lua-cjson - JSON 处理
- luv - libuv 绑定

## 环境变量

| 变量 | 说明 | 默认值 |
|------|------|--------|
| LUA_CMD | Lua 解释器命令 | lua |
| LUA_PATH | Lua 模块搜索路径 | 自动设置 |
| LUA_CPATH | C 模块搜索路径 | 自动设置 |
| XIYUAN_HOME | 配置目录 | ~/.xiyuan |
| XIYUAN_DATA | 数据目录 | ~/.xiyuan/data |
| XIYUAN_LOG | 日志文件 | ~/.xiyuan/logs/app.log |

## 故障排除

### C 扩展编译失败

```bash
# 检查依赖
apt-get install build-essential libssl-dev

# 查看详细错误
./build_ext.sh --verbose
```

### 测试失败

```bash
# 查看详细输出
./test.sh --verbose

# 停在第一个错误
./test.sh --stop

# 检查测试日志
cat /tmp/test_output_$$.log
```

### 打包失败

```bash
# 清理后重试
./package.sh --clean
./package.sh --tar
```

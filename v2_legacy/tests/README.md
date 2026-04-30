# tests/ - 汐源邮箱测试目录

本目录包含汐源邮箱的测试文件。

## 目录结构

```
tests/
├── unit/              # 单元测试
│   ├── core/         # 核心模块测试
│   ├── protocol/     # 协议模块测试
│   ├── service/       # 服务模块测试
│   └── ui/           # UI 模块测试
│
├── integration/       # 集成测试
│   ├── imap_test.lua
│   ├── smtp_test.lua
│   └── oauth_test.lua
│
├── fixtures/         # 测试数据
│   ├── emails/       # 邮件样本
│   ├── configs/      # 配置样本
│   └── certificates/ # 证书样本
│
├── benchmark.lua     # 性能测试
├── run.lua           # 测试运行器
└── README.md         # 本文件
```

## 运行测试

### 运行所有测试

```bash
./scripts/test.sh
```

### 运行单元测试

```bash
./scripts/test.sh --unit
```

### 运行集成测试

```bash
./scripts/test.sh --integration
```

### 运行性能测试

```bash
./scripts/test.sh --benchmark
```

### 带覆盖率报告

```bash
./scripts/test.sh --coverage
```

## 编写测试

### 单元测试示例

```lua
local test = require("test_framework")

test.describe("xiyuan_config", function()
    test.it("should load configuration", function()
        local config = require("xiyuan_config")
        local ok, result = config.load("config/xiyuan.toml")
        test.assert(ok, "configuration should load successfully")
        test.assert(result.app.name == "XiYuan Mailbox")
    end)
end)
```

### 测试框架

测试使用自定义测试框架，支持：
- `describe` - 测试套件
- `it` - 测试用例
- `before` / `after` - 钩子函数
- `beforeEach` / `afterEach` - 每个测试前后的钩子
- `assert` - 断言方法
- `mock` - 模拟函数

## 测试数据

测试数据放在 `fixtures/` 目录：

- `emails/` - 测试用邮件样本（RFC 822 格式）
- `configs/` - 测试用配置文件
- `certificates/` - 测试用 SSL 证书

## 持续集成

测试脚本集成在 CI/CD 流程中：

1. 每次提交触发单元测试
2. 合并请求触发完整测试
3. 发布前运行性能测试

## 覆盖率目标

| 模块 | 覆盖率目标 |
|------|-----------|
| 核心模块 | 90% |
| 协议模块 | 85% |
| 服务模块 | 80% |
| UI 模块 | 70% |
| 整体 | 80% |

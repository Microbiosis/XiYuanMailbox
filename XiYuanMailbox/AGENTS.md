# XiYuan Mailbox AGENTS.md

XiYuan Mailbox 开发规范与项目状态文档。

---

## 项目概述

- **名称**: XiYuan Mailbox (汐源邮箱)
- **版本**: v3.2.0 "Stellar"
- **描述**: 纯 Lua 实现的现代邮箱客户端
- **许可**: MIT

---

## 技术栈

| 组件 | 技术 |
|------|------|
| 语言 | Lua 5.4+ |
| 包管理 | LuaRocks |
| 测试框架 | XiYuanTest (自定义) |
| 构建工具 | Makefile |

---

## 目录结构

```
XiYuanMailbox/
├── src/xiyan/           # 核心模块
│   ├── core/            # 核心工具
│   ├── ui/              # UI 模块
│   ├── cache/           # 缓存模块
│   ├── batch/           # 批处理模块
│   ├── sync/            # 同步模块
│   ├── offline/         # 离线支持
│   ├── import/          # 导入功能
│   ├── export/          # 导出功能
│   ├── optimize/        # 性能优化
│   ├── qa/              # 测试框架
│   └── test/            # 测试工具
├── tests/unit/          # 单元测试
├── docs/                # 文档
└── examples/            # 示例
```

---

## 模块导出模式

所有模块必须遵循以下导出模式：

```lua
-- 方式 1: 返回表
local M = {}
M.method = function() end
return M

-- 方式 2: 返回工厂函数
return {
    new = function(options) ... end,
    TYPE = {...},
    ...
}
```

---

## 测试规范

### 测试框架

项目使用自定义 XiYuanTest 框架。

### 运行测试

```bash
# 单个测试
lua tests/unit/core/test_config.lua

# 环境变量
export XIYUAN_SRC_PATH=/path/to/src
```

### 测试结构

```lua
local Test = XiYuanTest.new("TestName")

Test:before_all(function(env)
    -- 初始化
end)

Test:after_all(function(env)
    -- 清理
end)

Test:before_each(function(env)
    -- 每个测试前
end)

Test:test("test name", function(env)
    env.assert_true(true)
end)

Test:run()
return Test
```

---

## 当前开发状态

### v3.2.0 "Stellar" Phase 进度

| Phase | 模块 | 状态 |
|-------|------|------|
| 1 | 智能文件夹与标签系统 | ✅ 完成 |
| 2 | 邮件规则引擎 | ✅ 完成 |
| 3 | 批量操作与定时处理 | ✅ 完成 |
| 4 | 邮箱清理向导 | ✅ 完成 |
| 5 | 通知系统 | ✅ 完成 |
| 6 | 离线缓存与数据同步 | ✅ 完成 |
| 7 | 数据导入导出 | ✅ 完成 |
| 8 | 性能优化 | ✅ 完成 |
| 9 | 测试框架与 CI/CD | ✅ 完成 |
| 10 | v3.2.0 正式发布 | ✅ 完成 |

### 测试验证状态

**已验证通过的测试** (~521+ tests):

| 目录 | 测试数 | 状态 |
|------|--------|------|
| core | 54 | ✅ |
| crypto | 12 | ✅ |
| io | 6 | ✅ |
| template | 115 | ✅ |
| theme | 33 | ✅ (1 环境相关) |
| ui (XiYuanNotify) | 32 | ✅ |
| search | 20 | ✅ |
| spell | 4 | ✅ |
| plugin | 33 | ✅ |
| cache | 51 | ✅ |
| optimize | 47 | ✅ |
| qa | 27 | ✅ |
| batch | 56 | ✅ |
| cleanup | 51 | ✅ |
| service (importer/exporter) | 40 | ✅ |

**待调查问题**:

- platform/protocol/security: 环境变量相关测试
- market: 测试框架兼容性问题
- ui (test_ui.lua): 终端交互测试

---

## 已知约束

1. 需要 Lua 5.4+
2. 某些功能依赖 C 扩展
3. 桌面通知需要系统通知工具

---

## 命名规范

| 类型 | 规范 | 示例 |
|------|------|------|
| 模块文件 | XiYuan*.lua | XiYuanConfig.lua |
| 类名 | XiYuan* | XiYuanCache |
| 常量 | UPPER_SNAKE | MAX_SIZE |
| 私有方法 | _method | _init |
| 测试文件 | test_*.lua | test_config.lua |

---

## 版本代号

| 版本 | 代号 | 主题 |
|------|------|------|
| v3.0 | Ocean | 基础奠定 |
| v3.1 | Moonlight | 功能完善 |
| v3.2 | Stellar | 全面优化 |

---

## 问题记录

### 2026-05-01: 文档重复与结构混乱

**问题**:
- 重复文档: `CHANGELOG.md` 和 `docs/CHANGELOG.md`
- 版本错误: `RELEASE_NOTES.md` 标注 v3.1.0，实际应为 v3.2.0
- 版本代号错误: v3.1.0 标注为 "Ocean"（实为 "Moonlight"）
- 日期不一致: 各文档日期格式和数值不统一
- 历史记录分散: 各版本规划文档缺少统一索引

**修复**:
1. 合并 `docs/CHANGELOG.md` 到根目录 `CHANGELOG.md`
2. 更新 `RELEASE_NOTES.md` 为 v3.2.0 "Stellar"
3. 修复所有版本代号和日期
4. 创建 `docs/DEVELOPMENT_HISTORY.md` 作为历史索引
5. 更新 `docs/README.md` 作为文档目录索引
6. 删除重复的 `docs/CHANGELOG.md`

**保留**: 所有历史规划文档 (XiYuanPlan_v3.0.md, XiYuanPlan_v3.1.md 等) - 作为版本发展路线记录

---

### 2026-05-01: 测试虚假标记问题

**问题**: AGENTS.md 中标记为"通过"的测试实际未执行（16个测试文件缺失 `Test:run()` 调用）

**修复**: 添加了所有测试文件的 `Test:run()` 调用

**影响**: 原标记 846+ 测试 → 实际验证 521+ 测试

---

**最后更新**: 2026-05-01

# XiYuanMailbox 修复完善方案

**制定时间**: 2026-05-02 12:05:30 CST
**依据**: 真实进度检测报告

---

## 问题总览

| 问题类型 | 数量 | 优先级 |
|----------|------|--------|
| 🔴 重复模块 | 6 | P0 |
| ⚠️ 缺失模块 | 2 | P1 |
| 🟡 废弃文件 | 2 | P2 |

---

## P0: 重复模块清理

### 问题分析

6 个模块存在重复实现，导致：
- 代码冗余 (~10,000 行)
- 版本不一致
- 维护困难
- 混淆使用者

### 详细对比

#### 1. XiYuanCLI

| 位置 | 行数 | 版本 |
|------|------|------|
| src/xiyan/ui/XiYuanCLI.lua | 70 | 简化版 |
| src/xiyan/ui/cli/XiYuanCLI.lua | 1118 | 完整版 |

**分析**: ui/ 版本是早期占位符，cli/ 版本功能完整。

**决策**: 删除 `src/xiyan/ui/XiYuanCLI.lua`，保留 `src/xiyan/ui/cli/XiYuanCLI.lua`

---

#### 2. XiYuanCache

| 位置 | 行数 | 版本 |
|------|------|------|
| src/xiyan/cache/XiYuanCache.lua | 694 | 完整版 |
| src/xiyan/storage/XiYuanCache.lua | 868 | 早期版 |

**分析**: cache/ 版本较新，storage/ 版本有残留的 `__name` 属性。

**决策**: 删除 `src/xiyan/storage/XiYuanCache.lua`，保留 `src/xiyan/cache/XiYuanCache.lua`

---

#### 3. XiYuanGUI

| 位置 | 行数 | 版本 |
|------|------|------|
| src/xiyan/ui/XiYuanGUI.lua | 776 | 简化版 |
| src/xiyan/ui/gui/XiYuanGUI.lua | 1834 | 完整版 |

**分析**: gui/ 版本更完整，有视图系统和数据管理。

**决策**: 删除 `src/xiyan/ui/XiYuanGUI.lua`，保留 `src/xiyan/ui/gui/XiYuanGUI.lua`

---

#### 4. XiYuanSync

| 位置 | 行数 | 版本 |
|------|------|------|
| src/xiyan/service/XiYuanSync.lua | 715 | 完整版 |
| src/xiyan/sync/XiYuanSync.lua | 543 | 早期版 |

**分析**: service/ 版本有 `__name` 属性和更多同步功能。

**决策**: 删除 `src/xiyan/sync/XiYuanSync.lua`，保留 `src/xiyan/service/XiYuanSync.lua`

---

#### 5. XiYuanTUI

| 位置 | 行数 | 版本 |
|------|------|------|
| src/xiyan/ui/XiYuanTUI.lua | 1046 | 完整版 |
| src/xiyan/ui/tui/XiYuanTUI.lua | 681 | 简化版 |

**分析**: ui/ 版本更完整，有 `__index` 和更多常量定义。

**决策**: 删除 `src/xiyan/ui/tui/XiYuanTUI.lua`，保留 `src/xiyan/ui/XiYuanTUI.lua`

---

#### 6. XiYuanTheme

| 位置 | 行数 | 版本 |
|------|------|------|
| src/xiyan/ui/XiYuanTheme.lua | 750 | 完整版 |
| src/xiyan/theme/XiYuanTheme.lua | 480 | 简化版 |

**分析**: ui/ 版本更完整，有更多主题类型和加载功能。

**决策**: 删除 `src/xiyan/theme/XiYuanTheme.lua`，保留 `src/xiyan/ui/XiYuanTheme.lua`

---

### 清理执行计划

```bash
# P0 阶段: 删除重复模块
rm src/xiyan/ui/XiYuanCLI.lua          # 保留 cli/XiYuanCLI.lua
rm src/xiyan/storage/XiYuanCache.lua    # 保留 cache/XiYuanCache.lua
rm src/xiyan/ui/XiYuanGUI.lua          # 保留 gui/XiYuanGUI.lua
rm src/xiyan/sync/XiYuanSync.lua       # 保留 service/XiYuanSync.lua
rm src/xiyan/ui/tui/XiYuanTUI.lua      # 保留 ui/XiYuanTUI.lua
rm src/xiyan/theme/XiYuanTheme.lua     # 保留 ui/XiYuanTheme.lua

# P0 阶段: 删除空目录
rmdir src/xiyan/ui/cli 2>/dev/null || true
rmdir src/xiyan/ui/tui 2>/dev/null || true
rmdir src/xiyan/ui/gui 2>/dev/null || true
rmdir src/xiyan/sync 2>/dev/null || true
rmdir src/xiyan/storage 2>/dev/null || true
rmdir src/xiyan/theme 2>/dev/null || true
```

**预计减少**: ~6,000 行重复代码

---

## P1: 缺失模块实现

### 问题分析

规划中的 2 个解析器模块缺失：
- XiYuanMboxParser - MBOX 邮箱格式解析器
- XiYuanEMLParser - EML 单邮件格式解析器

### 实现计划

#### XiYuanMboxParser

**位置**: src/xiyan/io/XiYuanMboxParser.lua
**行数预计**: ~800 行
**功能**:
- 解析 MBOX 格式邮箱文件
- 提取邮件头信息
- 支持增量解析
- 错误恢复

#### XiYuanEMLParser

**位置**: src/xiyan/io/XiYuanEMLParser.lua
**行数预计**: ~600 行
**功能**:
- 解析 EML 单邮件格式
- 提取 MIME 多部分内容
- 附件分离
- 编码处理

### 实现计划

```
P1 阶段:
1. 实现 XiYuanMboxParser (优先级: 高)
2. 实现 XiYuanEMLParser (优先级: 中)
3. 编写测试用例
4. 更新文档
```

---

## P2: 废弃文件清理

### 问题分析

存在 2 个误创建的废弃文件：
- nul - 命令错误输出 (22 字节) ✅ 已删除
- luac.out - 编译产物 (623 字节) ✅ 已删除

### 执行计划

```
P2 阶段:
1. 确认无其他废弃文件
2. 添加 .gitignore 规则防止编译产物提交
```

---

## 执行时间表

| 阶段 | 任务 | 预计时间 | 风险 |
|------|------|----------|------|
| P0 | 重复模块清理 | 30 分钟 | 低 |
| P1 | XiYuanMboxParser | 2 小时 | 中 |
| P1 | XiYuanEMLParser | 1.5 小时 | 中 |
| P2 | 废弃文件清理 | 5 分钟 | 低 |

---

## 预期结果

### 清理前

| 指标 | 数值 |
|------|------|
| Lua 文件数 | 119 |
| 代码总行数 | 67,458 |
| 重复代码 | ~6,000 行 |

### 清理后

| 指标 | 数值 |
|------|------|
| Lua 文件数 | 113 |
| 代码总行数 | ~61,000 |
| 重复代码 | 0 |

### 完整实现后

| 指标 | 数值 |
|------|------|
| Lua 文件数 | 115 |
| 代码总行数 | ~63,000 |
| 缺失模块 | 0 |
| 实现率 | 100% |

---

## 风险控制

### 风险 1: 删除错误文件

**措施**:
- 执行前备份 git
- 使用 diff 确认差异
- 逐个删除并测试

### 风险 2: 模块依赖断裂

**措施**:
- 删除前检查 require 引用
- 更新所有引用路径
- 运行完整测试套件

### 风险 3: 新模块实现偏离规划

**措施**:
- 严格按 CHANGELOG.md 规划实现
- 编写单元测试验证
- 更新 API.md 文档

---

## 验证清单

- [ ] P0: 删除 6 个重复模块文件
- [ ] P0: 删除 6 个空目录
- [ ] P0: 更新模块引用路径
- [ ] P0: 运行测试验证无错误
- [ ] P1: 实现 XiYuanMboxParser
- [ ] P1: 实现 XiYuanEMLParser
- [ ] P1: 编写解析器测试用例
- [ ] P1: 更新 API.md 文档
- [ ] P2: 确认无废弃文件
- [ ] P2: 添加 .gitignore 规则

---

**方案制定**: 2026-05-02 12:05:30 CST

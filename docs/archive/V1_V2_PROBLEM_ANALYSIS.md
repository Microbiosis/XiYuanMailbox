# XiYuan Mailbox V1/V2 问题分析报告

> **已归档**（2026-12-12）：记录 V1/V2 的架构问题清单，所涉及的模块与目录已不存在。文中数字与结构为当时状态，不代表现状。
> **现状入口**：[ARCHITECTURE.md](../ARCHITECTURE.md)

> 分析 V1 和 V2 版本的架构问题，为 V3 提供经验教训

---

## 执行摘要

| 版本 | 主要问题 | 状态 |
|------|---------|------|
| V1 | 命名混乱、目录结构不清晰、模块组织混乱 | 已归档 |
| V2 | 命名冗余、模块重复、层级不一致 | 已归档 |
| V3 | 解决上述所有问题 | 开发中 |

---

## V1 版本问题详析

### 1.1 命名规范问题

**问题**: 使用小写 `xiyuan/` 作为目录前缀，与代码中的 `XiYuan` 类名不匹配。

```
v1_legacy/xiyuan/           # 小写目录
├── core/error/init.lua     # 模块内用 XiYuanError
├── lib/utils/common.lua    # lib vs core 边界不清
```

**后果**: 
- 代码可读性差
- 新开发者难以理解模块结构
- 与 Lua 社区惯例不一致

**教训**: 统一使用 PascalCase (`XiYuan`) 作为模块前缀。

### 1.2 目录结构问题

**问题**: 功能划分不清晰，`core/`、`lib/`、`cloud/` 边界模糊。

```
v1_legacy/xiyuan/
├── core/                   # 配置、错误、日志
├── lib/                    # 工具、认证、网络
└── cloud/                  # 云服务适配
```

**后果**:
- 找不到模块该放哪里
- 模块之间职责重叠
- 难以定位问题

**教训**: 按功能分层 (layer)，同层按职责划分 (module)。

### 1.3 文件命名冗余

**问题**: `logger/logger_config.lua` 这样的文件名重复了目录名。

```
v1_legacy/xiyuan/core/logger/
├── logger_config.lua       # 冗余: logger_config vs logger
├── logger_formatter.lua
└── logger_core.lua
```

**教训**: 文件名应表达具体功能，而不是重复模块名。

---

## V2 版本问题详析

### 2.1 命名冗余 (最严重)

**问题**: 路径和文件名都包含模块名，造成三重重复。

```
v2_legacy/src/
└── xiyuan/
    ├── xiyuan_e2ee/
    │   └── xiyuan_e2ee/
    │       └── xiyuan_e2ee/key.lua   # 路径和文件名都重复
```

**教训**: 模块名只应出现一次，要么在目录名，要么在文件名，不能同时出现。

### 2.2 模块重复

**问题**: 相同或相似的模块在多个位置存在。

| 模块 | 出现位置 |
|------|---------|
| cache | `src/xiyuan/xiyuan_cache/` 和 `src/storage/xiyuan_cache/` |
| logger | `src/xiyuan/xiyuan_log/` 和 `src/xiyuan/xiyuan_logger/` |

**教训**: 每个功能模块只能有唯一路径。使用统一的模块注册表管理。

### 2.3 目录嵌套过深

**问题**: 界面相关目录嵌套 4 层。

```
src/tui/
└── desktop/
    └── xiyuan_desktop/
        └── xiyuan_desktop/
            └── component/           # 5 层，实际只需要 3 层
```

**教训**: 目录最多 3 层 (父/模块/子模块)，超过必须重构。

### 2.4 层级命名不一致

**问题**: 同级目录命名风格不同。

```
v2_legacy/src/
├── xiyuan/                 # 全小写 + 下划线
├── storage/                # 全小写，无前缀
├── protocol/               # 全小写，无前缀
├── tui/                    # 全小写，无前缀
└── ui/                     # 全小写，无前缀
```

**教训**: 同级目录必须风格一致。V3 统一使用 `xiyan/` 前缀。

### 2.5 子目录同名前缀

**问题**: 子目录与父目录同名。

```
src/tui/xiyuan_tui/         # tui 下有 xiyuan_tui
src/ui/xiyuan_widget/       # ui 下有 xiyuan_widget
```

**教训**: 子目录名不应与父目录名有包含关系。

---

## V2 问题统计

| 问题类型 | 出现次数 | 严重程度 |
|---------|---------|---------|
| 路径冗余 | 32 | 高 |
| 模块重复 | 5 | 中 |
| 嵌套过深 | 8 | 中 |
| 命名不一致 | 15 | 低 |

---

## V3 改进措施

### 3.1 命名规范

```
✅ 正确:
src/xiyan/
├── core/
│   └── XiYuanConfig.lua   # XiYuan 前缀，PascalCase
├── protocol/
│   └── XiYuanIMAP.lua
└── service/
    └── XiYuanMail.lua

❌ 错误:
src/xiyan/
├── xiyuan_config/         # 不允许
│   └── xiyuan_config/loader.lua  # 不允许
```

### 3.2 目录结构

```
✅ 正确: 最多 3 层
src/xiyan/
└── {layer}/
    └── {module}.lua

❌ 错误: 超过 3 层
src/tui/desktop/xiyuan_desktop/xiyuan_desktop/component/
```

### 3.3 模块唯一性

```lua
-- 模块注册表 (module_registry.lua)
local MODULES = {
    -- 每个模块只出现一次
    config = "xiyan.core.XiYuanConfig",
    log = "xiyan.core.XiYuanLog",
    cache = "xiyan.storage.XiYuanCache",  -- storage 下唯一的 cache
}
```

---

## 检查清单

### 代码审查必须检查

- [ ] 模块路径无冗余 (`module/module/` 禁止)
- [ ] 文件名无重复模块名 (`module/module_file.lua` 禁止)
- [ ] 目录嵌套不超过 3 层
- [ ] 同功能模块只有唯一路径
- [ ] 同级目录命名风格一致

### CI 检查 (建议)

```bash
# 检测路径冗余
find src -type d -name "*_*" | while read d; do
    base=$(basename "$d")
    parent=$(basename "$(dirname "$d")")
    if [[ "$base" == "$parent"* ]] || [[ "$base" == "$parent" ]]; then
        echo "WARNING: Redundant path $d"
    fi
done

# 检测嵌套深度
find src -type d -printf '%d %p\n' | awk '$1 > 3 {print "WARNING: Too deep " $2}'
```

---

## 总结

| 问题 | V1 | V2 | V3 |
|------|----|----|-----|
| 命名规范 | ❌ 混乱 | ❌ 冗余 | ✅ 统一 |
| 目录结构 | ❌ 边界不清 | ❌ 嵌套过深 | ✅ 清晰 |
| 模块组织 | ❌ 分散 | ❌ 重复 | ✅ 唯一 |
| 层级一致 | ❌ 不一致 | ❌ 不一致 | ✅ 一致 |
| 可维护性 | ❌ 差 | ❌ 差 | ✅ 好 |

---

> 本文档由 Agent 在创建 V3 项目时生成
> 分析时间: 2026年4月

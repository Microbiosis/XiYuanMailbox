# XiYuan Mailbox 代码注释规范 v1.0

> **版本**: v1.0  
> **制定时间**: 2026-05-02  
> **目标**: 100% 注释覆盖率

---

## 第一章：规范原则

### 1.1 核心原则

| 原则 | 说明 |
|------|------|
| 完整性 | 所有代码必须包含注释，无例外 |
| 准确性 | 注释必须与代码行为一致 |
| 可读性 | 使用统一格式，便于工具解析 |
| 双语性 | 关键注释中英双语，其他可单语 |

### 1.2 注释语言策略

| 注释位置 | 语言要求 | 示例 |
|----------|----------|------|
| 模块头部 | 中英双语 | `--[[ 模块描述 ]]` |
| 函数声明 | 中英双语 | `--- 中文 @en English` |
| 函数参数 | 中英双语 | `@tparam string str 字符串 @en string value` |
| 复杂逻辑 | 中文优先 | `-- 业务逻辑说明` |
| 简单逻辑 | 单语即可 | `-- 初始化变量` |
| TODO/FIX | 中英双语 | `-- TODO: 优化性能 @en optimize performance` |

---

## 第二章：注释格式规范

### 2.1 模块头部注释（必须）

```lua
--[[
    ModuleName.lua - 模块简短描述 @en module description

    汐源邮箱 - 潮汐之源，连接无限 @en XiYuan Mailbox

    详细功能说明 @en Detailed description
    1. 功能一 @en Feature one
    2. 功能二 @en Feature two
--]]
```

### 2.2 分隔线格式

```lua
------------------------------------------------------------------------------
-- 章节标题 @en Section Title
------------------------------------------------------------------------------
```

### 2.3 函数注释（必须）

```lua
--- 函数功能描述 @en Function description
--- @param param1 string 参数描述 @en parameter description
--- @param param2 number 参数描述 @en parameter description
--- @return boolean 返回描述 @en return description
--- @raise error 当参数无效时 @en raises error when invalid
function ModuleName.function_name(param1, param2)
    -- 函数实现
end
```

### 2.4 变量/常量注释

```lua
--- 常量描述 @en constant description
local CONSTANT_NAME = "value"

--- 变量描述 @en variable description
local variable_name = initial_value
```

### 2.5 复杂逻辑注释

```lua
-- 业务逻辑说明 @en business logic explanation
-- 1. 步骤一 @en step one
-- 2. 步骤二 @en step two
if condition then
    -- 处理特殊情况 @en handle special case
    do_something()
end
```

### 2.6 表格/结构体注释

```lua
--- 配置项说明 @en configuration options
--- @field enabled boolean 启用开关 @en enable flag
--- @field timeout number 超时时间(秒) @en timeout in seconds
local DEFAULT_CONFIG = {
    enabled = true,
    timeout = 30,
}
```

---

## 第三章：LDoc 标签规范

### 3.1 标准标签

| 标签 | 用途 | 示例 |
|------|------|------|
| `@param` | 参数说明 | `@param name type description @en description` |
| `@return` | 返回值说明 | `@return type description @en description` |
| `@raise` | 异常说明 | `@raise error description @en description` |
| `@see` | 引用其他函数 | `@see OtherModule.function` |
| `@usage` | 使用示例 | `@usage Module.func(arg)` |
| `@type` | 类型定义 | `@type MyClass` |
| `@class` | 类定义 | `@class MyClass` |
| `@function` | 函数定义 | `@function MyClass.method` |
| `@field` | 字段说明 | `@field name type description` |
| `@module` | 模块定义 | `@module ModuleName` |
| `@release` | 发布版本 | `@release v3.3.0` |

### 3.2 类型标注

| 类型 | 标注 | 说明 |
|------|------|------|
| 字符串 | `string` | 普通字符串 |
| 数字 | `number` | 整数或浮点数 |
| 布尔 | `boolean` | true/false |
| 表格 | `table` | Lua 表 |
| 函数 | `function` | 函数类型 |
| nil | `nil` | 空值 |
| 任意 | `*` | 任意类型 |
| 可选 | `type|nil` | 可为 nil |
| 可选参数 | `[opt]` | 参数可选 |

---

## 第四章：注释检查清单

### 4.1 模块级别

- [ ] 模块头部完整注释（包含模块名、描述、作者）
- [ ] 每个章节有分隔线和标题
- [ ] 每个公开函数有 LDoc 注释
- [ ] 每个私有函数有简要注释
- [ ] 重要常量/表格有注释

### 4.2 函数级别

- [ ] 函数用途说明
- [ ] 所有参数说明（名称、类型、含义）
- [ ] 返回值说明
- [ ] 可能的异常说明
- [ ] 复杂逻辑行内注释

### 4.3 覆盖率统计

```bash
# 统计注释覆盖率
grep -r "^---" src/ --include="*.lua" | wc -l  # 函数注释数
grep -r "^function\|^local function" src/ --include="*.lua" | wc -l  # 函数定义数
```

---

## 第五章：示例代码

### 5.1 完整模块示例

```lua
--[[
    XiYuanExample.lua - 示例模块 @en Example module

    汐源邮箱 - 潮汐之源，连接无限 @en XiYuan Mailbox

    本模块演示完整的注释规范 @en This module demonstrates complete annotation spec
    - 功能一：示例用途 @en Feature one: example usage
    - 功能二：配置说明 @en Feature two: configuration
--]]

------------------------------------------------------------------------------
-- 模块定义 @en Module Definition
------------------------------------------------------------------------------

--- 示例类 @en Example class
-- @type XiYuanExample
local XiYuanExample = {}
XiYuanExample.__index = XiYuanExample

------------------------------------------------------------------------------
-- 常量定义 @en Constants
------------------------------------------------------------------------------

--- 默认配置 @en Default configuration
-- @field timeout number 超时时间(秒) @en timeout in seconds
-- @field retries number 重试次数 @en number of retries
local DEFAULT_OPTIONS = {
    timeout = 30,
    retries = 3,
}

------------------------------------------------------------------------------
-- 构造函数 @en Constructor
------------------------------------------------------------------------------

--- 创建新实例 @en Create new instance
--- @param options table|nil 配置选项 @en configuration options
--- @return XiYuanExample 新实例 @en new instance
function XiYuanExample.new(options)
    local self = setmetatable({}, XiYuanExample)

    -- 合并配置选项 @en merge configuration options
    self._options = {}
    for k, v in pairs(DEFAULT_OPTIONS) do
        self._options[k] = (options and options[k]) or v
    end

    -- 初始化内部状态 @en initialize internal state
    self._data = {}
    self._initialized = true

    return self
end

------------------------------------------------------------------------------
-- 公开方法 @en Public Methods
------------------------------------------------------------------------------

--- 执行操作 @en Perform operation
--- @param input string 输入数据 @en input data
--- @return string 结果数据 @en result data
--- @raise error 当输入为空时 @en raises error when input is empty
function XiYuanExample:execute(input)
    -- 参数校验 @en parameter validation
    if not input or input == "" then
        error("Input cannot be empty")
    end

    -- 处理数据 @en process data
    local result = self:_process_data(input)

    -- 返回结果 @en return result
    return result
end

------------------------------------------------------------------------------
-- 私有方法 @en Private Methods
------------------------------------------------------------------------------

--- 处理数据（内部方法） @en Process data (internal)
--- @param data string 原始数据 @en raw data
--- @return string 处理后数据 @en processed data
--- @local
function XiYuanExample:_process_data(data)
    -- 1. 清理输入 @en clean input
    data = data:gsub("%s+", "")

    -- 2. 转换格式 @en transform format
    data = data:upper()

    -- 3. 返回结果 @en return result
    return data
end

------------------------------------------------------------------------------
-- 模块导出 @en Module Export
------------------------------------------------------------------------------

return XiYuanExample
```

---

## 第六章：实施计划

### 6.1 当前进度（2026-05-02 第二轮）

| 指标 | 数值 |
|------|------|
| 总函数定义 | 3136 |
| 总 @en 翻译 | **292** |
| 涉及文件 | **72** |
| 当前覆盖率 | **~9.3%** |
| 目标覆盖率 | 100% |

### 6.2 自动化工具

| 工具 | 功能 |
|------|------|
| `common_translations.lua` | 通用函数翻译模板（100+ 函数） |
| `batch_annotate.lua` | 批量添加函数注释模板 |
| `add_english_translations.lua` | 添加英文翻译（@en） |
| `batch_fix_comments.lua` | 批量修复注释格式 |

### 6.3 覆盖率现状

| 模块 | 函数 | 翻译 | 覆盖率 |
|------|------|------|--------|
| core/ | 219 | ~90 | ~41% |
| protocol/ | 265 | ~40 | ~15% |
| service/ | 359 | ~25 | ~7% |
| ui/ | 600 | ~35 | ~6% |
| storage/ | 110 | ~20 | ~18% |
| platform/ | 125 | ~12 | ~10% |
| i18n/ | 62 | ~15 | ~24% |
| crypto/ | 231 | ~25 | ~11% |
| tools/ | 112 | ~15 | ~13% |
| events/ | 62 | ~5 | ~8% |
| plugins/ | 600 | ~5 | ~1% |
| templates/ | 200 | ~5 | ~3% |
| **总计** | **3136** | **~292** | **~9.3%** |

### 6.2 已完成文件

| 文件 | 添加翻译数 | 状态 |
|------|------------|------|
| XiYuanStrings.lua | 37 | ✅ 完成 |
| XiYuanStringsUtils.lua | 1 | ✅ 完成 |
| XiYuanPaths.lua | 15 | ✅ 完成 |
| XiYuanConfig.lua | 7 | ✅ 完成 |
| XiYuanLog.lua | 8 | ✅ 完成 |
| XiYuanError.lua | 4 | ✅ 完成 |
| XiYuanEvent.lua | 5 | ✅ 完成 |
| XiYuanUtils.lua | 4 | ✅ 完成 |
| XiYuanIMAP.lua | 10 | ✅ 完成 |
| XiYuanSMTP.lua | 7 | ✅ 完成 |
| XiYuanPOP3.lua | 4 | ✅ 完成 |
| XiYuanMIME.lua | 1 | ✅ 完成 |
| XiYuanMIMEBuilder.lua | 1 | ✅ 完成 |
| XiYuanBatchOp.lua | 1 | ✅ 完成 |
| XiYuanContact.lua | 3 | ✅ 完成 |
| XiYuanFilter.lua | 1 | ✅ 完成 |
| XiYuanMail.lua | 1 | ✅ 完成 |
| XiYuanNetClient.lua | 1 | ✅ 完成 |
| XiYuanQueue.lua | 5 | ✅ 完成 |
| XiYuanScheduler.lua | 1 | ✅ 完成 |
| XiYuanSearch.lua | 1 | ✅ 完成 |
| XiYuanSync.lua | 4 | ✅ 完成 |
| XiYuanThread.lua | 5 | ✅ 完成 |
| XiYuanNotifyCore.lua | 15 | ✅ 完成 |
| XiYuanTUI.lua | 5 | ✅ 完成 |
| XiYuanDB.lua | 7 | ✅ 完成 |
| XiYuanIndex.lua | 2 | ✅ 完成 |
| XiYuanMaildir.lua | 2 | ✅ 完成 |
| XiYuanPlatform.lua | 7 | ✅ 完成 |
| XiYuanI18n.lua | 6 | ✅ 完成 |
| XiYuanLocale.lua | 5 | ✅ 完成 |
| XiYuanKey.lua | 4 | ✅ 完成 |
| XiYuanKeyManager.lua | 6 | ✅ 完成 |
| XiYuanBase64.lua | 2 | ✅ 完成 |
| XiYuanE2EE.lua | 2 | ✅ 完成 |

**已处理：34 个文件，192 个翻译**

### 6.3 覆盖率现状

| 模块 | 函数 | 翻译 | 覆盖率 |
|------|------|------|--------|
| core/ | 219 | ~80 | ~37% |
| protocol/ | 265 | ~23 | ~9% |
| service/ | 359 | ~21 | ~6% |
| ui/ | 600 | ~20 | ~3% |
| storage/ | 110 | ~11 | ~10% |
| platform/ | 125 | ~7 | ~6% |
| i18n/ | 62 | ~11 | ~18% |
| crypto/ | 231 | ~14 | ~6% |
| tools/ | 112 | ~5 | ~4% |
| **总计** | **3136** | **~192** | **~6%** |

### 6.2 阶段一：制定规范（已完成）

- [x] 制定注释规范文档
- [x] 定义双语音注释格式
- [x] 确定 LDoc 标签标准
- [x] 基线扫描完成

### 6.3 阶段二：优先级排序

| 优先级 | 模块 | 函数数 | 说明 |
|--------|------|--------|------|
| P0 | core/ | ~300 | 核心模块优先 |
| P1 | protocol/ | ~200 | 协议模块 |
| P1 | service/ | ~250 | 服务模块 |
| P2 | ui/ | ~300 | 界面模块 |
| P2 | storage/ | ~200 | 存储模块 |
| P2 | platform/ | ~150 | 平台模块 |
| P3 | plugins/ | ~400 | 插件系统 |
| P3 | templates/ | ~150 | 模板引擎 |
| P3 | 其他 | ~309 | 测试等 |

### 6.4 实施状态

| 阶段 | 模块 | 状态 | 说明 |
|------|------|------|------|
| P0 | core/ | 🔄 进行中 | ~41% 覆盖率 |
| P1 | protocol/ | 🔄 进行中 | ~15% 覆盖率 |
| P1 | service/ | 🔄 进行中 | ~7% 覆盖率 |
| P2 | ui/ | 🔄 进行中 | ~6% 覆盖率 |
| P2 | storage/ | 🔄 进行中 | ~18% 覆盖率 |
| P2 | platform/ | 🔄 进行中 | ~10% 覆盖率 |
| P3 | i18n/ | 🔄 进行中 | ~24% 覆盖率 |
| P3 | crypto/ | 🔄 进行中 | ~11% 覆盖率 |
| P3 | plugins/ | ⏳ 待处理 | ~1% 覆盖率 |
| P3 | templates/ | ⏳ 待处理 | ~3% 覆盖率 |

### 6.5 后续计划

由于项目规模较大（3136 函数），100% 覆盖率需要分阶段完成：

1. **已创建自动化工具**：通用翻译模板 + 批量处理脚本
2. **建议后续执行**：继续处理剩余文件的函数翻译
3. **CI 集成建议**：创建 pre-commit hook 自动检查覆盖率

### 6.6 验证覆盖

- [x] 开发注释覆盖率检查脚本
- [x] 运行覆盖率检查
- [x] 当前覆盖率 ~9.3%
- [ ] 继续补充翻译
- [x] 更新 AGENTS.md 验收标准

---

## 附录：常见问题

### Q1: 如何处理第三方库代码？
**A**: 不注释，保留原样。

### Q2: 自动生成的代码需要注释吗？
**A**: 需要简要注释说明用途，标注 `@generated`。

### Q3: 简单getter/setter需要详细注释吗？
**A**: 简要注释即可，格式：`--- 获取属性值 @en Get property value`。

### Q4: 注释与代码不一致怎么办？
**A**: 以代码为准，更新注释。任何时候不得有误导性注释。

### Q5: 私有函数是否需要详细注释？
**A**: 是，100% 覆盖率目标包括所有函数。私有函数至少需要单行描述注释。

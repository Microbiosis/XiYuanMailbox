--[[
XiYuanCoverage - 代码覆盖率工具

汐源邮箱 - 潮汐之源，连接无限

提供代码覆盖率分析、报告生成等功能。
]]

local XiYuanCoverage = {}
XiYuanCoverage.__index = XiYuanCoverage
XiYuanCoverage.__name = "XiYuanCoverage"

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- 覆盖率级别
XiYuanCoverage.LEVEL = {
    STATEMENT = 1,    -- 语句覆盖率
    BRANCH = 2,       -- 分支覆盖率
    FUNCTION = 3,     -- 函数覆盖率
    LINE = 4,         -- 行覆盖率
}

--- 输出格式
XiYuanCoverage.FORMAT = {
    TEXT = "text",
    HTML = "html",
    JSON = "json",
    LCOV = "lcov",
    COBERTURA = "cobertura",
}

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------ @en Create new instance

--- 创建覆盖率工具实例 @en Create new instance
---@param config table 配置 @en Create new instance
---@return XiYuanCoverage @en Create new instance
--- 初始化覆盖率 @en Initialize coverage
--- 创建覆盖率工具 @en Create coverage tool
-- @tparam[opt] table config 配置 @en Configuration
-- @treturn XiYuanCoverage 覆盖率工具 @en Coverage tool
function XiYuanCoverage.new(config)
    local self = setmetatable({}, XiYuanCoverage)

    self._config = {
        level = config.level or XiYuanCoverage.LEVEL.STATEMENT,
        output = config.output or "coverage",
        format = config.format or XiYuanCoverage.FORMAT.TEXT,
        threshold = config.threshold or 0,  -- 最小覆盖率要求
        include = config.include or {"src/"},
        exclude = config.exclude or {"vendor/", "tests/"},
        verbose = config.verbose or false,
    }

    -- 覆盖率数据
    self._data = {
        files = {},
        executed_lines = {},
        total_lines = 0,
        covered_lines = 0,
        executed_branches = {},
        total_branches = 0,
        covered_branches = 0,
        functions = {},
    }

    -- 源文件缓存
    self._source_cache = {}

    -- 钩子函数
    self._hooks = {
        on_file_load = config.on_file_load or function() end,
        on_line_execute = config.on_line_execute or function() end,
        on_threshold_fail = config.on_threshold_fail or function() end,
    }

    return self
end

------------------------------------------------------------------------------ @en Start
-- 覆盖率跟踪 @en Start
------------------------------------------------------------------------------ @en Start

--- 开始跟踪 @en Start
--- 开始覆盖 @en Start coverage
--- 启动覆盖率追踪 @en Start coverage tracking
function XiYuanCoverage:start()
    -- 安装调试钩子
    self._old_hook = debug.gethook()

    debug.sethook(self:_create_hook(), "l", 1)
end

--- 停止跟踪 @en Stop
--- 停止覆盖 @en Stop coverage
--- 停止覆盖率追踪 @en Stop coverage tracking
function XiYuanCoverage:stop()
    debug.sethook()
    if self._old_hook then
        debug.sethook(self._old_hook)
    end
end

--- 创建钩子函数
--- 创建钩子 @en Create hook
--- 创建调试钩子 @en Create debug hook
function XiYuanCoverage:_create_hook()
    local self_ref = self
    return function(event, line)
        local info = debug.getinfo(2, "Sl")
        if info and info.source and info.source:sub(1, 1) == "@" then
            local file = info.source:sub(2)
            if self_ref:_should_track(file) then
                self_ref:_record_execution(file, line)
            end
        end
    end
end

--- 检查是否应该跟踪
--- 检查是否跟踪 @en Check if should track
--- 检查是否应追踪 @en Check if should track file
-- @tparam string file 文件路径 @en File path
-- @treturn boolean 是否追踪 @en Should track
function XiYuanCoverage:_should_track(file)
    -- 检查排除列表
    for _, pattern in ipairs(self._config.exclude) do
        if file:match(pattern) then
            return false
        end
    end

    -- 检查包含列表
    if #self._config.include > 0 then
        for _, pattern in ipairs(self._config.include) do
            if file:match(pattern) then
                return true
            end
        end
        return false
    end

    return true
end

--- 记录执行
--- 记录执行 @en Record execution
--- 记录执行 @en Record line execution
-- @tparam string file 文件路径 @en File path
-- @tparam number line 行号 @en Line number
function XiYuanCoverage:_record_execution(file, line)
    if not self._data.executed_lines[file] then
        self._data.executed_lines[file] = {}
    end

    self._data.executed_lines[file][line] = true
    self._hooks.on_line_execute(file, line)
end

------------------------------------------------------------------------------
-- 文件分析
------------------------------------------------------------------------------

--- 分析源文件
---@param file string 文件路径
---@return table 分析结果
--- 分析文件 @en Analyze file
--- 分析文件 @en Analyze file coverage
-- @tparam string file 文件路径 @en File path
-- @treturn table 分析结果 @en Analysis result
function XiYuanCoverage:analyze_file(file)
    local content = self:_read_file(file)
    if not content then
        return nil
    end

    local lines = {}
    local total_lines = 0
    local executable_lines = {}
    local functions = {}

    for line in content:gmatch("[^\r\n]+") do
        total_lines = total_lines + 1
        lines[total_lines] = line

        -- 检测可执行行
        local trimmed = line:match("^%s*(.*)")
        if trimmed ~= "" and not trimmed:match("^%-%-") then
            executable_lines[total_lines] = true
        end

        -- 检测函数定义
        local func_match = line:match("^%s*function%s+([%w%.%:]+)")
        if func_match then
            table.insert(functions, {
                name = func_match,
                line = total_lines,
            })
        end
    end

    self._data.total_lines = self._data.total_lines + total_lines

    local result = {
        file = file,
        total_lines = total_lines,
        executable_lines = executable_lines,
        functions = functions,
        content = lines,
    }

    self._data.files[file] = result

    return result
end

--- 读取文件
--- 读取文件 @en Read file
--- 读取文件 @en Read file content
-- @tparam string file 文件路径 @en File path
-- @treturn table 文件内容 @en File content
function XiYuanCoverage:_read_file(file)
    if self._source_cache[file] then
        return self._source_cache[file]
    end

    local handle = io.open(file, "r")
    if not handle then
        return nil
    end

    local content = handle:read("*all")
    handle:close()

    self._source_cache[file] = content
    return content
end

--- 分析所有跟踪的文件
--- 分析全部 @en Analyze all files
--- 分析所有文件 @en Analyze all files
function XiYuanCoverage:analyze_all()
    for file, _ in pairs(self._data.executed_lines) do
        if not self._data.files[file] then
            self:analyze_file(file)
        end
    end
end

------------------------------------------------------------------------------
-- 覆盖率计算
------------------------------------------------------------------------------

--- 计算覆盖率
---@return table 覆盖率统计
--- 计算覆盖率 @en Calculate coverage
--- 计算覆盖率 @en Calculate coverage statistics
-- @treturn table 覆盖率统计 @en Coverage statistics
function XiYuanCoverage:calculate()
    self:analyze_all()

    local stats = {
        lines = {total = 0, covered = 0, percent = 0},
        statements = {total = 0, covered = 0, percent = 0},
        branches = {total = 0, covered = 0, percent = 0},
        functions = {total = 0, covered = 0, percent = 0},
    }

    for file, file_data in pairs(self._data.files) do
        local executed = self._data.executed_lines[file] or {}

        -- 行覆盖率
        local covered_lines = 0
        for line in pairs(executed) do
            if file_data.content[line] then
                covered_lines = covered_lines + 1
            end
        end

        stats.lines.total = stats.lines.total + file_data.total_lines
        stats.lines.covered = stats.lines.covered + covered_lines

        -- 语句覆盖率
        local executable_count = 0
        for _ in pairs(file_data.executable_lines) do
            executable_count = executable_count + 1
        end

        local covered_statements = 0
        for line in pairs(file_data.executable_lines) do
            if executed[line] then
                covered_statements = covered_statements + 1
            end
        end

        stats.statements.total = stats.statements.total + executable_count
        stats.statements.covered = stats.statements.covered + covered_statements

        -- 函数覆盖率
        local func_count = #file_data.functions
        local covered_funcs = 0

        for _, func in ipairs(file_data.functions) do
            if executed[func.line] then
                covered_funcs = covered_funcs + 1
            end
        end

        stats.functions.total = stats.functions.total + func_count
        stats.functions.covered = stats.functions.covered + covered_funcs
    end

    -- 计算百分比
    if stats.lines.total > 0 then
        stats.lines.percent = (stats.lines.covered / stats.lines.total) * 100
    end
    if stats.statements.total > 0 then
        stats.statements.percent = (stats.statements.covered / stats.statements.total) * 100
    end
    if stats.functions.total > 0 then
        stats.functions.percent = (stats.functions.covered / stats.functions.total) * 100
    end

    self._stats = stats
    return stats
end

--- 检查覆盖率是否满足阈值
---@return boolean 是否满足
--- 检查覆盖率阈值 @en Check coverage threshold
-- @treturn boolean 是否满足阈值 @en Meets threshold
function XiYuanCoverage:check_threshold()
    if not self._stats then
        self:calculate()
    end

    local percent = self._stats.statements.percent
    if percent < self._config.threshold then
        self._hooks.on_threshold_fail(percent, self._config.threshold)
        return false
    end

    return true
end

------------------------------------------------------------------------------
-- 报告生成
------------------------------------------------------------------------------

--- 生成报告
---@param format string 报告格式
---@return string 报告内容
--- 生成报告 @en Generate coverage report
-- @tparam[opt] string format 报告格式 @en Report format
-- @treturn string 报告内容 @en Report content
function XiYuanCoverage:report(format)
    format = format or self._config.format

    if not self._stats then
        self:calculate()
    end

    if format == XiYuanCoverage.FORMAT.TEXT then
        return self:_report_text()
    elseif format == XiYuanCoverage.FORMAT.HTML then
        return self:_report_html()
    elseif format == XiYuanCoverage.FORMAT.JSON then
        return self:_report_json()
    elseif format == XiYuanCoverage.FORMAT.LCOV then
        return self:_report_lcov()
    elseif format == XiYuanCoverage.FORMAT.COBERTURA then
        return self:_report_cobertura()
    else
        return self:_report_text()
    end
end

--- 生成文本报告
--- 生成文本报告 @en Generate text report
-- @treturn string 文本报告 @en Text report
function XiYuanCoverage:_report_text()
    local lines = {
        "======================================",
        "Code Coverage Report",
        "======================================",
        "",
        string.format("Statements: %.1f%% (%d/%d)",
            self._stats.statements.percent,
            self._stats.statements.covered,
            self._stats.statements.total),
        string.format("Lines:      %.1f%% (%d/%d)",
            self._stats.lines.percent,
            self._stats.lines.covered,
            self._stats.lines.total),
        string.format("Functions:  %.1f%% (%d/%d)",
            self._stats.functions.percent,
            self._stats.functions.covered,
            self._stats.functions.total),
        "",
        "File Details:",
        "",
    }

    for file, file_data in pairs(self._data.files) do
        local executed = self._data.executed_lines[file] or {}
        local covered = 0

        for line in pairs(file_data.executable_lines) do
            if executed[line] then
                covered = covered + 1
            end
        end

        local total = 0
        for _ in pairs(file_data.executable_lines) do
            total = total + 1
        end

        local percent = total > 0 and (covered / total * 100) or 0

        table.insert(lines, string.format("  %s: %.1f%%", file, percent))

        -- 显示未覆盖的行
        if self._config.verbose and covered < total then
            for line in pairs(file_data.executable_lines) do
                if not executed[line] then
                    table.insert(lines, string.format("    -> Line %d: %s", line, file_data.content[line] or ""))
                end
            end
        end
    end

    table.insert(lines, "")
    table.insert(lines, "======================================")

    return table.concat(lines, "\n")
end

--- 生成 HTML 报告
--- 生成 HTML 报告 @en Generate HTML report
-- @treturn string HTML 报告 @en HTML report
function XiYuanCoverage:_report_html()
    local html = {
        [[<!DOCTYPE html>]],
        [[<html>]],
        [[<head>]],
        [[<meta charset="utf-8">]],
        [[<title>Coverage Report</title>]],
        [[<style>]],
        [[body { font-family: Arial, sans-serif; margin: 20px; }]],
        [[.summary { background: #f5f5f5; padding: 15px; margin: 20px 0; }]],
        [[.stat { display: inline-block; margin: 10px 20px; }]],
        [[.stat-value { font-size: 24px; font-weight: bold; }]],
        [[.stat-label { color: #666; }]],
        [[.covered { color: green; }]],
        [[.uncovered { color: red; }]],
        [[table { border-collapse: collapse; width: 100%; }]],
        [[th, td { border: 1px solid #ddd; padding: 8px; text-align: left; }]],
        [[th { background: #f5f5f5; }]],
        [[.percent { text-align: right; }]],
        [[</style>]],
        [[</head>]],
        [[<body>]],
        [[<h1>XiYuan Mailbox Coverage Report</h1>]],
    }

    -- 摘要
    table.insert(html, '<div class="summary">')
    table.insert(html, string.format('<div class="stat"><span class="stat-value covered">%.1f%%</span><br><span class="stat-label">Statements</span></div>',
        self._stats.statements.percent))
    table.insert(html, string.format('<div class="stat"><span class="stat-value covered">%.1f%%</span><br><span class="stat-label">Lines</span></div>',
        self._stats.lines.percent))
    table.insert(html, string.format('<div class="stat"><span class="stat-value covered">%.1f%%</span><br><span class="stat-label">Functions</span></div>',
        self._stats.functions.percent))
    table.insert(html, '</div>')

    -- 文件列表
    table.insert(html, '<table>')
    table.insert(html, '<tr><th>File</th><th>Statements</th><th>Covered</th><th class="percent">Coverage</th></tr>')

    for file, file_data in pairs(self._data.files) do
        local executed = self._data.executed_lines[file] or {}
        local covered = 0

        for line in pairs(file_data.executable_lines) do
            if executed[line] then
                covered = covered + 1
            end
        end

        local total = 0
        for _ in pairs(file_data.executable_lines) do
            total = total + 1
        end

        local percent = total > 0 and (covered / total * 100) or 0
        local color_class = percent >= 80 and "covered" or "uncovered"

        table.insert(html, string.format(
            '<tr><td>%s</td><td>%d</td><td>%d</td><td class="percent %s">%.1f%%</td></tr>',
            file, total, covered, color_class, percent))
    end

    table.insert(html, '</table>')
    table.insert(html, '</body></html>')

    return table.concat(html, "\n")
end

--- 生成 JSON 报告
--- 生成 JSON 报告 @en Generate JSON report
-- @treturn string JSON 报告 @en JSON report
function XiYuanCoverage:_report_json()
    local data = {
        timestamp = os.time(),
        stats = self._stats,
        files = {},
    }

    for file, file_data in pairs(self._data.files) do
        local executed = self._data.executed_lines[file] or {}
        local covered = 0

        for line in pairs(file_data.executable_lines) do
            if executed[line] then
                covered = covered + 1
            end
        end

        local total = 0
        for _ in pairs(file_data.executable_lines) do
            total = total + 1
        end

        data.files[file] = {
            total_lines = file_data.total_lines,
            executable_lines = total,
            covered_lines = covered,
            coverage = total > 0 and (covered / total * 100) or 0,
        }
    end

    return self:_json_encode(data)
end

--- JSON 编码
--- JSON 编码 @en JSON encode value
-- @tparam mixed value 值 @en Value
-- @treturn string JSON 字符串 @en JSON string
function XiYuanCoverage:_json_encode(value)
    if type(value) == "nil" then
        return "null"
    elseif type(value) == "boolean" then
        return tostring(value)
    elseif type(value) == "number" then
        return tostring(value)
    elseif type(value) == "string" then
        return string.format("%q", value)
    elseif type(value) == "table" then
        local parts = {}
        local is_array = #value > 0

        if is_array then
            for _, v in ipairs(value) do
                table.insert(parts, self:_json_encode(v))
            end
            return "[" .. table.concat(parts, ",") .. "]"
        else
            for k, v in pairs(value) do
                if type(k) == "string" then
                    table.insert(parts, string.format("%q:%s", k, self:_json_encode(v)))
                end
            end
            return "{" .. table.concat(parts, ",") .. "}"
        end
    else
        return "null"
    end
end

--- 生成 LCOV 报告
--- 生成 LCOV 报告 @en Generate LCOV report
-- @treturn string LCOV 报告 @en LCOV report
function XiYuanCoverage:_report_lcov()
    local lines = {"TN:", string.format("SF:%s", "total")}

    for file, file_data in pairs(self._data.files) do
        table.insert(lines, string.format("SF:%s", file))

        local executed = self._data.executed_lines[file] or {}

        for line in pairs(executed) do
            table.insert(lines, string.format("DA:%d,1", line))
        end

        table.insert(lines, "end_of_record")
    end

    return table.concat(lines, "\n")
end

--- 生成 Cobertura XML 报告
--- 生成 Cobertura 报告 @en Generate Cobertura report
-- @treturn string Cobertura 报告 @en Cobertura report
function XiYuanCoverage:_report_cobertura()
    local lines = {
        [[<?xml version="1.0" encoding="UTF-8"?>]],
        string.format('<coverage line-rate="%.2f" lines-covered="%d" lines-valid="%d" branch-rate="1.0" branches-covered="0" branches-valid="0" complexity="0" version="1.0" timestamp="%d">',
            self._stats.statements.percent / 100,
            self._stats.statements.covered,
            self._stats.statements.total,
            os.time()),
        [[<packages>]],
        [[<package name="" line-rate="]] .. string.format("%.2f", self._stats.statements.percent / 100) .. [[" branch-rate="1.0">]],
        [[<classes>]],
    }

    for file, file_data in pairs(self._data.files) do
        local executed = self._data.executed_lines[file] or {}
        local covered = 0

        for line in pairs(file_data.executable_lines) do
            if executed[line] then
                covered = covered + 1
            end
        end

        local total = 0
        for _ in pairs(file_data.executable_lines) do
            total = total + 1
        end

        local class_name = file:match("([^/]+)%.lua$") or file

        table.insert(lines, string.format([[<class name="%s" filename="%s" line-rate="%.2f" branch-rate="1.0">]],
            class_name, file, total > 0 and (covered / total) or 0))
        table.insert(lines, [[<lines>]])

        for line in pairs(file_data.executable_lines) do
            local hit = executed[line] and "1" or "0"
            table.insert(lines, string.format('<line number="%d" hits="%s"/>', line, hit))
        end

        table.insert(lines, [[</lines>]])
        table.insert(lines, [[</class>]])
    end

    table.insert(lines, [[</classes>]])
    table.insert(lines, [[</package>]])
    table.insert(lines, [[</packages>]])
    table.insert(lines, [[</coverage>]])

    return table.concat(lines, "\n")
end

--- 保存报告到文件 @en Save
---@param file string 文件路径 @en Save
---@param format string 报告格式 @en Save
--- 保存报告 @en Save report to file
-- @tparam string file 文件路径 @en File path
-- @tparam[opt] string format 报告格式 @en Report format
function XiYuanCoverage:save(file, format)
    local content = self:report(format)

    local handle = io.open(file, "w")
    if handle then
        handle:write(content)
        handle:close()
        return true
    end

    return false
end

------------------------------------------------------------------------------ @en Reset
-- 辅助方法 @en Reset
------------------------------------------------------------------------------ @en Reset

--- 重置覆盖率数据 @en Reset
--- 重置覆盖率数据 @en Reset coverage data
function XiYuanCoverage:reset()
    self._data = {
        files = {},
        executed_lines = {},
        total_lines = 0,
        covered_lines = 0,
        executed_branches = {},
        total_branches = 0,
        covered_branches = 0,
        functions = {},
    }
    self._stats = nil
    self._source_cache = {}
end

--- 获取统计数据
---@return table 统计信息
--- 获取统计信息 @en Get coverage statistics
-- @treturn table 统计信息 @en Statistics
function XiYuanCoverage:get_stats()
    if not self._stats then
        self:calculate()
    end
    return self._stats
end

--- 获取未覆盖的行
---@param file string 文件路径
---@return number[] 未覆盖行号列表
--- 获取未覆盖行 @en Get uncovered lines
-- @tparam string file 文件路径 @en File path
-- @treturn table 未覆盖行列表 @en Uncovered lines
function XiYuanCoverage:get_uncovered_lines(file)
    local file_data = self._data.files[file]
    if not file_data then
        return {}
    end

    local executed = self._data.executed_lines[file] or {}
    local uncovered = {}

    for line in pairs(file_data.executable_lines) do
        if not executed[line] then
            table.insert(uncovered, line)
        end
    end

    table.sort(uncovered)
    return uncovered
end

return XiYuanCoverage

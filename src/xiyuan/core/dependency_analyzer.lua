--[[
    Dependency Analyzer - Module Dependency Analysis Tool
    依赖分析器 - 模块依赖分析工具
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符

    Analyzes module dependencies, detects circular dependencies,
    and generates dependency graphs.
    分析模块依赖，检测循环依赖，并生成依赖图。

    Usage:
    ```lua
    local analyzer = require("xiyuan.core.dependency_analyzer")

    -- Analyze a directory
    analyzer:scan("./src")

    -- Find circular dependencies
    local cycles = analyzer:find_cycles()

    -- Generate dependency graph
    local graph = analyzer:generate_graph()

    -- Generate DOT format for GraphViz
    local dot = analyzer:to_dot()
    ```

    @version 1.0.0
    @date 2025-01-27
]]
-- ============================================================================
-- Module Definition
-- ============================================================================
local DependencyAnalyzer = {}
DependencyAnalyzer.__index = DependencyAnalyzer
-- ============================================================================
-- Constants
-- ============================================================================
local PATTERN_REQUIRE = 'require%s*[%(%s]*["\']([^"\']+)["\']'
-- ============================================================================
-- Module State
-- ============================================================================
-- Module cache / 模块缓存
local _modules = {}
-- Dependency graph / 依赖图
local _graph = {}
-- ============================================================================
-- Private Functions
-- ============================================================================
--- Extract module name from path / 从路径提取模块名
--- @param path string File path / 文件路径
--- @return string|nil module_name Module name / 模块名
local function _path_to_module(path)
    -- Convert path/to/module.lua -> path.to.module
    local module = path:gsub("[\\/]", "."):gsub("^%.", "")
    module = module:gsub("%.lua$", "")
    return module
end
--- Normalize module name / 规范化模块名
--- @param name string Module name / 模块名
--- @return string normalized Normalized name / 规范化名称
local function _normalize_module(name)
    -- Remove leading dots
    name = name:gsub("^%.+", "")
    -- Standardize separators
    name = name:gsub("[\\/]", ".")
    -- Remove .lua extension
    name = name:gsub("%.lua$", "")
    return name
end
--- Extract requires from content / 从内容提取require语句
--- @param content string File content / 文件内容
--- @return table requires List of required modules / 依赖模块列表
local function _extract_requires(content)
    local requires = {}

    for match in content:gmatch(PATTERN_REQUIRE) do
        table.insert(requires, _normalize_module(match))
    end

    return requires
end
--- DFS for cycle detection / 深度优先搜索检测环
--- @param graph table Dependency graph / 依赖图
--- @param node string Current node / 当前节点
--- @param visited table Visited nodes / 已访问节点
--- @param rec_stack table Recursion stack / 递归栈
--- @param path table Current path / 当前路径
--- @return table|nil cycle Cycle found / 发现的环
local function _dfs_detect_cycle(graph, node, visited, rec_stack, path)
    visited[node] = true
    rec_stack[node] = true
    table.insert(path, node)

    local deps = graph[node] or {}
    for _, dep in ipairs(deps) do
        if not visited[dep] then
            local cycle = _dfs_detect_cycle(graph, dep, visited, rec_stack, path)
            if cycle then
                return cycle
            end
        elseif rec_stack[dep] then
            -- Found cycle
            local cycle_start = 0
            for i, n in ipairs(path) do
                if n == dep then
                    cycle_start = i
                    break
                end
            end
            local cycle = {}
            for i = cycle_start, #path do
                table.insert(cycle, path[i])
            end
            table.insert(cycle, dep) -- Close the cycle
            return cycle
        end
    end

    table.remove(path)
    rec_stack[node] = false
    return nil
end
-- ============================================================================
-- Public API
-- ============================================================================
--- Create a new analyzer instance / 创建新的分析器实例
--- @return DependencyAnalyzer analyzer Analyzer instance / 分析器实例
function DependencyAnalyzer.new()
    local self = setmetatable({}, DependencyAnalyzer)
    _modules = {}
    _graph = {}
    return self
end
--- Scan directory for modules / 扫描目录中的模块
--- @param dir string Directory path / 目录路径
--- @param base_path string|nil Base path for module names / 模块名的基础路径
--- @return table modules List of found modules / 找到的模块列表
function DependencyAnalyzer.scan(dir, base_path)
    dir = dir or "./src"
    base_path = base_path or dir

    local modules = {}
    local handle = io.popen(string.format(
        'find "%s" -name "*.lua" -type f 2>/dev/null', dir))

    if handle then
        for line in handle:lines() do
            local file_path = line:gsub("^%./", "")

            -- Calculate module name relative to base_path
            local module_name = file_path
            if base_path and file_path:find(base_path, 1, true) == 1 then
                module_name = file_path:sub(#base_path + 2)
            end
            module_name = _path_to_module(module_name)

            -- Read file content
            local f = io.open(file_path, "r")
            if f then
                local content = f:read("*a")
                f:close()

                local requires = _extract_requires(content)

                modules[module_name] = {
                    path = file_path,
                    requires = requires,
                    required_by = {},
                }
            end
        end
        handle:close()
    end

    -- Build reverse dependencies (required_by)
    for name, module in pairs(modules) do
        for _, req in ipairs(module.requires) do
            if modules[req] then
                table.insert(modules[req].required_by, name)
            end
        end
    end

    _modules = modules
    return modules
end
--- Add a single module manually / 手动添加单个模块
--- @param name string Module name / 模块名
--- @param path string File path / 文件路径
--- @param requires table List of dependencies / 依赖列表
function DependencyAnalyzer.add_module(name, path, requires)
    _modules[name] = {
        path = path,
        requires = requires or {},
        required_by = {},
    }
end
--- Build dependency graph / 构建依赖图
--- @return table graph Dependency graph / 依赖图
function DependencyAnalyzer.build_graph()
    _graph = {}

    for name, module in pairs(_modules) do
        _graph[name] = {}
        for _, req in ipairs(module.requires) do
            -- Only include external dependencies
            if _modules[req] then
                table.insert(_graph[name], req)
            end
        end
    end

    return _graph
end
--- Find all circular dependencies / 查找所有循环依赖
--- @return table cycles List of cycles / 环列表
function DependencyAnalyzer:find_cycles()
    self:build_graph()

    local visited = {}
    local rec_stack = {}
    local cycles = {}

    for node, _ in pairs(_graph) do
        if not visited[node] then
            local path = {}
            local cycle = _dfs_detect_cycle(_graph, node, visited, rec_stack, path)
            if cycle then
                table.insert(cycles, cycle)
            end
        end
    end

    return cycles
end
--- Generate simple dependency graph / 生成简单依赖图
--- @return table graph Dependency graph / 依赖图
function DependencyAnalyzer.generate_graph()
    return _graph
end
--- Get module info / 获取模块信息
--- @param name string Module name / 模块名
--- @return table|nil info Module info / 模块信息
function DependencyAnalyzer.get_module(name)
    return _modules[name]
end
--- Get all modules / 获取所有模块
--- @return table modules All modules / 所有模块
function DependencyAnalyzer.get_all_modules()
    return _modules
end
--- Find modules with high coupling / 查找高度耦合的模块
--- @param threshold number|nil Dependency threshold / 依赖阈值
--- @return table coupled List of coupled modules / 耦合模块列表
function DependencyAnalyzer.find_coupled_modules(threshold)
    threshold = threshold or 5
    local coupled = {}

    for name, module in pairs(_modules) do
        local dep_count = #module.requires + #module.required_by
        if dep_count >= threshold then
            table.insert(coupled, {
                name = name,
                dependencies = #module.requires,
                dependents = #module.required_by,
                total = dep_count,
            })
        end
    end

    -- Sort by total coupling
    table.sort(coupled, function(a, b)
        return a.total > b.total
    end)

    return coupled
end
--- Generate DOT format for GraphViz / 生成GraphViz的DOT格式
--- @param highlight_cycles boolean|nil Highlight circular dependencies / 高亮循环依赖
--- @return string dot DOT format string / DOT格式字符串
function DependencyAnalyzer:to_dot(highlight_cycles)
    local cycles = highlight_cycles and self:find_cycles() or {}
    local cycle_nodes = {}

    for _, cycle in ipairs(cycles) do
        for _, node in ipairs(cycle) do
            cycle_nodes[node] = true
        end
    end

    local lines = {"digraph modules {"}
    table.insert(lines, '    rankdir=LR;')
    table.insert(lines, '    node [shape=box];')

    -- Add nodes
    for name, _ in pairs(_modules) do
        local attrs = {'"' .. name .. '"'}
        if cycle_nodes[name] then
            table.insert(attrs, '[color=red]')
        end
        table.insert(lines, "    " .. table.concat(attrs, " "))
    end

    -- Add edges
    for name, deps in pairs(_graph) do
        for _, dep in ipairs(deps) do
            if cycle_nodes[name] or cycle_nodes[dep] then
                table.insert(lines,
                    string.format('    "%s" -> "%s" [color=red];', name, dep))
            else
                table.insert(lines,
                    string.format('    "%s" -> "%s";', name, dep))
            end
        end
    end

    table.insert(lines, "}")
    return table.concat(lines, "\n")
end
--- Generate ASCII dependency tree / 生成ASCII依赖树
--- @param root string|nil Root module / 根模块
--- @param max_depth number|nil Maximum depth / 最大深度
--- @return string tree ASCII tree / ASCII树
function DependencyAnalyzer.to_ascii_tree(root, max_depth)
    max_depth = max_depth or 10
    root = root or next(_modules)

    local lines = {}

    local function print_tree(module_name, prefix, depth)
        if depth > max_depth then
            return
        end

        local module = _modules[module_name]
        if not module then
            return
        end

        local deps = module.requires
        for i, dep in ipairs(deps) do
            local is_last = (i == #deps)
            local connector = is_last and "`--" or "|--"
            table.insert(lines, prefix .. connector .. " " .. dep)

            if not is_last then
                print_tree(dep, prefix .. "|   ", depth + 1)
            else
                print_tree(dep, prefix .. "    ", depth + 1)
            end
        end
    end

    table.insert(lines, root)
    print_tree(root, "    ", 0)

    return table.concat(lines, "\n")
end
--- Export analysis report / 导出分析报告
--- @return table report Analysis report / 分析报告
function DependencyAnalyzer:export_report()
    local cycles = self:find_cycles()
    local coupled = self:find_coupled_modules()

    local module_count = 0
    local total_deps = 0
    for _, m in pairs(_modules) do
        module_count = module_count + 1
        total_deps = total_deps + #m.requires
    end

    return {
        modules = module_count,
        total_dependencies = total_deps,
        circular_dependencies = #cycles,
        cycles = cycles,
        highly_coupled = coupled,
        graph = _graph,
    }
end
-- ============================================================================
-- Module Export
-- ============================================================================
return DependencyAnalyzer.new()

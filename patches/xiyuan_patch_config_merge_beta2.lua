--- 补丁: B-001 配置热重载嵌套表修复
--- 文件: src/core/xiyuan_config/merger.lua
--- 修复: 深度合并策略

local M = {}

--- 深度合并两个表
-- @param base table 基础表
-- @param override table 覆盖表
-- @param opts table 选项 { preserve_keys, deep }
-- @return table 合并后的新表
function M.merge(base, override, opts)
    opts = opts or {}
    opts.preserve_keys = opts.preserve_keys ~= false
    opts.deep = opts.deep ~= false

    local result = {}

    -- 复制基础表
    for k, v in pairs(base) do
        if type(v) == "table" and opts.deep then
            result[k] = M.merge(v, {}, opts)
        else
            result[k] = v
        end
    end

    -- 应用覆盖表
    for k, v in pairs(override) do
        if type(v) == "table" and opts.deep and type(result[k]) == "table" then
            -- 递归合并嵌套表
            result[k] = M.merge(result[k], v, opts)
        else
            result[k] = v
        end
    end

    return result
end

--- 深度合并多个表
-- @param ... table 要合并的表
-- @return table 合并后的表
function M.merge_all(...)
    local tables = {...}
    if #tables == 0 then
        return {}
    elseif #tables == 1 then
        return tables[1]
    end

    local result = tables[1]
    for i = 2, #tables do
        result = M.merge(result, tables[i])
    end
    return result
end

--- 获取嵌套值
-- @param t table 表
-- @param key string 点分隔的路径，如 "ui.theme.dark"
-- @param default any 默认值
-- @return any 值或默认值
function M.get_nested(t, key, default)
    if type(key) ~= "string" then
        return default
    end

    local parts = {}
    for part in key:gmatch("[^%.]+") do
        table.insert(parts, part)
    end

    local current = t
    for _, part in ipairs(parts) do
        if type(current) ~= "table" then
            return default
        end
        current = current[part]
        if current == nil then
            return default
        end
    end

    return current
end

--- 设置嵌套值
-- @param t table 表
-- @param key string 点分隔的路径
-- @param value any 要设置的值
function M.set_nested(t, key, value)
    if type(key) ~= "string" then
        return
    end

    local parts = {}
    for part in key:gmatch("[^%.]+") do
        table.insert(parts, part)
    end

    local current = t
    for i = 1, #parts - 1 do
        local part = parts[i]
        if type(current[part]) ~= "table" then
            current[part] = {}
        end
        current = current[part]
    end

    current[parts[#parts]] = value
end

--- 删除嵌套值
-- @param t table 表
-- @param key string 点分隔的路径
-- @return boolean 是否删除成功
function M.delete_nested(t, key)
    if type(key) ~= "string" then
        return false
    end

    local parts = {}
    for part in key:gmatch("[^%.]+") do
        table.insert(parts, part)
    end

    local current = t
    for i = 1, #parts - 1 do
        local part = parts[i]
        if type(current[part]) ~= "table" then
            return false
        end
        current = current[part]
    end

    if current[parts[#parts]] ~= nil then
        current[parts[#parts]] = nil
        return true
    end

    return false
end

--- 创建配置回滚器
-- @param config table 初始配置
-- @param max_history number 最大历史记录数
-- @return table 回滚器
function M.rollback_manager(config, max_history)
    max_history = max_history or 50
    local history = {}
    local history_index = 0

    -- 记录初始状态
    table.insert(history, M.merge(config, {}, { deep = true }))
    history_index = 1

    local manager = {}

    --- 记录当前状态
    function manager:push()
        table.insert(history, M.merge(config, {}, { deep = true }))
        if #history > max_history then
            table.remove(history, 1)
        end
        history_index = #history
    end

    --- 回滚到上一版本
    function manager:undo()
        if history_index > 1 then
            history_index = history_index - 1
            return M.merge(history[history_index], {}, { deep = true })
        end
        return nil
    end

    --- 重做到下一版本
    function manager:redo()
        if history_index < #history then
            history_index = history_index + 1
            return M.merge(history[history_index], {}, { deep = true })
        end
        return nil
    end

    --- 获取历史状态数量
    function manager:history_size()
        return #history
    end

    --- 获取当前历史位置
    function manager:history_index()
        return history_index
    end

    --- 是否可回滚
    function manager:can_undo()
        return history_index > 1
    end

    --- 是否可重做
    function manager:can_redo()
        return history_index < #history
    end

    return manager
end

return M

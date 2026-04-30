--[[
  xiyuan_config/merger.lua - 配置深度合并

  提供配置的深度合并、嵌套操作和回滚支持
]]

local xiyuan_config_merger = {
    version = "2.0.0",
}

-- 深度合并两个表
-- @param base table 基础表
-- @param override table 覆盖表
-- @param opts table 选项 { preserve_keys, deep }
-- @return table 合并后的新表
function xiyuan_config_merger.merge(base, override, opts)
    opts = opts or {}
    opts.preserve_keys = opts.preserve_keys ~= false
    opts.deep = opts.deep ~= false

    local result = {}

    -- 复制基础表
    for k, v in pairs(base) do
        if type(v) == "table" and opts.deep then
            result[k] = xiyuan_config_merger.merge(v, {}, opts)
        else
            result[k] = v
        end
    end

    -- 应用覆盖表
    for k, v in pairs(override) do
        if type(v) == "table" and opts.deep and type(result[k]) == "table" then
            -- 递归合并嵌套表
            result[k] = xiyuan_config_merger.merge(result[k], v, opts)
        else
            result[k] = v
        end
    end

    return result
end

-- 深度合并多个表
-- @param ... table 要合并的表
-- @return table 合并后的表
function xiyuan_config_merger.merge_all(...)
    local tables = {...}
    if #tables == 0 then
        return {}
    elseif #tables == 1 then
        return tables[1]
    end

    local result = tables[1]
    for i = 2, #tables do
        result = xiyuan_config_merger.merge(result, tables[i])
    end
    return result
end

-- 获取嵌套值
-- @param t table 表
-- @param key string 点分隔的路径，如 "ui.theme.dark"
-- @param default any 默认值
-- @return any 值或默认值
function xiyuan_config_merger.get_nested(t, key, default)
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

-- 设置嵌套值
-- @param t table 表
-- @param key string 点分隔的路径
-- @param value any 要设置的值
function xiyuan_config_merger.set_nested(t, key, value)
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

-- 删除嵌套值
-- @param t table 表
-- @param key string 点分隔的路径
-- @return boolean 是否删除成功
function xiyuan_config_merger.delete_nested(t, key)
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

-- 创建配置回滚器
-- @param config table 初始配置
-- @param max_history number 最大历史记录数
-- @return table 回滚器
function xiyuan_config_merger.rollback_manager(config, max_history)
    max_history = max_history or 50

    local manager = {
        _config = config,
        _history = {},
        _history_index = 0,
        _max_history = max_history,
    }

    -- 保存快照
    function manager:snapshot()
        local snapshot = {}
        for k, v in pairs(self._config) do
            snapshot[k] = v
        end
        table.insert(self._history, snapshot)
        if #self._history > self._max_history then
            table.remove(self._history, 1)
        end
        self._history_index = #self._history
    end

    -- 回滚到上一个版本
    function manager:rollback()
        if self._history_index > 1 then
            self._history_index = self._history_index - 1
            local snapshot = self._history[self._history_index]
            for k, v in pairs(self._config) do
                self._config[k] = nil
            end
            for k, v in pairs(snapshot) do
                self._config[k] = v
            end
            return true
        end
        return false
    end

    -- 重做
    function manager:redo()
        if self._history_index < #self._history then
            self._history_index = self._history_index + 1
            local snapshot = self._history[self._history_index]
            for k, v in pairs(self._config) do
                self._config[k] = nil
            end
            for k, v in pairs(snapshot) do
                self._config[k] = v
            end
            return true
        end
        return false
    end

    -- 获取历史记录数
    function manager:get_history_count()
        return #self._history
    end

    -- 是否可回滚
    function manager:can_rollback()
        return self._history_index > 1
    end

    -- 是否可重做
    function manager:can_redo()
        return self._history_index < #self._history
    end

    return manager
end

return xiyuan_config_merger

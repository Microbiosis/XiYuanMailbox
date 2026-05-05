--[[
XiYuanRuleManager - 邮件规则管理器

汐源邮箱 - 潮汐之源，连接无限

负责规则的创建、存储、导入导出和生命周期管理。
]]

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

local XiYuanRuleManager = {}
XiYuanRuleManager.__index = XiYuanRuleManager
XiYuanRuleManager.__name = "XiYuanRuleManager"

-- 依赖
local XiYuanRule = require("xiyan.org.XiYuanRule")
local XiYuanRuleEngine = require("xiyan.org.XiYuanRuleEngine")

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- 默认配置
XiYuanRuleManager.DEFAULTS = {
    auto_save = true,
    max_rules = 100,
    data_dir = "./data/rules",
    backup_enabled = true,
    max_backups = 5,
}

--- 存储格式
XiYuanRuleManager.FORMAT = {
    JSON = "json",
    LUA = "lua",
}

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------ @en Create new instance

--- 创建规则管理器 @en Create new instance
-- @tparam[opt] table options 配置 @en Create new instance
-- @treturn XiYuanRuleManager 管理器实例 @en Create new instance
--- function XiYuanRuleManager.new @en Function XiYuanRuleManager.new
function XiYuanRuleManager.new(options)
    local self = setmetatable({}, XiYuanRuleManager)

    self._options = {}
    for k, v in pairs(XiYuanRuleManager.DEFAULTS) do
        self._options[k] = options and options[k] or v
    end

    -- 规则存储
    self._rules = {}

    -- 规则引擎
    self._engine = XiYuanRuleEngine.new()

    -- 事件回调
    self._callbacks = {
        on_rule_created = nil,
        on_rule_updated = nil,
        on_rule_deleted = nil,
        on_rule_executed = nil,
    }

    -- 统计
    self._stats = {
        total_created = 0,
        total_deleted = 0,
        last_import_at = 0,
        last_export_at = 0,
    }

    return self
end

------------------------------------------------------------------------------
-- 规则 CRUD
------------------------------------------------------------------------------

--- 创建规则
-- @tparam table options 规则配置
-- @tparam[opt] table action_handlers 自定义动作处理器
-- @treturn XiYuanRule|nil 创建的规则
function XiYuanRuleManager:create_rule(options, action_handlers)
    -- 检查限制
    if self:count_rules() >= self._options.max_rules then
        return nil, "Maximum rules limit reached"
    end

    -- 验证名称唯一
    if options.name then
        local existing = self:get_rule_by_name(options.name)
        if existing then
            return nil, "Rule name already exists"
        end
    end

    -- 创建规则
    local rule = XiYuanRule.new(options)

    -- 注册自定义动作处理器
    if action_handlers then
        for action_type, handler in pairs(action_handlers) do
            self._engine:register_action_handler(action_type, handler)
        end
    end

    -- 添加到存储
    self._rules[rule:get_id()] = rule

    -- 添加到引擎
    self._engine:add_rule(rule)

    -- 统计
    self._stats.total_created = self._stats.total_created + 1

    -- 回调
    if self._callbacks.on_rule_created then
        self._callbacks.on_rule_created(rule)
    end

    -- 自动保存
    if self._options.auto_save then
        self:save()
    end

    return rule
end

--- 从模板创建规则
-- @tparam string template 模板名称
-- @tparam[opt] table params 参数
-- @treturn XiYuanRule|nil 创建的规则
function XiYuanRuleManager:create_from_template(template, params)
    local rule = XiYuanRule.from_template(template, params)

    if not rule then
        return nil, "Invalid template"
    end

    return self:create_rule(rule:serialize())
end

--- 获取规则
-- @tparam string rule_id 规则 ID
-- @treturn XiYuanRule|nil 规则
function XiYuanRuleManager:get_rule(rule_id)
    return self._rules[rule_id]
end

--- 按名称获取规则
-- @tparam string name 规则名称
-- @treturn XiYuanRule|nil 规则
function XiYuanRuleManager:get_rule_by_name(name)
    for _, rule in pairs(self._rules) do
        if rule:get_name() == name then
            return rule
        end
    end
    return nil
end

--- 更新规则
-- @tparam string rule_id 规则 ID
-- @tparam table updates 更新内容
-- @treturn boolean 是否成功
function XiYuanRuleManager:update_rule(rule_id, updates)
    local rule = self._rules[rule_id]

    if not rule then
        return false, "Rule not found"
    end

    -- 检查名称唯一
    if updates.name and updates.name ~= rule:get_name() then
        local existing = self:get_rule_by_name(updates.name)
        if existing and existing:get_id() ~= rule_id then
            return false, "Rule name already exists"
        end
    end

    -- 更新属性
    if updates.name then
        rule:set_name(updates.name)
    end

    if updates.name_en ~= nil then
        rule:set_name_en(updates.name_en)
    end

    if updates.description ~= nil then
        rule:set_description(updates.description)
    end

    if updates.type then
        rule:set_type(updates.type)
    end

    if updates.status then
        rule:set_status(updates.status)
    end

    if updates.priority then
        rule:set_priority(updates.priority)
    end

    if updates.logic then
        rule:set_logic(updates.logic)
    end

    if updates.conditions then
        rule:set_conditions(updates.conditions)
    end

    if updates.actions then
        rule:set_actions(updates.actions)
    end

    if updates.folders then
        rule:set_folders(updates.folders)
    end

    if updates.tags then
        rule:set_tags(updates.tags)
    end

    if updates.stop_on_match ~= nil then
        rule:set_stop_on_match(updates.stop_on_match)
    end

    -- 回调
    if self._callbacks.on_rule_updated then
        self._callbacks.on_rule_updated(rule)
    end

    -- 自动保存
    if self._options.auto_save then
        self:save()
    end

    return true
end

--- 删除规则
-- @tparam string rule_id 规则 ID
-- @treturn boolean 是否成功
function XiYuanRuleManager:delete_rule(rule_id)
    local rule = self._rules[rule_id]

    if not rule then
        return false, "Rule not found"
    end

    -- 从引擎移除
    self._engine:remove_rule(rule_id)

    -- 从存储移除
    self._rules[rule_id] = nil

    -- 统计
    self._stats.total_deleted = self._stats.total_deleted + 1

    -- 回调
    if self._callbacks.on_rule_deleted then
        self._callbacks.on_rule_deleted(rule)
    end

    -- 自动保存
    if self._options.auto_save then
        self:save()
    end

    return true
end

--- 复制规则
-- @tparam string rule_id 规则 ID
-- @tparam[opt] string new_name 新名称
-- @treturn XiYuanRule|nil 复制的规则
function XiYuanRuleManager:duplicate_rule(rule_id, new_name)
    local source = self._rules[rule_id]

    if not source then
        return nil, "Rule not found"
    end

    local copy = XiYuanRule.from_copy(source, {
        name = new_name,
        status = XiYuanRule.STATUS.DISABLED,
    })

    return self:create_rule(copy:serialize())
end

--- 启用规则
-- @tparam string rule_id 规则 ID
-- @treturn boolean 是否成功
function XiYuanRuleManager:enable_rule(rule_id)
    local rule = self._rules[rule_id]

    if not rule then
        return false
    end

    rule:enable()

    if self._options.auto_save then
        self:save()
    end

    return true
end

--- 禁用规则
-- @tparam string rule_id 规则 ID
-- @treturn boolean 是否成功
function XiYuanRuleManager:disable_rule(rule_id)
    local rule = self._rules[rule_id]

    if not rule then
        return false
    end

    rule:disable()

    if self._options.auto_save then
        self:save()
    end

    return true
end

--- 切换规则状态
-- @tparam string rule_id 规则 ID
-- @treturn boolean 是否成功
function XiYuanRuleManager:toggle_rule(rule_id)
    local rule = self._rules[rule_id]

    if not rule then
        return false
    end

    rule:toggle()

    if self._options.auto_save then
        self:save()
    end

    return true
end

------------------------------------------------------------------------------
-- 查询
------------------------------------------------------------------------------

--- 获取所有规则
-- @tparam[opt] table filter 过滤条件
-- @treturn XiYuanRule[] 规则列表
function XiYuanRuleManager:get_rules(filter)
    filter = filter or {}

    local rules = {}
    for _, rule in pairs(self._rules) do
        if self:_rule_matches_filter(rule, filter) then
            table.insert(rules, rule)
        end
    end

    -- 排序
    table.sort(rules, function(a, b)
        if a:get_priority() ~= b:get_priority() then
            return a:get_priority() > b:get_priority()
        end
        return a:get_created_at() < b:get_created_at()
    end)

    return rules
end

function XiYuanRuleManager:_rule_matches_filter(rule, filter)
    if filter.enabled ~= nil then
        if rule:is_enabled() ~= filter.enabled then
            return false
        end
    end

    if filter.status then
        if rule:get_status() ~= filter.status then
            return false
        end
    end

    if filter.type then
        if rule:get_type() ~= filter.type then
            return false
        end
    end

    if filter.search then
        local search = filter.search:lower()
        local name = rule:get_name():lower()
        local name_en = rule:get_name_en() and rule:get_name_en():lower() or ""
        local desc = rule:get_description():lower()

        if not (name:find(search, 1, true) or
                name_en:find(search, 1, true) or
                desc:find(search, 1, true)) then
            return false
        end
    end

    return true
end

--- 获取启用的规则
-- @treturn XiYuanRule[] 启用的规则
function XiYuanRuleManager:get_enabled_rules()
    return self:get_rules({enabled = true})
end

--- 获取规则数量
-- @treturn number 规则数量
function XiYuanRuleManager:count_rules()
    local count = 0
    for _ in pairs(self._rules) do
        count = count + 1
    end
    return count
end

--- 搜索规则
-- @tparam string query 搜索词
-- @treturn XiYuanRule[] 匹配的规则
function XiYuanRuleManager:search_rules(query)
    return self:get_rules({search = query})
end

------------------------------------------------------------------------------
-- 规则执行
------------------------------------------------------------------------------

--- 执行邮件过滤
-- @tparam table mail 邮件
-- @tparam[opt] string folder 当前文件夹
-- @tparam[opt] table options 执行选项
-- @treturn RuleResult[] 执行结果
function XiYuanRuleManager:process_mail(mail, folder, options)
    local results = self._engine:execute(mail, folder, options)

    -- 回调
    if self._callbacks.on_rule_executed then
        self._callbacks.on_rule_executed(mail, results)
    end

    return results
end

--- 手动执行规则
-- @tparam string rule_id 规则 ID
-- @tparam table mail 邮件
-- @treturn RuleResult|null 执行结果
function XiYuanRuleManager:execute_rule(rule_id, mail)
    local rule = self._rules[rule_id]

    if not rule then
        return nil
    end

    local results = self._engine:execute(mail, nil, {
        mode = XiYuanRuleEngine.MODE.FIRST_MATCH,
    })

    return results[1]
end

--- 测试规则
-- @tparam table conditions 条件列表
-- @tparam table mail 测试邮件
-- @tparam[opt] string logic 逻辑操作符
-- @treturn boolean 是否匹配
function XiYuanRuleManager:test_conditions(conditions, mail, logic)
    logic = logic or XiYuanRule.LOGIC.ALL

    local results = {}
    for _, condition in ipairs(conditions) do
        table.insert(results, self._engine:_evaluate_condition(condition, mail))
    end

    if logic == XiYuanRule.LOGIC.ALL then
        for _, r in ipairs(results) do
            if not r then
                return false
            end
        end
        return true

    elseif logic == XiYuanRule.LOGIC.ANY then
        for _, r in ipairs(results) do
            if r then
                return true
            end
        end
        return false
    end

    return false
end

--- 测试规则效果
-- @tparam table rule_options 规则配置
-- @tparam table[] mails 测试邮件列表
-- @treturn table 测试结果
function XiYuanRuleManager:test_rule(rule_options, mails)
    local temp_rule = XiYuanRule.new(rule_options)

    local results = {
        total = #mails,
        matched = 0,
        unmatched = 0,
        matches = {},
    }

    for i, mail in ipairs(mails) do
        local matched = self._engine:_evaluate_conditions(
            temp_rule:get_conditions(),
            mail,
            temp_rule:get_logic()
        )

        if matched then
            results.matched = results.matched + 1
            table.insert(results.matches, {
                index = i,
                mail_id = mail.id,
            })
        else
            results.unmatched = results.unmatched + 1
        end
    end

    return results
end

------------------------------------------------------------------------------
-- 排序
------------------------------------------------------------------------------

--- 重新排序规则
-- @tparam string[] rule_ids 规则 ID 列表
-- @treturn boolean 是否成功
function XiYuanRuleManager:reorder_rules(rule_ids)
    for i, rule_id in ipairs(rule_ids) do
        local rule = self._rules[rule_id]
        if rule then
            rule:set_priority(#rule_ids - i + 1)
        end
    end

    if self._options.auto_save then
        self:save()
    end

    return true
end

------------------------------------------------------------------------------
-- 导入导出
------------------------------------------------------------------------------

--- 导出规则
-- @tparam string rule_id 规则 ID
-- @tparam[opt] string format 格式
-- @treturn string|null 导出的数据
function XiYuanRuleManager:export_rule(rule_id, format)
    local rule = self._rules[rule_id]

    if not rule then
        return nil, "Rule not found"
    end

    format = format or XiYuanRuleManager.FORMAT.JSON

    if format == XiYuanRuleManager.FORMAT.JSON then
        return self:_to_json(rule:serialize())
    else
        return self:_to_lua(rule:serialize())
    end
end

--- 导出所有规则
-- @tparam[opt] string format 格式
-- @tparam[opt] table filter 过滤条件
-- @treturn string 导出的数据
function XiYuanRuleManager:export_all_rules(format, filter)
    format = format or XiYuanRuleManager.FORMAT.JSON

    local rules = self:get_rules(filter)
    local data = {
        version = "1.0",
        exported_at = os.time(),
        rules = {},
    }

    for _, rule in ipairs(rules) do
        table.insert(data.rules, rule:serialize())
    end

    if format == XiYuanRuleManager.FORMAT.JSON then
        return self:_to_json(data)
    else
        return self:_to_lua(data)
    end
end

--- 导入规则
-- @tparam string rule_data 规则数据
-- @tparam[opt] string format 格式
-- @treturn XiYuanRule[] 导入的规则
function XiYuanRuleManager:import_rule(rule_data, format)
    format = format or XiYuanRuleManager.FORMAT.JSON

    local data = self:_parse_data(rule_data, format)

    if not data then
        return nil, "Invalid data format"
    end

    -- 处理单个规则
    if not data.rules then
        data = {rules = {data}}
    end

    local imported = {}

    for _, rule_info in ipairs(data.rules) do
        -- 清理 ID 和时间戳
        rule_info.id = nil
        rule_info.created_at = nil
        rule_info.updated_at = nil
        rule_info.last_run_at = nil
        rule_info.run_count = nil
        rule_info.match_count = nil

        local rule = self:create_rule(rule_info)

        if rule then
            table.insert(imported, rule)
        end
    end

    self._stats.last_import_at = os.time()

    return imported
end

--- 批量导入
-- @tparam string[] rules_data 规则数据列表
-- @tparam[opt] string format 格式
-- @treturn number 导入数量
function XiYuanRuleManager:import_rules_batch(rules_data, format)
    local count = 0

    for _, rule_data in ipairs(rules_data) do
        local imported = self:import_rule(rule_data, format)
        if imported and #imported > 0 then
            count = count + #imported
        end
    end

    return count
end

------------------------------------------------------------------------------
-- 保存加载
------------------------------------------------------------------------------ @en Save

--- 保存规则到文件 @en Save
-- @tparam[opt] string path 保存路径 @en Save
-- @treturn boolean 是否成功 @en Save
function XiYuanRuleManager:save(path)
    -- 使用简单 JSON 保存
    local rules = self:get_rules()
    local data = {
        version = "1.0",
        saved_at = os.time(),
        rules = {},
    }

    for _, rule in ipairs(rules) do
        table.insert(data.rules, rule:serialize())
    end

    -- 这里简化处理，实际应该写入文件
    -- local json_str = self:_to_json(data)
    -- ...

    return true
end

--- 从文件加载规则 @en Load
-- @tparam[opt] string path 加载路径 @en Load
-- @treturn boolean 是否成功 @en Load
function XiYuanRuleManager:load(path)
    -- 这里简化处理，实际应该从文件读取
    -- local json_str = read_file(path)
    -- local data = self:_parse_data(json_str, XiYuanRuleManager.FORMAT.JSON)
    -- ...

    return true
end

------------------------------------------------------------------------------
-- 事件回调
------------------------------------------------------------------------------

function XiYuanRuleManager:on_rule_created(callback)
    self._callbacks.on_rule_created = callback
end

function XiYuanRuleManager:on_rule_updated(callback)
    self._callbacks.on_rule_updated = callback
end

function XiYuanRuleManager:on_rule_deleted(callback)
    self._callbacks.on_rule_deleted = callback
end

function XiYuanRuleManager:on_rule_executed(callback)
    self._callbacks.on_rule_executed = callback
end

------------------------------------------------------------------------------
-- 统计
------------------------------------------------------------------------------

function XiYuanRuleManager:get_stats()
    local enabled_count = 0
    local disabled_count = 0

    for _, rule in pairs(self._rules) do
        if rule:is_enabled() then
            enabled_count = enabled_count + 1
        else
            disabled_count = disabled_count + 1
        end
    end

    return {
        total_rules = self:count_rules(),
        enabled_rules = enabled_count,
        disabled_rules = disabled_count,
        engine_stats = self._engine:get_stats(),
        total_created = self._stats.total_created,
        total_deleted = self._stats.total_deleted,
        last_import_at = self._stats.last_import_at,
        last_export_at = self._stats.last_export_at,
    }
end

--- 获取最常用规则
-- @tparam[opt] number limit 数量限制
-- @treturn XiYuanRule[] 规则列表
function XiYuanRuleManager:get_most_used_rules(limit)
    limit = limit or 10

    local rules = self:get_rules()

    table.sort(rules, function(a, b)
        return a:get_match_count() > b:get_match_count()
    end)

    local result = {}
    for i = 1, math.min(limit, #rules) do
        table.insert(result, rules[i])
    end

    return result
end

--- 获取效率最高的规则
-- @tparam[opt] number limit 数量限制
-- @treturn XiYuanRule[] 规则列表
function XiYuanRuleManager:get_efficient_rules(limit)
    limit = limit or 10

    local rules = self:get_rules()

    table.sort(rules, function(a, b)
        return a:get_match_rate() > b:get_match_rate()
    end)

    local result = {}
    for i = 1, math.min(limit, #rules) do
        table.insert(result, rules[i])
    end

    return result
end

------------------------------------------------------------------------------
-- 工具函数
------------------------------------------------------------------------------

function XiYuanRuleManager:_to_json(data)
    -- 简单 JSON 序列化
    local function json_encode(value, indent)
        indent = indent or 0
        local prefix = string.rep("  ", indent)

        if value == nil then
            return "null"
        elseif type(value) == "boolean" then
            return value and "true" or "false"
        elseif type(value) == "number" then
            return tostring(value)
        elseif type(value) == "string" then
            -- 简单转义
            local s = value
            s = s:gsub("\\", "\\\\")
            s = s:gsub('"', '\\"')
            s = s:gsub("\n", "\\n")
            s = s:gsub("\r", "\\r")
            s = s:gsub("\t", "\\t")
            return '"' .. s .. '"'
        elseif type(value) == "table" then
            local is_array = #value > 0 or next(value) == nil
            local parts = {}

            if is_array then
                for _, v in ipairs(value) do
                    table.insert(parts, json_encode(v, indent + 1))
                end
                return "[" .. table.concat(parts, ",") .. "]"
            else
                for k, v in pairs(value) do
                    local key = type(k) == "string" and '"' .. k .. '"' or tostring(k)
                    table.insert(parts, key .. ":" .. json_encode(v, indent + 1))
                end
                return "{" .. table.concat(parts, ",") .. "}"
            end
        else
            return "null"
        end
    end

    return json_encode(data)
end

function XiYuanRuleManager:_to_lua(data)
    -- 简单 Lua 序列化
    local function lua_encode(value, indent)
        indent = indent or 0
        local prefix = string.rep("  ", indent)

        if value == nil then
            return "nil"
        elseif type(value) == "boolean" then
            return value and "true" or "false"
        elseif type(value) == "number" then
            return tostring(value)
        elseif type(value) == "string" then
            return "'" .. value:gsub("'", "''") .. "'"
        elseif type(value) == "table" then
            local is_array = #value > 0 or next(value) == nil
            local parts = {}

            if is_array then
                for _, v in ipairs(value) do
                    table.insert(parts, lua_encode(v, indent + 1))
                end
                return "{" .. table.concat(parts, ", ") .. "}"
            else
                for k, v in pairs(value) do
                    local key = type(k) == "string" and "['" .. k .. "']" or "[" .. tostring(k) .. "]"
                    table.insert(parts, key .. " = " .. lua_encode(v, indent + 1))
                end
                return "{" .. table.concat(parts, ", ") .. "}"
            end
        else
            return "nil"
        end
    end

    return "return " .. lua_encode(data)
end

function XiYuanRuleManager:_parse_data(str, format)
    if format == XiYuanRuleManager.FORMAT.JSON then
        -- 简单 JSON 解析（实际应使用更完善的库）
        local ok, data = pcall(load("return " .. str))
        if ok and data then
            return data()
        end
    else
        -- Lua 格式
        local ok, data = pcall(load(str))
        if ok and data then
            return data()
        end
    end

    return nil
end

------------------------------------------------------------------------------ @en Reset
-- 重置 @en Reset
------------------------------------------------------------------------------ @en Reset

function XiYuanRuleManager:reset()
    self._rules = {}
    self._engine:clear_rules()
    self._stats.total_created = 0
    self._stats.total_deleted = 0

    if self._options.auto_save then
        self:save()
    end
end

------------------------------------------------------------------------------
-- 获取引擎
------------------------------------------------------------------------------

function XiYuanRuleManager:get_engine()
    return self._engine
end

------------------------------------------------------------------------------
-- 注册动作处理器
------------------------------------------------------------------------------

function XiYuanRuleManager:register_action_handler(action_type, handler)
    self._engine:register_action_handler(action_type, handler)
end

return XiYuanRuleManager

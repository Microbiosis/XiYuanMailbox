--[[
    XYuan Core - 配置验证器
    基于 JSON Schema 风格的配置验证
]]

local _M = {
    _VERSION = "2.0.0",
}

--------------------------------------------------------------------------------
-- 内置类型
--------------------------------------------------------------------------------

local TYPES = {
    ["string"] = function(v) return type(v) == "string" end,
    ["number"] = function(v) return type(v) == "number" end,
    ["integer"] = function(v) return type(v) == "number" and v == math.floor(v) end,
    ["boolean"] = function(v) return type(v) == "boolean" end,
    ["table"] = function(v) return type(v) == "table" end,
    ["array"] = function(v) return type(v) == "table" and #v > 0 and v[1] ~= nil end,
    ["object"] = function(v) return type(v) == "table" and next(v) ~= nil and type(next(v)) ~= "number" end,
    ["null"] = function(v) return v == nil end,
    ["any"] = function(v) return true end,
}

--------------------------------------------------------------------------------
-- 验证上下文
--------------------------------------------------------------------------------

local function new_context(path, errors)
    return {
        path = path or {},
        errors = errors or {},
    }
end

local function add_error(ctx, message, path)
    path = path or ctx.path
    table.insert(ctx.errors, {
        path = table.concat(path, "."),
        message = message,
    })
end

local function push_path(ctx, key)
    table.insert(ctx.path, key)
end

local function pop_path(ctx)
    return table.remove(ctx.path)
end

--------------------------------------------------------------------------------
-- 验证函数
--------------------------------------------------------------------------------

local function validate_string(value, schema, ctx)
    if type(value) ~= "string" then
        add_error(ctx, "期望字符串，得到 " .. type(value))
        return false
    end

    -- 最小长度
    if schema.min_length then
        if #value < schema.min_length then
            add_error(ctx, "字符串长度必须 >= " .. schema.min_length)
            return false
        end
    end

    -- 最大长度
    if schema.max_length then
        if #value > schema.max_length then
            add_error(ctx, "字符串长度必须 <= " .. schema.max_length)
            return false
        end
    end

    -- 模式匹配
    if schema.pattern then
        if not value:match(schema.pattern) then
            add_error(ctx, "字符串不符合模式: " .. schema.pattern)
            return false
        end
    end

    -- 枚举
    if schema.enum then
        local found = false
        for _, v in ipairs(schema.enum) do
            if v == value then
                found = true
                break
            end
        end
        if not found then
            add_error(ctx, "值不在允许的枚举中")
            return false
        end
    end

    -- 格式验证
    if schema.format then
        local valid = true
        if schema.format == "email" then
            valid = value:match("^[%w_.-]+@[%w_.-]+%.[%w_]+$") ~= nil
        elseif schema.format == "uri" or schema.format == "url" then
            valid = value:match("^https?://") ~= nil
        elseif schema.format == "hostname" then
            valid = value:match("^[%w_.-]+$") ~= nil
        elseif schema.format == "ipv4" then
            valid = value:match("^%d+%.%d+%.%d+%.%d+$") ~= nil
        elseif schema.format == "date" then
            valid = value:match("^%d%d%d%d%-%d%d%-%d%d$") ~= nil
        elseif schema.format == "datetime" then
            valid = value:match("^%d%d%d%d%-%d%d%-%d%dT%d%d:%d%d:%d%d") ~= nil
        elseif schema.format == "time" then
            valid = value:match("^%d%d:%d%d:%d%d$") ~= nil
        end
        if not valid then
            add_error(ctx, "格式不符合: " .. schema.format)
            return false
        end
    end

    return true
end

local function validate_number(value, schema, ctx)
    if type(value) ~= "number" then
        add_error(ctx, "期望数字，得到 " .. type(value))
        return false
    end

    -- 整数
    if schema.integer and value ~= math.floor(value) then
        add_error(ctx, "期望整数")
        return false
    end

    -- 最小值
    if schema.minimum then
        if schema.exclusive_minimum then
            if value <= schema.minimum then
                add_error(ctx, "值必须 > " .. schema.minimum)
                return false
            end
        else
            if value < schema.minimum then
                add_error(ctx, "值必须 >= " .. schema.minimum)
                return false
            end
        end
    end

    -- 最大值
    if schema.maximum then
        if schema.exclusive_maximum then
            if value >= schema.maximum then
                add_error(ctx, "值必须 < " .. schema.maximum)
                return false
            end
        else
            if value > schema.maximum then
                add_error(ctx, "值必须 <= " .. schema.maximum)
                return false
            end
        end
    end

    -- 枚举
    if schema.enum then
        local found = false
        for _, v in ipairs(schema.enum) do
            if v == value then
                found = true
                break
            end
        end
        if not found then
            add_error(ctx, "值不在允许的枚举中")
            return false
        end
    end

    return true
end

local function validate_boolean(value, schema, ctx)
    if type(value) ~= "boolean" then
        add_error(ctx, "期望布尔值，得到 " .. type(value))
        return false
    end
    return true
end

local function validate_table(value, schema, ctx)
    if type(value) ~= "table" then
        add_error(ctx, "期望表，得到 " .. type(value))
        return false
    end

    -- 最小属性数
    if schema.min_properties then
        local count = 0
        for _ in pairs(value) do count = count + 1 end
        if count < schema.min_properties then
            add_error(ctx, "属性数量必须 >= " .. schema.min_properties)
            return false
        end
    end

    -- 最大属性数
    if schema.max_properties then
        local count = 0
        for _ in pairs(value) do count = count + 1 end
        if count > schema.max_properties then
            add_error(ctx, "属性数量必须 <= " .. schema.max_properties)
            return false
        end
    end

    -- 属性依赖
    if schema.dependencies then
        for prop, deps in pairs(schema.dependencies) do
            if value[prop] ~= nil then
                if type(deps) == "table" then
                    -- 属性依赖
                    for _, dep in ipairs(deps) do
                        if value[dep] == nil then
                            add_error(ctx, "属性 " .. prop .. " 依赖属性 " .. dep)
                            return false
                        end
                    end
                end
            end
        end
    end

    return true
end

local function validate_array(value, schema, ctx)
    if type(value) ~= "table" or (value[1] == nil and next(value) ~= nil and type(next(value)) == "number") then
        -- 可能是纯数字索引的数组
        local is_array = false
        local i = 1
        for k, v in pairs(value) do
            if k == i then
                i = i + 1
            else
                is_array = false
                break
            end
            is_array = true
        end
        if not is_array then
            add_error(ctx, "期望数组")
            return false
        end
    elseif value[1] == nil and next(value) ~= nil then
        add_error(ctx, "期望数组")
        return false
    end

    -- 最小长度
    if schema.min_items then
        if #value < schema.min_items then
            add_error(ctx, "数组长度必须 >= " .. schema.min_items)
            return false
        end
    end

    -- 最大长度
    if schema.max_items then
        if #value > schema.max_items then
            add_error(ctx, "数组长度必须 <= " .. schema.max_items)
            return false
        end
    end

    -- 唯一性
    if schema.unique_items then
        local seen = {}
        for _, v in ipairs(value) do
            local key = tostring(v)
            if seen[key] then
                add_error(ctx, "数组元素必须唯一")
                return false
            end
            seen[key] = true
        end
    end

    -- 验证每个元素
    if schema.items then
        for i, item in ipairs(value) do
            push_path(ctx, i)
            local valid
            if type(schema.items) == "table" and schema.items.type then
                valid = _M.validate(item, schema.items, ctx)
            else
                valid = _M.validate(item, schema.items, ctx)
            end
            pop_path(ctx)
            if not valid then
                return false
            end
        end
    end

    return true
end

local function validate_null(value, schema, ctx)
    if value ~= nil then
        add_error(ctx, "期望 null，得到 " .. type(value))
        return false
    end
    return true
end

--------------------------------------------------------------------------------
-- 主验证函数
--------------------------------------------------------------------------------

--[[
    验证值是否符合 Schema
    @param value any 要验证的值
    @param schema table Schema 定义
    @param ctx table 验证上下文（可选）
    @return boolean, table (是否通过, 错误列表)
]]
function _M.validate(value, schema, ctx)
    ctx = ctx or new_context()

    -- Schema 为空时通过
    if not schema then
        return true, {}
    end

    -- 类型验证
    if schema.type then
        local types = type(schema.type) == "table" and schema.type or {schema.type}
        local type_matched = false

        for _, t in ipairs(types) do
            if TYPES[t] then
                if TYPES[t](value) then
                    type_matched = true
                    break
                end
            end
        end

        if not type_matched then
            local expected = type(schema.type) == "table" and table.concat(schema.type, "|") or schema.type
            add_error(ctx, "类型错误：期望 " .. expected .. "，得到 " .. type(value))
            return false, ctx.errors
        end
    end

    -- null 检查
    if value == nil then
        if schema.type and schema.type ~= "null" and schema.type ~= "any" then
            add_error(ctx, "值不能为 null")
            return false, ctx.errors
        end
        return true, {}
    end

    -- 类型特定验证
    local value_type = type(value)

    if value_type == "string" then
        if not validate_string(value, schema, ctx) then
            return false, ctx.errors
        end
    elseif value_type == "number" then
        if not validate_number(value, schema, ctx) then
            return false, ctx.errors
        end
    elseif value_type == "boolean" then
        if not validate_boolean(value, schema, ctx) then
            return false, ctx.errors
        end
    elseif value_type == "table" then
        -- 判断是数组还是对象
        local is_array = false
        if value[1] ~= nil then
            is_array = true
        elseif next(value) then
            -- 检查是否是数字键
            for k in pairs(value) do
                if type(k) ~= "number" then
                    is_array = false
                    break
                end
                is_array = true
            end
        end

        if is_array then
            if not validate_array(value, schema, ctx) then
                return false, ctx.errors
            end
        else
            if not validate_table(value, schema, ctx) then
                return false, ctx.errors
            end

            -- 验证属性
            if schema.properties then
                -- 必需属性
                if schema.required then
                    for _, prop in ipairs(schema.required) do
                        if value[prop] == nil then
                            add_error(ctx, "缺少必需属性: " .. prop)
                            return false, ctx.errors
                        end
                    end
                end

                -- 验证每个属性
                for prop, prop_schema in pairs(schema.properties) do
                    if value[prop] ~= nil then
                        push_path(ctx, prop)
                        _M.validate(value[prop], prop_schema, ctx)
                        pop_path(ctx)
                    end
                end
            end

            -- 模式属性（额外属性）
            if schema.additional_properties == false and schema.properties then
                for prop in pairs(value) do
                    if schema.properties[prop] == nil then
                        add_error(ctx, "不允许的属性: " .. prop)
                        return false, ctx.errors
                    end
                end
            end
        end
    end

    -- 自定义验证
    if schema.validator and type(schema.validator) == "function" then
        local ok, err = pcall(schema.validator, value)
        if not ok then
            add_error(ctx, "自定义验证失败: " .. tostring(err))
            return false, ctx.errors
        end
    end

    -- if-then-else
    if schema["if"] and schema.then_ then
        local if_ctx = new_context(ctx.path, ctx.errors)
        local if_valid = _M.validate(value, schema["if"], if_ctx)
        if if_valid then
            local then_ctx = new_context(ctx.path, ctx.errors)
            if not _M.validate(value, schema.then_, then_ctx) then
                return false, ctx.errors
            end
        elseif schema.else_ then
            local else_ctx = new_context(ctx.path, ctx.errors)
            if not _M.validate(value, schema.else_, else_ctx) then
                return false, ctx.errors
            end
        end
    end

    return #ctx.errors == 0, ctx.errors
end

--[[
    创建验证器函数
    @param schema table Schema
    @return function (value) -> boolean, errors
]]
function _M.create_validator(schema)
    return function(value)
        return _M.validate(value, schema)
    end
end

--------------------------------------------------------------------------------
-- 常用 Schema 预设
--------------------------------------------------------------------------------

_M.PRESETS = {
    -- 端口号
    port = {
        type = "integer",
        minimum = 1,
        maximum = 65535,
    },

    -- 非空字符串
    non_empty_string = {
        type = "string",
        min_length = 1,
    },

    -- 邮箱地址
    email = {
        type = "string",
        pattern = "^[%w_.-]+@[%w_.-]+%.[%w_]+$",
    },

    -- URL
    url = {
        type = "string",
        pattern = "^https?://",
    },

    -- IPv4 地址
    ipv4 = {
        type = "string",
        pattern = "^%d+%.%d+%.%d+%.%d+$",
    },

    -- 布尔值（接受多种表示）
    flexible_boolean = {
        validator = function(v)
            if type(v) == "boolean" then return true end
            if type(v) == "string" then
                local lower = v:lower()
                if lower == "true" or lower == "yes" or lower == "1" then return true end
                if lower == "false" or lower == "no" or lower == "0" then return true end
            end
            return false
        end,
    },

    -- 文件路径
    file_path = {
        type = "string",
        min_length = 1,
    },

    -- 目录路径
    dir_path = {
        type = "string",
        min_length = 1,
    },
}

--------------------------------------------------------------------------------
-- 实用函数
--------------------------------------------------------------------------------

--[[
    验证并返回错误信息
    @param value any 值
    @param schema table Schema
    @return string|nil 错误信息
]]
function _M.validate_or_error(value, schema)
    local ok, errors = _M.validate(value, schema)
    if ok then
        return nil
    end
    local messages = {}
    for _, err in ipairs(errors) do
        table.insert(messages, err.path .. ": " .. err.message)
    end
    return table.concat(messages, "; ")
end

--[[
    填充默认值
    @param value any 值
    @param schema table Schema
    @return any
]]
function _M.apply_defaults(value, schema)
    if value == nil then
        if schema.default ~= nil then
            return type(schema.default) == "function" and schema.default() or schema.default
        end
        return nil
    end

    if type(value) == "table" and schema.properties then
        for prop, prop_schema in pairs(schema.properties) do
            if value[prop] == nil and prop_schema.default ~= nil then
                value[prop] = type(prop_schema.default) == "function"
                    and prop_schema.default()
                    or prop_schema.default
            end
            if type(value[prop]) == "table" then
                value[prop] = _M.apply_defaults(value[prop], prop_schema)
            end
        end
    end

    return value
end

return _M

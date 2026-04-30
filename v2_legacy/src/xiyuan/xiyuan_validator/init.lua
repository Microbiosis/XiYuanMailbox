--[[
    xiyuan_validator - 汐源验证器模块
]]

local Validator = {}

function Validator.new()
    return setmetatable({}, { __index = Validator })
end

function Validator:string(value)
    return type(value) == "string"
end

function Validator:number(value)
    return type(value) == "number"
end

function Validator:boolean(value)
    return type(value) == "boolean"
end

function Validator:table(value)
    return type(value) == "table"
end

function Validator:required(value)
    return value ~= nil and value ~= ""
end

function Validator:min_length(value, min)
    return type(value) == "string" and #value >= min
end

function Validator:max_length(value, max)
    return type(value) == "string" and #value <= max
end

function Validator:pattern(value, pattern)
    if type(value) ~= "string" then return false end
    return string.match(value, pattern) ~= nil
end

function Validator:email(value)
    return type(value) == "string" and string.match(value, "^[a-zA-Z0-9._%%+-]+@[a-zA-Z0-9.-]+%.[a-zA-Z]{2,}$") ~= nil
end

function Validator:validate(data, rules)
    local errors = {}
    for field, rule_set in pairs(rules) do
        local value = data[field]
        for _, rule in ipairs(rule_set) do
            if rule == "required" and not self:required(value) then
                table.insert(errors, { field = field, message = field .. " is required" })
            elseif rule == "string" and not self:string(value) then
                table.insert(errors, { field = field, message = field .. " must be a string" })
            elseif rule == "number" and not self:number(value) then
                table.insert(errors, { field = field, message = field .. " must be a number" })
            elseif rule == "email" and not self:email(value) then
                table.insert(errors, { field = field, message = field .. " must be a valid email" })
            end
        end
    end
    return #errors == 0, errors
end

return Validator

---
--- 汐源邮箱错误基类
--- 统一的错误对象定义
---

local xiyuan_error = {}

-- ============================================
-- 错误基类
-- ============================================

local xiyuan_error_base = {}
xiyuan_error_base.__index = xiyuan_error_base
xiyuan_error_base.__name = "xiyuan_error"

-- ============================================
-- 错误创建
-- ============================================

--- 创建新的错误对象
function xiyuan_error.new(category, code, message, detail)
    local self = setmetatable({}, xiyuan_error_base)

    self.category = category or "INT"
    self.code = code or 9999
    self.message = message or "Unknown error"
    self.detail = detail or nil
    self.timestamp = os.time()
    self.stack = debug and debug.traceback or nil

    return self
end

--- 创建系统错误
function xiyuan_error.system(code, message, detail)
    return xiyuan_error.new("SYS", code, message, detail)
end

--- 创建网络错误
function xiyuan_error.network(code, message, detail)
    return xiyuan_error.new("NET", code, message, detail)
end

--- 创建协议错误
function xiyuan_error.protocol(code, message, detail)
    return xiyuan_error.new("PROT", code, message, detail)
end

--- 创建存储错误
function xiyuan_error.storage(code, message, detail)
    return xiyuan_error.new("STO", code, message, detail)
end

--- 创建认证错误
function xiyuan_error.auth(code, message, detail)
    return xiyuan_error.new("AUTH", code, message, detail)
end

--- 创建配置错误
function xiyuan_error.config(code, message, detail)
    return xiyuan_error.new("CFG", code, message, detail)
end

--- 创建验证错误
function xiyuan_error.validation(code, message, detail)
    return xiyuan_error.new("VAL", code, message, detail)
end

--- 创建用户错误
function xiyuan_error.user(code, message, detail)
    return xiyuan_error.new("USR", code, message, detail)
end

--- 创建内部错误
function xiyuan_error.internal(code, message, detail)
    return xiyuan_error.new("INT", code, message, detail)
end

-- ============================================
-- 错误方法
-- ============================================

--- 获取错误码字符串
function xiyuan_error_base:get_code_string()
    return string.format("%s%04d", self.category, self.code)
end

--- 获取错误消息
function xiyuan_error_base:get_message()
    local codes = require("xiyuan.xiyuan_error.codes")
    local known = codes.get_message(self.category, self.code)
    if known then
        return known
    end
    return self.message
end

--- 获取完整错误信息
function xiyuan_error_base:__tostring()
    local code_str = self:get_code_string()
    local msg = self:get_message()

    if self.detail then
        return string.format("[%s] %s: %s (detail: %s)", code_str, self.category, msg, tostring(self.detail))
    end

    return string.format("[%s] %s: %s", code_str, self.category, msg)
end

--- 获取错误摘要
function xiyuan_error_base:to_table()
    return {
        category = self.category,
        code = self.code,
        code_string = self:get_code_string(),
        message = self:get_message(),
        detail = self.detail,
        timestamp = self.timestamp,
    }
end

--- 获取错误 JSON
function xiyuan_error_base:to_json()
    local cjson = pcall(require, "cjson")
    if cjson then
        return cjson.encode(self:to_table())
    end
    return require("xiyuan.xiyuan_utils").table.json_encode(self:to_table())
end

--- 获取堆栈跟踪
function xiyuan_error_base:get_stack()
    return self.stack
end

--- 检查是否是特定类别的错误
function xiyuan_error_base:is(category)
    return self.category == category
end

--- 检查是否是特定错误码
function xiyuan_error_base:is_code(code)
    return self.code == code
end

--- 包装另一个错误
function xiyuan_error_base:wrap(cause)
    if cause and cause.category then
        self.cause = cause
    else
        self.cause = xiyuan_error.new("INT", 9999, tostring(cause))
    end
    return self
end

--- 获取原始错误
function xiyuan_error_base:get_cause()
    return self.cause
end

-- ============================================
-- 错误断言
-- ============================================

--- 断言条件，不满足则抛出错误
function xiyuan_error.assert(condition, category, code, message)
    if not condition then
        error(xiyuan_error.new(category, code, message))
    end
end

--- 断言非空值
function xiyuan_error.assert_not_nil(value, category, code, message)
    if value == nil then
        error(xiyuan_error.new(category, code, message or "Value cannot be nil"))
    end
end

--- 断言非空字符串
function xiyuan_error.assert_not_empty(value, category, code, message)
    if value == nil or value == "" then
        error(xiyuan_error.new(category, code, message or "Value cannot be empty"))
    end
end

--- 断言类型
function xiyuan_error.assert_type(value, expected_type, category, code, message)
    local actual_type = type(value)
    if actual_type ~= expected_type then
        error(xiyuan_error.new(
            category,
            code,
            message or string.format("Expected %s, got %s", expected_type, actual_type)
        ))
    end
end

--- 断言在范围内
function xiyuan_error.assert_in(value, allowed, category, code, message)
    for _, v in ipairs(allowed) do
        if value == v then
            return
        end
    end
    error(xiyuan_error.new(
        category,
        code,
        message or string.format("Value '%s' not in allowed list", tostring(value))
    ))
end

-- ============================================
-- 错误转换
-- ============================================

--- 从错误字符串创建错误
function xiyuan_error.from_string(str)
    -- 尝试解析 [CATEGORY0000] 格式
    local category, code, message = str:match("%[(%u+)%d+%]%s*(.*)")
    if category and code and message then
        local num_code = tonumber(code)
        return xiyuan_error.new(category, num_code, message)
    end

    -- 简单字符串错误
    return xiyuan_error.new("INT", 9999, str)
end

--- 从表中创建错误
function xiyuan_error.from_table(tbl)
    local err = xiyuan_error.new(
        tbl.category or "INT",
        tbl.code or 9999,
        tbl.message,
        tbl.detail
    )
    err.timestamp = tbl.timestamp or os.time()
    return err
end

--- 从 pcall 结果创建错误
function xiyuan_error.from_pcall(ok, result, category, default_code)
    if ok then
        return true, result
    end

    category = category or "INT"
    default_code = default_code or 9999

    if type(result) == "string" then
        return false, xiyuan_error.new(category, default_code, result)
    elseif type(result) == "table" and result.category then
        return false, result
    else
        return false, xiyuan_error.new(category, default_code, tostring(result))
    end
end

-- ============================================
-- 错误比较
-- ============================================

--- 检查两个错误是否相同
function xiyuan_error.equals(err1, err2)
    if not err1 or not err2 then
        return false
    end
    if err1.category ~= err2.category then
        return false
    end
    if err1.code ~= err2.code then
        return false
    end
    return true
end

--- 检查错误是否匹配类别和码
function xiyuan_error.matches(err, category, code)
    if not err then
        return false
    end
    if category and err.category ~= category then
        return false
    end
    if code and err.code ~= code then
        return false
    end
    return true
end

return xiyuan_error

-- strings/utility.lua — 邮件工具、UUID、随机数
-- XiYuan Mailbox 字符串模块 — 子模块

return function(xs)
    -- ══════════════════════════════════════════════
    -- 邮件地址处理
    -- ══════════════════════════════════════════════

    function xs.is_valid_email(email)
        if email == nil then return false end
        return email:match("^[%w.+-]+@[%w-]+%.[%w.]+$") ~= nil
    end

    function xs.extract_email_domain(email)
        if email == nil then return nil end
        return email:match("@(.+)$")
    end

    function xs.mask_email(email, visible_chars)
        visible_chars = visible_chars or 2
        if email == nil then return "" end
        local local_part, domain = email:match("^(.+)@(.+)$")
        if not local_part then return string.rep("*", #email) end
        return local_part:sub(1, visible_chars) .. string.rep("*", 3) .. "@" .. domain
    end

    function xs.extract_display_name(address)
        if address == nil then return "" end
        local name = address:match('^"?(.-)"?%s*<(.+)>$')
        return name or address
    end

    -- ══════════════════════════════════════════════
    -- 杂项工具
    -- ══════════════════════════════════════════════

    function xs.random(length, charset)
        length = length or 8
        charset = charset or "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
        local result = {}
        for i = 1, length do
            result[i] = charset:sub(math.random(1, #charset), math.random(1, #charset))
        end
        return table.concat(result)
    end

    function xs.to_boolean(str, default)
        if type(str) == "boolean" then return str end
        if str == nil then return default or false end
        local lower_str = tostring(str):lower()
        return lower_str == "true" or lower_str == "1" or lower_str == "yes" or lower_str == "on"
    end

    function xs.uuid()
        local template = "xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx"
        return template:gsub("[xy]", function(c)
            local v = (c == "x") and math.random(0, 15) or math.random(8, 11)
            return string.format("%x", v)
        end)
    end
end

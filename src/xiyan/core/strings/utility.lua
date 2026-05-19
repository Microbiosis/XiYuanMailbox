-- strings/utility.lua — 邮件工具、UUID、随机数
-- XiYuan Mailbox 字符串模块 — 子模块
--
-- 注意: 本模块中的函数实现取自 V3.4.0 XiYuanStrings.lua 的 ACTIVE 版本
-- (Lua 中同一表键的第二次赋值覆盖第一次, 因此文件末尾的定义为实际生效版本)

return function(xs)
    -- ══════════════════════════════════════════════
    -- 邮件地址处理
    -- ══════════════════════════════════════════════

    function xs.is_valid_email(email)
        if email == nil or email == "" then return false end
        local _, _, domain = email:find("^[%w._%%+-]+@(.+)$")
        if not domain then return false end
        return domain:find("%.") ~= nil
            and domain:match("%.[%a][%a]+$") ~= nil
            and not domain:find("^%.") and not domain:find("%.$")
            and not domain:find("%.%.")
    end

    function xs.extract_email_domain(email)
        if email == nil then return nil end
        return email:match("@(.+)")
    end

    function xs.mask_email(email, visible_chars)
        visible_chars = visible_chars or 3
        if email == nil or email == "" then return "" end
        local user, domain = email:match("([^@]+)@(.+)")
        if not user or not domain then return email end
        if #user <= visible_chars then
            return string.rep("*", #user) .. "@" .. domain
        end
        return user:sub(1, visible_chars) .. string.rep("*", #user - visible_chars) .. "@" .. domain
    end

    function xs.extract_display_name(address)
        if address == nil or address == "" then return nil end
        local name = address:match('^%s*"(.-)"%s*<') or address:match("^%s*'(.-)'%s*<")
        if name then return name end
        name = address:match("^%s*(.-)%s*<")
        if name then return name:match("^%s*(.-)%s*$") end
        if address:find("@") then return nil end
        return address:match("^%s*(.-)%s*$") or ""
    end

    -- ══════════════════════════════════════════════
    -- 杂项工具
    -- ══════════════════════════════════════════════

    function xs.random(length, charset)
        length = length or 16
        charset = charset or "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
        local result = {}
        for i = 1, length do
            local idx = math.random(1, #charset)
            result[i] = charset:sub(idx, idx)
        end
        return table.concat(result)
    end

    function xs.to_boolean(str, default)
        if str == nil then return default or false end
        local s = string.lower(tostring(str))
        if s == "true" or s == "yes" or s == "1" or s == "on" then return true end
        if s == "false" or s == "no" or s == "0" or s == "off" then return false end
        return default or false
    end

    function xs.uuid()
        math.randomseed((os.time() * 1000 + (os.clock() * 1000000) % 1000000))
        local template = "xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx"
        return template:gsub("[xy]", function(c)
            local v = (c == "x") and math.random(0, 15) or math.random(8, 11)
            return string.format("%x", v)
        end)
    end
end

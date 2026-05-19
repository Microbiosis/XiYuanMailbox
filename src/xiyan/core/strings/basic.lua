-- strings/basic.lua — 基础字符串操作: 空值检测、空白处理、大小写转换
-- XiYuan Mailbox 字符串模块 — 子模块

return function(xs)
    -- 初始随机数种子
    math.randomseed(os.time())

    -- 空字符映射表
    local EMPTY_CHARS = {
        [""] = true,
        [" "] = true,
        ["\t"] = true,
        ["\n"] = true,
        ["\r"] = true,
    }

    -- ══════════════════════════════════════════════
    -- 基础操作
    -- ══════════════════════════════════════════════

    function xs.is_empty(str, trim)
        if str == nil then return true end
        if trim then str = xs.trim(str) end
        return str == ""
    end

    function xs.is_not_empty(str, trim)
        return not xs.is_empty(str, trim)
    end

    function xs.is_blank(str)
        return xs.is_empty(str, true)
    end

    function xs.is_not_blank(str)
        return not xs.is_blank(str)
    end

    -- ══════════════════════════════════════════════
    -- 空白处理
    -- ══════════════════════════════════════════════

    function xs.trim(str, charset)
        if str == nil or str == "" then return "" end
        charset = charset or "%s"
        return string.match(str, "^" .. charset .. "*(.-)" .. charset .. "*$") or ""
    end

    function xs.ltrim(str, charset)
        if str == nil or str == "" then return "" end
        charset = charset or "%s"
        return string.match(str, "^" .. charset .. "*(.*)") or ""
    end

    function xs.rtrim(str, charset)
        if str == nil or str == "" then return "" end
        charset = charset or "%s"
        return string.match(str, "(.*[^" .. charset .. "])" .. charset .. "*$") or
               string.match(str, "^" .. charset .. "+$") or
               str
    end

    function xs.remove_whitespace(str)
        if str == nil then return "" end
        return string.gsub(str, "%s+", "")
    end

    function xs.collapse_whitespace(str)
        if str == nil then return "" end
        return string.gsub(str, "%s+", " ")
    end

    -- ══════════════════════════════════════════════
    -- 大小写转换
    -- ══════════════════════════════════════════════

    function xs.lower(str)
        if str == nil then return "" end
        return string.lower(str)
    end

    function xs.upper(str)
        if str == nil then return "" end
        return string.upper(str)
    end

    function xs.capitalize(str, first_only)
        if str == nil or str == "" then return "" end
        if first_only then
            return string.upper(string.sub(str, 1, 1)) .. string.lower(string.sub(str, 2))
        else
            return string.gsub(str, "(%a)([%w_']*)", function(first, rest)
                return string.upper(first) .. string.lower(rest)
            end)
        end
    end

    function xs.camel_case(str, lower_first)
        if str == nil or str == "" then return "" end
        local words = xs.split(str, "[%s_-]+")
        local result = {}
        for i, word in ipairs(words) do
            if i == 1 and lower_first then
                result[i] = xs.lower(word)
            else
                result[i] = xs.capitalize(word, true)
            end
        end
        return table.concat(result)
    end

    function xs.snake_case(str, sep)
        if str == nil or str == "" then return "" end
        sep = sep or "_"
        str = string.gsub(str, "(%u)", sep .. "%1")
        str = string.lower(str)
        str = string.gsub(str, "[^%w]", sep)
        str = string.gsub(str, sep .. "+", sep)
        str = string.match(str, "^" .. sep .. "*(.*)" .. sep .. "*$") or ""
        return str
    end

    function xs.kebab_case(str)
        return xs.snake_case(str, "-")
    end
end

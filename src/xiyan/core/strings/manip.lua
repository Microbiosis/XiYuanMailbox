-- strings/manipulation.lua — 字符串分割、子串、查找、替换
-- XiYuan Mailbox 字符串模块 — 子模块

return function(xs)
    -- ══════════════════════════════════════════════
    -- 字符串分割与连接
    -- ══════════════════════════════════════════════

    function xs.split(str, delim, keep_empty, limit)
        if str == nil then return {} end
        if delim == nil or delim == "" then return { str } end

        local result = {}
        local from = 1
        local delim_from, delim_to = string.find(str, delim, from, true)

        while delim_from do
            local part = string.sub(str, from, delim_from - 1)
            if keep_empty or part ~= "" then
                result[#result + 1] = part
                if limit and #result >= limit then
                    result[#result + 1] = string.sub(str, delim_to + 1)
                    return result
                end
            end
            from = delim_to + 1
            delim_from, delim_to = string.find(str, delim, from, true)
        end

        local last = string.sub(str, from)
        if keep_empty or last ~= "" then
            result[#result + 1] = last
        end

        return result
    end

    function xs.join(arr, sep, start_idx, end_idx)
        if arr == nil then return "" end
        sep = sep or ""
        start_idx = start_idx or 1
        end_idx = end_idx or #arr

        local parts = {}
        for i = start_idx, end_idx do
            parts[#parts + 1] = tostring(arr[i])
        end
        return table.concat(parts, sep)
    end

    function xs.repeat_str(str, count, sep)
        if str == nil or count <= 0 then return "" end
        sep = sep or ""
        local parts = {}
        for i = 1, count do
            parts[i] = str
        end
        return table.concat(parts, sep)
    end

    function xs.reverse(str)
        if str == nil then return "" end
        local result = {}
        for i = #str, 1, -1 do
            result[#result + 1] = string.sub(str, i, i)
        end
        return table.concat(result)
    end

    -- ══════════════════════════════════════════════
    -- 子串操作
    -- ══════════════════════════════════════════════

    function xs.substr(str, start_pos, length)
        if str == nil then return "" end
        start_pos = start_pos or 1
        if start_pos < 0 then start_pos = #str + start_pos + 1 end
        if start_pos < 1 then start_pos = 1 end
        if length then
            return string.sub(str, start_pos, start_pos + length - 1)
        end
        return string.sub(str, start_pos)
    end

    function xs.left(str, length)
        if str == nil then return "" end
        return string.sub(str, 1, length)
    end

    function xs.right(str, length)
        if str == nil then return "" end
        return string.sub(str, -length)
    end

    function xs.truncate(str, max_length, suffix)
        if str == nil then return "" end
        suffix = suffix or "..."
        if #str <= max_length then return str end
        return string.sub(str, 1, max_length - #suffix) .. suffix
    end

    function xs.pad_left(str, length, pad_char)
        if str == nil then str = "" end
        pad_char = pad_char or " "
        if #str >= length then return str end
        return string.rep(pad_char, length - #str) .. str
    end

    function xs.pad_right(str, length, pad_char)
        if str == nil then str = "" end
        pad_char = pad_char or " "
        if #str >= length then return str end
        return str .. string.rep(pad_char, length - #str)
    end

    -- ══════════════════════════════════════════════
    -- 查找与替换
    -- ══════════════════════════════════════════════

    function xs.contains(str, substring, plain)
        if str == nil or substring == nil then return false end
        return string.find(str, substring, 1, plain) ~= nil
    end

    function xs.starts_with(str, prefix, ignore_case)
        if str == nil or prefix == nil then return false end
        if ignore_case then
            str = xs.lower(str)
            prefix = xs.lower(prefix)
        end
        return string.sub(str, 1, #prefix) == prefix
    end

    function xs.ends_with(str, suffix, ignore_case)
        if str == nil or suffix == nil then return false end
        if ignore_case then
            str = xs.lower(str)
            suffix = xs.lower(suffix)
        end
        return #str >= #suffix and string.sub(str, -#suffix) == suffix
    end

    function xs.index_of(str, substring, start_pos, plain)
        if str == nil or substring == nil then return nil end
        local s, e = string.find(str, substring, start_pos or 1, plain)
        return s
    end

    function xs.last_index_of(str, substring, plain)
        if str == nil or substring == nil then return nil end
        local last = nil
        local from = 1
        while true do
            local s, e = string.find(str, substring, from, plain)
            if not s then break end
            last = s
            from = e + 1
        end
        return last
    end

    function xs.replace(str, pattern, replacement, plain)
        if str == nil then return "" end
        if plain then pattern = xs.escape_pattern(pattern) end
        return string.gsub(str, pattern, replacement, 1)
    end

    function xs.replace_all(str, pattern, replacement, plain)
        if str == nil then return "" end
        if plain then pattern = xs.escape_pattern(pattern) end
        return string.gsub(str, pattern, replacement)
    end

    -- ══════════════════════════════════════════════
    -- 字符统计
    -- ══════════════════════════════════════════════

    function xs.char_count(str, charset)
        if str == nil then return 0 end
        if charset then
            local count = 0
            for c in string.gmatch(str, "[" .. charset .. "]") do
                count = count + 1
            end
            return count
        end
        return #str
    end

    function xs.count(str, substring, plain)
        if str == nil or substring == nil then return 0 end
        if plain then substring = xs.escape_pattern(substring) end
        local n = 0
        string.gsub(str, substring, function() n = n + 1 end)
        return n
    end

    function xs.char_type(char)
        if char == nil or #char == 0 then return "unknown" end
        local c = string.byte(char)
        if c >= 48 and c <= 57 then return "digit"
        elseif (c >= 65 and c <= 90) or (c >= 97 and c <= 122) then return "letter"
        elseif c == 32 or c == 9 or c == 10 or c == 13 then return "whitespace"
        elseif c <= 127 then return "punctuation"
        elseif c <= 2047 then return "utf8_2byte"
        elseif c <= 65535 then return "utf8_3byte"
        else return "utf8_4byte"
        end
    end

    function xs.escape_pattern(str)
        if str == nil then return "" end
        return string.gsub(str, "([%^%$%(%)%%%.%[%]%*%+%-%?])", "%%%1")
    end

    function xs.escape_lua(str)
        if str == nil then return "" end
        return string.gsub(str, "([\\\"'])", "\\%1")
            :gsub("\n", "\\n")
            :gsub("\r", "\\r")
            :gsub("\t", "\\t")
    end
end

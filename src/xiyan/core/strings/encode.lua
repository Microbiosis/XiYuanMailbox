-- strings/encode.lua — 编码工具: 格式化、URL、Base64、HTML
-- XiYuan Mailbox 字符串模块 — 子模块

return function(xs)
    -- ══════════════════════════════════════════════
    -- 格式化与模板
    -- ══════════════════════════════════════════════

    function xs.format(fmt, ...)
        local args = { ... }
        return string.gsub(fmt or "", "%%(%d+)", function(n)
            local idx = tonumber(n)
            return idx and args[idx] and tostring(args[idx]) or ""
        end)
    end

    function xs.template(str, data, open_tag, close_tag)
        if str == nil then return "" end
        data = data or {}
        open_tag = open_tag or "{{"
        close_tag = close_tag or "}}"
        return string.gsub(str, xs.escape_pattern(open_tag) .. "%s*(.-)%s*" .. xs.escape_pattern(close_tag), function(key)
            return data[key] and tostring(data[key]) or ""
        end)
    end

    function xs.interpolate(str, data)
        if str == nil then return "" end
        data = data or {}
        return string.gsub(str, "%${([^}]+)}", function(key)
            return data[key] and tostring(data[key]) or ""
        end)
    end

    -- ══════════════════════════════════════════════
    -- URL 编码
    -- ══════════════════════════════════════════════

    function xs.url_encode(str, component)
        if str == nil then return "" end
        if component then
            return string.gsub(str, "([^%w%.%-%_%~])", function(c)
                return string.format("%%%02X", string.byte(c))
            end)
        end
        return string.gsub(str, "([^%w%-%.%_%~])", function(c)
            return string.format("%%%02X", string.byte(c))
        end)
    end

    function xs.url_decode(str, component)
        if str == nil then return "" end
        str = string.gsub(str, "%%(%x%x)", function(h)
            return string.char(tonumber(h, 16))
        end)
        if component then
            str = string.gsub(str, "+", " ")
        end
        return str
    end

    -- ══════════════════════════════════════════════
    -- Base64 编码
    -- ══════════════════════════════════════════════

    local b64_chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

    function xs.base64_encode(str)
        if str == nil then return "" end
        local result = {}
        local i = 1
        while i <= #str do
            local a, b, c = string.byte(str, i, i + 2)
            b = b or 0
            c = c or 0
            local n = a * 65536 + b * 256 + c
            result[#result + 1] = string.sub(b64_chars, math.floor(n / 262144) % 64 + 1, math.floor(n / 262144) % 64 + 1)
            result[#result + 1] = string.sub(b64_chars, math.floor(n / 4096) % 64 + 1, math.floor(n / 4096) % 64 + 1)
            result[#result + 1] = (i + 1 > #str) and "=" or string.sub(b64_chars, math.floor(n / 64) % 64 + 1, math.floor(n / 64) % 64 + 1)
            result[#result + 1] = (i + 2 > #str) and "=" or string.sub(b64_chars, n % 64 + 1, n % 64 + 1)
            i = i + 3
        end
        return table.concat(result)
    end

    function xs.base64_decode(str)
        if str == nil then return "" end
        str = string.gsub(str, "[^" .. b64_chars .. "=]", "")
        local result = {}
        local i = 1
        while i <= #str do
            local a = string.find(b64_chars, string.sub(str, i, i), 1, true)
            local b = string.find(b64_chars, string.sub(str, i + 1, i + 1), 1, true)
            local c = string.sub(str, i + 2, i + 2) == "=" and 0 or string.find(b64_chars, string.sub(str, i + 2, i + 2), 1, true)
            local d = string.sub(str, i + 3, i + 3) == "=" and 0 or string.find(b64_chars, string.sub(str, i + 3, i + 3), 1, true)
            if a and b then
                local n = (a - 1) * 262144 + (b - 1) * 4096 + ((c or 1) - 1) * 64 + ((d or 1) - 1)
                result[#result + 1] = string.char(math.floor(n / 65536))
                if string.sub(str, i + 2, i + 2) ~= "=" then
                    result[#result + 1] = string.char(math.floor(n / 256) % 256)
                    if string.sub(str, i + 3, i + 3) ~= "=" then
                        result[#result + 1] = string.char(n % 256)
                    end
                end
            end
            i = i + 4
        end
        return table.concat(result)
    end

    -- ══════════════════════════════════════════════
    -- HTML 处理
    -- ══════════════════════════════════════════════

    function xs.html_escape(str)
        if str == nil then return "" end
        return str
            :gsub("&", "&amp;")
            :gsub("<", "&lt;")
            :gsub(">", "&gt;")
            :gsub('"', "&quot;")
            :gsub("'", "&#39;")
    end

    function xs.html_unescape(str)
        if str == nil then return "" end
        return str
            :gsub("&amp;", "&")
            :gsub("&lt;", "<")
            :gsub("&gt;", ">")
            :gsub("&quot;", '"')
            :gsub("&#39;", "'")
    end

    function xs.strip_tags(str)
        if str == nil then return "" end
        return str:gsub("<[^>]+>", "")
    end
end

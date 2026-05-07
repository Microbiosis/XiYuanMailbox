--[[
lua5.4-compat.lua — Lua 5.5 特性在 容层Lua 5.4 环境下的兼

在 Lua 5.4 环境下运行时，require 此模块即可获得 Lua 5.5 的关键特性回填。
Lua 5.5 环境下此模块不会覆盖任何已有功能。
]]

-- string.format %b (binary integer format) — Lua 5.5 新增
-- 例: string.format("%b", 42) → "101010"
if not string.format("%b", 0) then
    local _format = string.format
    string.format = function(fmt, ...)
        local args = table.pack(...)
        local i = 0
        local wrapped = (fmt:gsub("%%b", function()
            i = i + 1
            local n = args[i]
            local t = {}
            if n == 0 then return "0" end
            while n > 0 do
                t[#t + 1] = tostring(n % 2)
                n = (n - n % 2) // 2
            end
            local s = {}
            for j = #t, 1, -1 do s[#s + 1] = t[j] end
            return table.concat(s)
        end))
        return _format(wrapped, table.unpack(args, 1, args.n))
    end
end

-- table.clear(t) — 清空表所有键值（LuaJIT / Lua 5.5）
if not table.clear then
    function table.clear(t)
        for k in pairs(t) do
            t[k] = nil
        end
        return t
    end
end

return {
    version = "1.0.0",
    provides = {
        'string.format("%b", ...)',
        "table.clear(t)",
    },
}

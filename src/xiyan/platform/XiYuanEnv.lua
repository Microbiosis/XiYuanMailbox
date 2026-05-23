--[[
XiYuanEnv.lua — 启动环境检查器 (V3.5.1: 移除 shell 降级路径, Rust 为唯一后端)
]]
local XiYuanEnv = {}
XiYuanEnv.__index = XiYuanEnv

local MIN_MAJOR, MIN_MINOR = 5, 5

function XiYuanEnv.new()
    local self = setmetatable({}, XiYuanEnv)
    self.platform = ext.platform.system.os_name()
    self.arch = ext.platform.system.arch()
    self.bits = ext.platform.system.arch_bits()
    self.issues = {}
    self.lua_version = _VERSION
    return self
end

function XiYuanEnv:check()
    self.issues = {}
    self:_check_lua_version()
    self:_check_filesystem()
    self:_report()
    return { ok = #self.issues == 0, issues = self.issues,
             platform = self.platform, arch = self.arch, bits = self.bits }
end

function XiYuanEnv:_check_lua_version()
    local maj, min = _VERSION:match("Lua (%d+)%.(%d+)")
    maj, min = tonumber(maj), tonumber(min)
    if not maj or maj < MIN_MAJOR or (maj == MIN_MAJOR and min < MIN_MINOR) then
        self:_add("lua_version", "error",
            string.format("需要 Lua >= %d.%d，当前 %s", MIN_MAJOR, MIN_MINOR, _VERSION),
            "编译安装 Lua 5.5: https://www.lua.org/download.html")
    end
end

function XiYuanEnv:_check_filesystem()
    local dirs = { "config", "data", "cache", "logs" }
    for _, d in ipairs(dirs) do
        local f = io.open(d .. "/.write_test", "w")
        if f then f:close(); os.remove(d .. "/.write_test")
        else self:_add("fs_" .. d, "warn", "目录不可写: " .. d, "mkdir -p " .. d) end
    end
end

function XiYuanEnv:_add(id, level, msg, fix)
    table.insert(self.issues, { id = id, level = level, message = msg, fix = fix })
end

function XiYuanEnv:_report()
    local errors, warns = 0, 0
    for _, issue in ipairs(self.issues) do
        if issue.level == "error" then errors = errors + 1 else warns = warns + 1 end
    end
    if errors + warns > 0 then
        io.stderr:write(string.format("\nXiYuanEnv: %d 错误, %d 警告\n", errors, warns))
        for _, issue in ipairs(self.issues) do
            io.stderr:write(string.format("  %s %s\n    修复: %s\n",
                issue.level == "error" and "[E]" or "[W]",
                issue.message, issue.fix or "N/A"))
        end
    end
end

function XiYuanEnv:get_env_summary()
    return string.format("%s-%s-%dbit Lua%s",
        self.platform, self.arch, self.bits, self.lua_version)
end

return XiYuanEnv

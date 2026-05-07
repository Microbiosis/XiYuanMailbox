--[[
XiYuanEnv.lua — 跨平台环境检查器

启动时验证 Lua 版本、系统依赖、Rust 后端可用性。
发现问题时给出平台特定的修复建议。
]]

local XiYuanEnv = {}
XiYuanEnv.__index = XiYuanEnv

-- 最低 Lua 版本要求
local MIN_MAJOR, MIN_MINOR = 5, 5

-- 平台检测（纯 Lua，无需 io.popen）
local function detect_platform_raw()
    if os.getenv("WINDIR") or os.getenv("SYSTEMROOT") then
        return "windows"
    end
    if os.getenv("ANDROID_ROOT") or os.getenv("ANDROID_DATA") then
        return "android"
    end
    if os.getenv("TERMUX_VERSION") then
        return "android"
    end
    -- macOS 检测（检查系统路径特征）
    local f = io.open("/System/Library/CoreServices/SystemVersion.plist")
    if f then f:close(); return "macos" end
    -- 默认 Linux
    return "linux"
end

-- CPU 架构检测（纯 Lua）
local function detect_arch_raw()
    local bits = string.packsize("T") * 8
    -- 尝试读取 /proc/cpuinfo (Linux/Android) 获取具体架构
    local f = io.open("/proc/cpuinfo")
    if f then
        local content = f:read("*a")
        f:close()
        if content:find("aarch64") or content:find("ARMv8") then
            return "arm64"
        elseif content:find("armv7") or content:find("ARMv7") then
            return "arm32"
        elseif content:find("riscv64") or content:find("rv64") then
            return "riscv64"
        elseif content:find("riscv32") or content:find("rv32") then
            return "riscv32"
        end
    end
    -- Windows 环境变量
    local arch = os.getenv("PROCESSOR_ARCHITECTURE")
    if arch == "AMD64" or arch == "ARM64" then
        return arch:lower()
    elseif arch == "x86" then
        return bits == 64 and "x86_64" or "x86"
    end
    -- 通过指针大小兜底
    if bits == 64 then return "x86_64" end
    return "unknown"
end

function XiYuanEnv.new()
    local self = setmetatable({}, XiYuanEnv)
    self.platform = detect_platform_raw()
    self.arch = detect_arch_raw()
    self.bits = string.packsize("T") * 8
    self.issues = {}
    self.lua_version = _VERSION
    return self
end

--- 执行完整检查，返回 { ok = bool, issues = {...} }
function XiYuanEnv:check()
    self.issues = {}
    self:_check_lua_version()
    self:_check_rust_backend()
    self:_check_filesystem()
    self:_check_memory()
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
            self:_install_lua_help())
    end
end

function XiYuanEnv:_check_rust_backend()
    local ok = pcall(require, "xiyuan_core")
    if not ok then
        -- 尝试加载预编译的 .so/.dll
        local ext = self.platform == "windows" and ".dll"
                or (self.platform == "macos" and ".dylib" or ".so")
        local lib = "rust/target/release/libxiyuan_core" .. ext
        local f = io.open(lib)
        if f then
            f:close()
            self:_add("rust_lib", "warn",
                "Rust 后端已编译但未加载，检查 LUA_CPATH",
                string.format("export LUA_CPATH=\"%s/?.so;;\"", lib:match("^(.*)/")))
        else
            self:_add("rust_lib", "warn",
                "Rust 后端未编译，运行 'cd rust && cargo build --release'",
                "cd rust && cargo build --release")
        end
    end
end

function XiYuanEnv:_check_filesystem()
    -- 检查关键目录是否可写
    local dirs = { "config", "data", "cache", "logs" }
    for _, d in ipairs(dirs) do
        local f = io.open(d .. "/.write_test", "w")
        if f then
            f:close()
            os.remove(d .. "/.write_test")
        else
            self:_add("fs_" .. d, "warn",
                "目录不可写: " .. d,
                "mkdir -p " .. d .. " && chmod 755 " .. d)
        end
    end
end

function XiYuanEnv:_check_memory()
    local kb = collectgarbage and collectgarbage("count") or 0
    if kb > 102400 then  -- > 100 MB
        self:_add("memory", "warn",
            string.format("Lua 内存使用偏高: %.1f MB", kb / 1024),
            "检查是否有未释放的大对象，或调用 collectgarbage()")
    end
end

function XiYuanEnv:_add(id, level, msg, fix)
    table.insert(self.issues, { id = id, level = level, message = msg, fix = fix })
end

function XiYuanEnv:_install_lua_help()
    if self.platform == "linux" then
        return "sudo apt install lua5.5  (Debian/Ubuntu)\n" ..
               "sudo dnf install lua     (Fedora)\n" ..
               "sudo pacman -S lua        (Arch)"
    elseif self.platform == "macos" then
        return "brew install lua"
    elseif self.platform == "windows" then
        return "scoop install lua\n" ..
               "或从 https://luabinaries.sourceforge.net/ 下载"
    elseif self.platform == "android" then
        return "pkg install lua  (Termux)"
    end
    return "从 https://www.lua.org/download.html 编译安装"
end

function XiYuanEnv:_report()
    local errors = 0
    local warns = 0
    for _, issue in ipairs(self.issues) do
        local tag = issue.level == "error" and "[错误]" or "[警告]"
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

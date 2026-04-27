--========================================
-- install 命令
-- 安装汐源邮箱依赖
--========================================

local _M = {}

-- 引入公共工具模块
local platform = require("utils.platform")

--========================================
-- 模块常量
--========================================

local REQUIRED_DEPS = {
    {name = "socket", display = "LuaSocket", rock = "luasocket"},
    {name = "ssl", display = "LuaSec", rock = "luasec"},
    {name = "lfs", display = "LuaFileSystem", rock = "luafilesystem"},
    {name = "openssl", display = "lua-openssl", rock = "lua-openssl"},
}

--========================================
-- 私有函数
--========================================

--- 检查 LuaRocks 是否可用
--- @return boolean 是否可用
local function has_luarocks()
    return platform.execute_quiet("luarocks --version") == 0
end

--- 安装指定 Rock 包
--- @param name string 包名称
--- @return boolean 是否成功
local function install_rock(name)
    return platform.execute_quiet("luarocks install " .. name)
end

--- 显示安装指南
local function show_install_guide()
    local os_type = platform.get_os()

    print("[!] 未检测到 LuaRocks")
    print("")
    print("请先安装 LuaRocks:")
    print("")

    if os_type == "macos" then
        print("  brew install luarocks")
    elseif os_type == "linux" then
        print("  # Ubuntu/Debian")
        print("  sudo apt install luarocks")
        print("")
        print("  # Fedora/RHEL")
        print("  sudo dnf install luarocks")
    elseif os_type == "windows" then
        print("  # 使用 Scoop")
        print("  scoop install luarocks")
        print("")
        print("  # 或访问 https://luarocks.org/ 下载安装程序")
    else
        print("  请访问: https://luarocks.org/")
    end
end

--- 安装依赖并记录结果
--- @param deps table 依赖列表
--- @param label string 标签
--- @param success number 成功计数
--- @param failed number 失败计数
--- @return number, number 更新后的成功/失败计数
local function install_deps(deps, label, success, failed)
    print(label .. ":")
    for _, dep in ipairs(deps) do
        io.write("  安装 " .. dep.display .. "... ")
        if install_rock(dep.rock) then
            print("✓")
            success = success + 1
        else
            print("✗")
            failed = failed + 1
        end
    end
    return success, failed
end

--========================================
-- 公共函数
--========================================

--- 运行安装命令
--- @param project_root string 项目根目录
--- @return boolean 是否全部安装成功
function _M.run(_)
    if not has_luarocks() then
        show_install_guide()
        os.exit(1)
    end

    print("[*] 安装依赖 / Installing dependencies...")
    print("")

    local success, failed = 0, 0

    -- 安装必需依赖
    success, failed = install_deps(REQUIRED_DEPS, "必需依赖 / Required:", success, failed)

    -- 安装可选依赖
    print("")
    print("可选依赖 / Optional:")

    io.write("  安装 lua-cjson... ")
    if install_rock("lua-cjson") then
        print("✓")
        success = success + 1
    else
        io.write("✗，尝试 dkjson... ")
        if install_rock("dkjson") then
            print("✓")
            success = success + 1
        else
            print("✗")
            failed = failed + 1
        end
    end

    print("")
    print(string.format("[*] 完成: %d 成功, %d 失败", success, failed))

    return failed == 0
end

return _M

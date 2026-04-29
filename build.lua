#!/usr/bin/env lua
---
--- 汐源邮箱 Beta 版本构建脚本
--- 用于构建、打包和发布 Beta 版本
---

-- 尝试加载 LuaFileSystem，如果不可用则使用纯 Lua 实现
local lfs = nil
local ok, lfs_module = pcall(require, "lfs")
if ok then
    lfs = lfs_module
else
    -- 纯 Lua 实现的简化版 lfs
    lfs = {
        mkdir_called = {},
        mkdir = function(path)
            if not lfs.mkdir_called[path] then
                os.execute("mkdir -p " .. path)
                lfs.mkdir_called[path] = true
            end
            return true
        end,
        rmdir = function(path)
            os.execute("rm -rf " .. path)
            return true
        end,
        attributes = function(path)
            -- 使用 shell 命令获取文件属性
            local stat_cmd = "stat -c '%Y %s' '" .. path .. "' 2>/dev/null"
            local handle = io.popen(stat_cmd)
            if handle then
                local result = handle:read("*a")
                handle:close()
                if result and result ~= "" then
                    local mtime, size = result:match("(%d+)%s+(%d+)")
                    if mtime and size then
                        -- 检查是否为目录
                        local test_cmd = "[ -d '" .. path .. "' ] && echo 'dir' || echo 'file'"
                        local test_handle = io.popen(test_cmd)
                        local test_result = test_handle and test_handle:read("*a") or nil
                        if test_handle then test_handle:close() end
                        local mode = test_result and test_result:match("dir") and "directory" or "file"
                        return {
                            mode = mode,
                            size = tonumber(size) or 0,
                            modification = tonumber(mtime) or 0
                        }
                    end
                end
            end
            return nil
        end,
        dir = function(path)
            local handle = io.popen("ls -1 '" .. path .. "' 2>/dev/null")
            if handle then
                local entries = {}
                for line in handle:lines() do
                    table.insert(entries, line)
                end
                handle:close()
                local i = 0
                return function()
                    i = i + 1
                    return entries[i]
                end
            end
            return function() return nil end
        end
    }
end

-- ============================================
-- 配置
-- ============================================

local config = {
    version = "2.0.0-rc1",
    name = "xiyuan-mailbox",
    description = "汐源邮箱 - 安全可靠的电子邮件客户端",
    author = "Xiyuan Team",
    license = "MIT",
    platforms = {
        { name = "linux-x64", arch = "x86_64-linux-gnu" },
        { name = "macos-universal", arch = "universal-darwin" },
        { name = "windows-x64", arch = "x86_64-mingw32" },
    },
    source_dir = ".",
    output_dir = "releases",
    include_patterns = {
        "src/**/*.lua",
        "ext/**/*.c",
        "ext/**/*.h",
        "ext/Makefile",
        "docs/**/*.md",
        "tests/**/*.lua",
        "README.md",
        "LICENSE",
    },
    exclude_patterns = {
        ".git/**",
        "releases/**",
        "legacy/**",
        "**/.DS_Store",
        "**/*.o",
        "**/*.so",
        "**/*.dll",
        "**/*.a",
    },
}

-- ============================================
-- 工具函数
-- ============================================

local function log(msg)
    print(string.format("[BUILD] %s", msg))
end

local function error_exit(msg)
    print(string.format("[ERROR] %s", msg))
    os.exit(1)
end

local function shell(cmd)
    local handle = io.popen(cmd)
    local result = handle:read("*a")
    handle:close()
    return result:gsub("%s+$", "")
end

local function file_exists(path)
    local f = io.open(path, "r")
    if f then
        f:close()
        return true
    end
    return false
end

local function copy_file(src, dst)
    local src_f = io.open(src, "rb")
    if not src_f then
        return false, "无法打开源文件: " .. src
    end

    local dst_f = io.open(dst, "wb")
    if not dst_f then
        src_f:close()
        return false, "无法创建目标文件: " .. dst
    end

    while true do
        local data = src_f:read(8192)
        if not data then break end
        dst_f:write(data)
    end

    src_f:close()
    dst_f:close()
    return true
end

local function copy_dir(src, dst)
    lfs.mkdir(dst)
    for entry in lfs.dir(src) do
        if entry ~= "." and entry ~= ".." then
            local src_path = src .. "/" .. entry
            local dst_path = dst .. "/" .. entry
            local attr = lfs.attributes(src_path)
            if attr.mode == "directory" then
                copy_dir(src_path, dst_path)
            else
                local ok, err = copy_file(src_path, dst_path)
                if not ok then
                    return false, err
                end
            end
        end
    end
    return true
end

local function remove_dir(path)
    for entry in lfs.dir(path) do
        if entry ~= "." and entry ~= ".." then
            local full_path = path .. "/" .. entry
            local attr = lfs.attributes(full_path)
            if attr.mode == "directory" then
                remove_dir(full_path)
            else
                os.remove(full_path)
            end
        end
    end
    lfs.rmdir(path)
end

local function match_pattern(path, patterns)
    -- 移除开头的 ./
    local clean_path = path:gsub("^%./", "")

    for _, pattern in ipairs(patterns) do
        -- glob 模式转换为 Lua 正则
        -- 核心问题：glob 的 ** 应该匹配零个或多个目录段

        -- 将 pattern 转换为多个可能的正则表达式
        -- 例如：src/**/*.lua 应该匹配：
        --   - src/file.lua (零个中间目录)
        --   - src/a/file.lua (一个中间目录)
        --   - src/a/b/file.lua (多个中间目录)

        -- 基本转换
        local p = pattern
            :gsub("%.", "%%.")  -- 转义 .
            :gsub("%*%*%/", "DIRSLASH")  -- **/ 标记
            :gsub("/%*%*", "SLASHDIRS")  -- /** 标记
            :gsub("%*%*", "DIRS")        -- 剩余的 **
            :gsub("%*", "[^/]*")         -- * 转换为 [^/]*

        -- 生成多种正则模式
        local function gen_patterns(p)
            local result = {}
            -- 原模式（贪婪）
            table.insert(result, p)

            -- 去掉 DIRSLASH 中的一个路径段（允许更少目录）
            local p2 = p:gsub("DIRSLASH", "[^/]*/")
            if p2 ~= p then table.insert(result, p2) end

            -- 允许零个中间目录的情况
            local p3 = p
                :gsub("DIRS", "")          -- 去掉 DIRS
                :gsub("DIRSLASH", "")     -- 去掉 DIRSLASH
                :gsub("SLASHDIRS", "")    -- 去掉 SLASHDIRS
            if p3 ~= p then table.insert(result, p3) end

            -- 进一步简化：去掉一个目录层
            local p4 = p3:gsub("([^/]-)/[^/]*$", "")
            if p4 ~= p3 and p4 ~= "" then table.insert(result, p4) end

            return result
        end

        local regex_patterns = gen_patterns(p)

        -- 尝试匹配
        for _, rp in ipairs(regex_patterns) do
            if clean_path:match("^" .. rp .. "$") then return true end
            if clean_path:match(rp) then return true end
            if path:match("^" .. rp .. "$") then return true end
            if path:match(rp) then return true end
        end
    end
    return false
end

-- ============================================
-- 构建步骤
-- ============================================

local function clean()
    log("清理构建目录...")
    if lfs.attributes(config.output_dir) then
        remove_dir(config.output_dir)
    end
    log("清理完成")
end

local function check_dependencies()
    log("检查依赖...")

    -- 检查 Lua
    local lua_version = shell("lua5.5 -e 'print(_VERSION)'")
    log("Lua 版本: " .. lua_version)

    -- 检查 GCC
    if file_exists("/usr/bin/gcc") then
        local gcc_version = shell("gcc --version | head -1")
        log("GCC: " .. gcc_version)
    else
        log("警告: 未找到 GCC，C 扩展将无法编译")
    end

    -- 检查 OpenSSL
    if file_exists("/usr/include/openssl/ssl.h") then
        log("OpenSSL: 已安装")
    else
        log("警告: 未找到 OpenSSL 开发头文件")
    end

    log("依赖检查完成")
end

local function compile_extensions(platform)
    log(string.format("编译 C 扩展 (平台: %s)...", platform.name))

    -- 检查 Makefile
    if not file_exists("ext/Makefile") then
        log("警告: ext/Makefile 不存在，跳过编译")
        return false
    end

    -- 尝试编译
    local make_cmd = "cd ext && make PLATFORM=" .. platform.arch .. " 2>&1"
    local result = shell(make_cmd)

    if result:match("error") or result:match("Error") then
        log("警告: 编译失败 - " .. result)
        return false
    end

    log("编译完成")
    return true
end

local function run_tests()
    log("运行测试...")

    if not file_exists("tests/run.lua") then
        log("警告: 测试文件不存在，跳过测试")
        return true
    end

    local result = shell("lua tests/run.lua 2>&1")

    if result:match("失败.*[1-9]") or result:match("failed.*[1-9]") then
        log("警告: 部分测试失败")
        return false
    end

    log("测试通过")
    return true
end

local function run_benchmark()
    log("运行性能基准测试...")

    if not file_exists("tests/benchmark.lua") then
        log("警告: 基准测试文件不存在")
        return true
    end

    local result = shell("lua tests/benchmark.lua 2>&1")

    if result:match("错误.*[1-9]") then
        log("警告: 基准测试有错误")
        return false
    end

    log("基准测试完成")
    return true
end

local function collect_files()
    log("收集项目文件...")

    -- 使用 shell find 命令收集文件（更可靠）
    local files = {}

    -- 为每个包含模式运行 find 命令
    for _, pattern in ipairs(config.include_patterns) do
        -- 将 glob 模式转换为 find 路径
        -- src/**/*.lua -> 在 src/ 目录下查找 *.lua 文件
        -- README.md -> 直接查找

        local find_path = pattern
        if pattern:match("%*%*") then
            -- 处理 ** 模式：移除 ** 但保留目录结构
            -- src/**/*.lua -> src/*.lua (find 会递归)
            find_path = pattern
                :gsub("%*%*%/", "*/")  -- **/ -> */
                :gsub("%/ %*%*", "/*") -- /** -> /*
                :gsub("%*%*", "")     -- 剩余的 ** 移除
        end

        -- 提取目录和文件模式
        local dir = find_path:match("^([^%*]+)") or "."
        local file_pattern = "*"

        -- 从模式中提取文件名部分（包含 *）
        local last_slash = find_path:match("^.*()/") or 0
        if last_slash > 0 then
            file_pattern = find_path:sub(last_slash + 1)
        else
            file_pattern = find_path
        end

        -- 处理不包含 * 的模式（如 ext/Makefile）
        if not file_pattern:match("%*") then
            if file_pattern:match("%.") then
                -- 有扩展名，直接作为文件查找
                file_pattern = file_pattern
            else
                -- 目录名，查找所有文件
                file_pattern = "*"
            end
        end

        if file_pattern == "." or file_pattern == "" then
            file_pattern = "*"
        end

        -- 修复目录路径（移除多余的 /）
        dir = dir:gsub("//+", "/")

        -- 使用 find 命令
        local find_cmd = string.format("find %s -type f -name '%s' 2>/dev/null | grep -v '.git/' | grep -v 'releases/' | grep -v 'legacy/'",
            dir, file_pattern)

        local result = shell(find_cmd)
        if result and result ~= "" then
            for ln in result:gmatch("[^\n]+") do
                -- 移除 ./ 前缀
                local fp = ln:gsub("^%./", "")
                -- 检查是否已添加且不在排除列表中
                local excluded = false
                for _, excl in ipairs(config.exclude_patterns) do
                    local excl_pattern = excl:gsub("%*%*", ".*"):gsub("%*", "[^/]*")
                    if fp:match(excl_pattern) then
                        excluded = true
                        break
                    end
                end
                if not excluded then
                    table.insert(files, "./" .. fp)
                end
            end
        end
    end

    -- 去重
    local seen = {}
    local unique_files = {}
    for _, f in ipairs(files) do
        if not seen[f] then
            seen[f] = true
            table.insert(unique_files, f)
        end
    end

    log(string.format("收集到 %d 个文件", #unique_files))
    return unique_files
end

local function build_package(platform)
    log(string.format("构建安装包 (平台: %s)...", platform.name))

    local pkg_name = string.format("%s-%s-%s.tar.gz",
        config.name, config.version, platform.name)
    local pkg_path = config.output_dir .. "/" .. pkg_name

    -- 创建输出目录
    lfs.mkdir(config.output_dir)

    -- 创建临时目录
    local tmp_dir = config.output_dir .. "/tmp-" .. platform.name
    if lfs.attributes(tmp_dir) then
        remove_dir(tmp_dir)
    end
    lfs.mkdir(tmp_dir)

    -- 复制文件到临时目录
    local files = collect_files()
    for _, file in ipairs(files) do
        local rel_path = file:sub(2)  -- 去掉开头的 /
        local dst_path = tmp_dir .. "/" .. rel_path

        -- 创建目标目录
        local dst_dir = dst_path:match("^(.+)/[^/]+$")
        if dst_dir then
            lfs.mkdir(dst_dir)
        end

        copy_file(file, dst_path)
    end

    -- 创建版本信息
    local version_file = io.open(tmp_dir .. "/VERSION", "w")
    version_file:write(string.format("VERSION=%s\n", config.version))
    version_file:write(string.format("BUILD_DATE=%s\n", os.date("%Y-%m-%d %H:%M:%S")))
    version_file:write(string.format("PLATFORM=%s\n", platform.name))
    version_file:close()

    -- 创建安装脚本
    local install_script = [[#!/bin/bash
# 汐源邮箱安装脚本

set -e

VERSION="]] .. config.version .. [["
PREFIX="${PREFIX:-/usr/local}"

echo "正在安装汐源邮箱 v${VERSION}..."

# 创建目录
mkdir -p "${PREFIX}/lib/xiyuan"
mkdir -p "${PREFIX}/bin"
mkdir -p "${PREFIX}/share/doc/xiyuan"

# 复制文件
cp -r src/* "${PREFIX}/lib/xiyuan/"
cp -r ext/*.so "${PREFIX}/lib/xiyuan/" 2>/dev/null || true
cp -r docs "${PREFIX}/share/doc/xiyuan/"

# 创建启动脚本
cat > "${PREFIX}/bin/xiyuan" << 'SCRIPT'
#!/bin/bash
export LUA_PATH="/usr/local/lib/xiyuan/?.lua;/usr/local/lib/xiyuan/?/init.lua;;"
exec lua /usr/local/lib/xiyuan/init.lua "$@"
SCRIPT
chmod +x "${PREFIX}/bin/xiyuan"

echo "安装完成！"
echo "运行 'xiyuan' 启动汐源邮箱"
]]
    local install_file = io.open(tmp_dir .. "/install.sh", "w")
    install_file:write(install_script)
    install_file:close()

    -- 创建 tar.gz 包
    log("创建安装包...")
    local tar_cmd = string.format(
        "cd %s && tar -czf %s -C tmp-%s . && rm -rf tmp-%s",
        config.output_dir, pkg_name, platform.name, platform.name
    )
    shell(tar_cmd)

    log(string.format("安装包已创建: %s", pkg_path))
    return pkg_path
end

local function build_all_packages()
    log("开始构建所有平台安装包...")

    local packages = {}
    for _, platform in ipairs(config.platforms) do
        local ok, pkg = pcall(function()
            return build_package(platform)
        end)
        if ok and pkg then
            table.insert(packages, pkg)
        end
    end

    log(string.format("构建完成，共 %d 个安装包", #packages))
    return packages
end

local function generate_checksums()
    log("生成校验和...")

    local checksums = {}
    for entry in lfs.dir(config.output_dir) do
        if entry:match("%.tar%.gz$") then
            local file_path = config.output_dir .. "/" .. entry
            local md5 = shell(string.format("md5sum %s | cut -d' ' -f1", file_path))
            local sha256 = shell(string.format("sha256sum %s | cut -d' ' -f1", file_path))
            checksums[entry] = {
                md5 = md5,
                sha256 = sha256,
            }
        end
    end

    -- 写入校验和文件
    local sum_file = io.open(config.output_dir .. "/SHA256SUMS", "w")
    for file, sums in pairs(checksums) do
        sum_file:write(string.format("%s  %s\n", sums.sha256, file))
    end
    sum_file:close()

    log("校验和已生成")
end

local function generate_release_notes()
    log("生成发布说明...")

    local release_file = io.open(config.output_dir .. "/RELEASE_NOTES.md", "w")

    release_file:write(string.format([[# 汐源邮箱 %s 发布说明

## 版本信息

- **版本**: %s
- **发布日期**: %s
- **许可证**: %s

## 简介

%s 是一款基于 Lua 5.5 的现代电子邮件客户端，具有以下特点：

- 跨平台支持 (Linux / macOS / Windows)
- 简洁高效的终端界面 (TUI)
- 功能完整的桌面界面 (Desktop)
- 安全可靠的邮件同步
- 支持 IMAP / SMTP / POP3 协议
- OAuth 认证支持
- 本地邮件缓存
- 强大的搜索功能
- 隐私保护（追踪器阻止、钓鱼检测）

## 系统要求

| 组件 | 要求 |
|------|------|
| Lua | 5.4+ 或 LuaJIT |
| OpenSSL | 1.1.0+ |
| 内存 | 最低 512MB，推荐 2GB+ |
| 磁盘 | 500MB 可用空间 |

## 安装说明

### Linux / macOS

```bash
# 解压安装包
tar -xzf xiyuan-mailbox-%s-linux-x64.tar.gz

# 运行安装脚本
./install.sh

# 或者手动安装
sudo cp -r src/* /usr/local/lib/xiyuan/
sudo ln -s /usr/local/lib/xiyuan/init.lua /usr/local/bin/xiyuan
```

### Windows

```powershell
# 使用 Git Bash 或 WSL
tar -xzf xiyuan-mailbox-%s-windows-x64.tar.gz
./install.sh
```

## 主要更新

### 核心引擎层
- 配置管理（TOML/JSON/YAML）
- 多级别日志系统
- 事件总线（发布订阅）
- 统一错误处理
- 线程池支持
- MIME 类型处理
- 加密工具（MD5/SHA/HMAC）
- URL 编解码

### 协议服务层
- IMAP4rev1 完整实现
- SMTP 发送支持
- POP3 支持
- OAuth 2.0 认证

### 数据存储层
- Maildir 本地存储
- LRU 缓存
- 全文索引
- SQLite 数据库

### 界面层
- 终端界面（TUI）
- 桌面界面（GTK/Qt 风格）
- 深色/浅色主题
- Proton Mail 风格

### C/C++ 扩展
- Socket 网络库
- JSON 解析器
- POSIX 正则表达式
- 文件系统操作
- TLS 加密

## 已知问题

- 性能基准测试中 bit32 模块依赖（需安装 LuaBitOp）
- 部分 OAuth 提供商可能需要额外的配置

## 下载文件

| 文件名 | 平台 | 说明 |
|--------|------|------|
]], config.version, config.version, os.date("%Y-%m-%d"), config.license, config.description, config.version, config.version))

    -- 列出文件
    for entry in lfs.dir(config.output_dir) do
        if entry:match("%.tar%.gz$") then
            local file_path = config.output_dir .. "/" .. entry
            local size = lfs.attributes(file_path).size
            local size_str
            if size > 1024 * 1024 then
                size_str = string.format("%.1f MB", size / 1024 / 1024)
            else
                size_str = string.format("%.1f KB", size / 1024)
            end
            release_file:write(string.format("| %s | - | %s |\n", entry, size_str))
        end
    end

    release_file:write(string.format([[

## 联系我们

- 官方网站: https://xiyuan.io
- 问题反馈: https://github.com/xiyuan/xiyuan-mailbox/issues
- 社区论坛: https://community.xiyuan.io

---

*此版本为 Beta 测试版，可能存在不稳定情况。欢迎提交问题反馈！*
]]))

    release_file:close()
    log("发布说明已生成")
end

-- ============================================
-- 主函数
-- ============================================

local function main(args)
    print(string.rep("=", 60))
    print("  汐源邮箱 Beta 构建工具")
    print(string.rep("=", 60))
    print("")

    -- 解析参数
    local target = "all"
    local skip_tests = false
    local skip_benchmark = false

    for i, arg in ipairs(args) do
        if arg == "--clean" or arg == "-c" then
            clean()
            return
        elseif arg == "--test" or arg == "-t" then
            target = "test"
        elseif arg == "--benchmark" or arg == "-b" then
            target = "benchmark"
        elseif arg == "--skip-tests" then
            skip_tests = true
        elseif arg == "--skip-benchmark" then
            skip_benchmark = true
        elseif arg == "--help" or arg == "-h" then
            print("用法: lua build.lua [选项]")
            print("")
            print("选项:")
            print("  --clean           清理构建目录")
            print("  --test            仅运行测试")
            print("  --benchmark       仅运行基准测试")
            print("  --skip-tests      构建时跳过测试")
            print("  --skip-benchmark  构建时跳过基准测试")
            print("  --help, -h        显示帮助")
            return
        end
    end

    -- 执行目标
    if target == "test" then
        run_tests()
    elseif target == "benchmark" then
        run_benchmark()
    else
        check_dependencies()

        if not skip_tests then
            if not run_tests() then
                log("警告: 测试未完全通过，继续构建...")
            end
        else
            log("跳过测试")
        end

        if not skip_benchmark then
            run_benchmark()
        else
            log("跳过基准测试")
        end

        build_all_packages()
        generate_checksums()
        generate_release_notes()

        print("")
        print(string.rep("=", 60))
        print("  构建完成!")
        print(string.rep("=", 60))
        print("")
        print("输出目录: " .. config.output_dir)
        print("版本: " .. config.version)
    end
end

-- 运行
main(arg)

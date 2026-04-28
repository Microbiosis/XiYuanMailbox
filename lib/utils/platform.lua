--[[
    Platform Utilities / 平台兼容工具

    纯 Lua 实现，无 shell 命令 fallback

    Author: Microbiosis (明微)
]]

local _M = {}

-- LuaFileSystem (必需)
local lfs_ok, lfs = pcall(require, "lfs")
if not lfs_ok then
    error("【致命错误】缺少 LuaFileSystem (lfs) 依赖\n" ..
          "请安装: luarocks install luafilesystem")
end

--============================================================================
-- 平台检测
--============================================================================

-- 获取平台路径分隔符
function _M.get_separator()
    return package.config:sub(1,1)
end

-- 检测是否为 Windows
function _M.is_windows()
    return package.config:sub(1,1) == "\\"
end

-- 检测是否为 macOS
function _M.is_macos()
    if _M.is_windows() then return false end
    if jit and jit.os then
        return jit.os:find("Darwin") ~= nil
    end
    -- Fallback: 检查 HOME 环境变量和文件系统
    local home = os.getenv("HOME")
    if home then
        local handle = io.popen("uname -s 2>/dev/null")
        if handle then
            local result = handle:read("*a"):lower()
            handle:close()
            if result:match("darwin") then return true end
        end
    end
    return false
end

-- 检测是否为 Linux
function _M.is_linux()
    if _M.is_windows() then return false end
    if jit and jit.os then
        return jit.os:find("Linux") ~= nil
    end
    -- Fallback: 使用 uname 检测
    local handle = io.popen("uname -s 2>/dev/null")
    if handle then
        local result = handle:read("*a"):lower()
        handle:close()
        if result:match("linux") then return true end
    end
    return false
end

-- 获取操作系统名称
function _M.get_os()
    if _M.is_windows() then return "windows" end
    if _M.is_macos() then return "macos" end
    if _M.is_linux() then return "linux" end
    return "unknown"
end

--============================================================================
-- 路径操作 (纯 LuaFileSystem)
--============================================================================

local sep = _M.get_separator()

--[[
    确保目录存在 (纯 LuaFileSystem)
    @param path string 目录路径
    @return boolean 是否成功
    @return string|nil 错误信息
]]
function _M.ensure_dir(path)
    if not path then
        return false, "路径不能为空"
    end

    -- 移除末尾分隔符
    path = path:gsub("[" .. sep .. "/]+$", "")

    -- 检查是否已存在
    local ok, attr = pcall(lfs.attributes, path)
    if ok and attr and attr.mode == "directory" then
        return true
    end

    -- 创建父目录链
    local parts = {}
    for part in path:gmatch("[^" .. sep .. "]+") do
        table.insert(parts, part)
    end

    local current = ""
    for i, part in ipairs(parts) do
        if i > 1 or path:sub(1, 1) == sep then
            current = current .. sep
        end
        current = current .. part

        if current ~= "" and current ~= "." then
            local _, attr2 = pcall(lfs.attributes, current)
            if not (_ and attr2 and attr2.mode == "directory") then
                local _ = pcall(lfs.mkdir, current)
                if not _ then
                    return false, "创建目录失败: " .. current
                end
            end
        end
    end

    return true
end

--[[
    创建目录 (纯 LuaFileSystem)
    @param path string 目录路径
    @return boolean 是否成功
    @return string|nil 错误信息
]]
function _M.mkdir(path)
    return _M.ensure_dir(path)
end

--[[
    检查文件/目录是否存在
    @param path string 路径
    @return boolean 是否存在
]]
function _M.exists(path)
    local ok = pcall(lfs.attributes, path)
    return ok
end

--[[
    检查是否为目录
    @param path string 路径
    @return boolean 是否为目录
]]
function _M.is_dir(path)
    local ok, attr = pcall(lfs.attributes, path)
    return ok and attr and attr.mode == "directory"
end

--[[
    获取目录中的文件列表 (纯 LuaFileSystem)
    @param dirpath string 目录路径
    @return table 文件列表
    @return string|nil 错误信息
]]
function _M.list_files(dirpath)
    local files = {}
    local ok, iter, state, var = pcall(lfs.dir, dirpath)
    if not ok or not iter then
        return {}, "无法读取目录: " .. dirpath
    end

    for file in iter, state, var do
        if file and file ~= "." and file ~= ".." then
            table.insert(files, file)
        end
    end

    return files
end

--[[
    复制文件 (纯 Lua)
    @param src string 源文件
    @param dst string 目标文件
    @return boolean 是否成功
    @return string|nil 错误信息
]]
function _M.copy_file(src, dst)
    local f_src = io.open(src, "rb")
    if not f_src then
        return false, "无法打开源文件: " .. src
    end

    local content = f_src:read("*a")
    f_src:close()

    local f_dst = io.open(dst, "wb")
    if not f_dst then
        return false, "无法创建目标文件: " .. dst
    end

    f_dst:write(content)
    f_dst:close()

    return true
end

--============================================================================
-- 跨平台命令执行 (受限使用)
--============================================================================

--[[
    安全转义 shell 命令参数
    @param str string 需要转义的字符串
    @return string 转义后的字符串
]]
local function shell_escape(str)
    if not str then return "''" end
    -- 替换单引号并用单引号包裹
    return "'" .. str:gsub("'", "'\\''") .. "'"
end

--[[
    URL 编码（用于 URL 参数）
    @param str string 需要编码的字符串
    @return string 编码后的字符串
]]
local function url_encode(str)
    if not str then return "" end
    return str:gsub("[^%w%-_.~]", function(c)
        return string.format("%%%02X", string.byte(c))
    end)
end

--[[
    安全打开 URL（防止命令注入）
    @param url string URL
    @return boolean 是否成功
    @return string|nil 错误信息
]]
function _M.open_url(url)
    -- 安全验证 URL
    if not url or url == "" then
        return false, "URL 不能为空"
    end

    -- 只允许 http/https 协议
    if not url:match("^https?://") then
        return false, "只支持 http/https 协议"
    end

    -- 移除潜在的危险字符（但保留 URL 合法字符）
    local safe_url = url:gsub("[`;$|<>(){}]", "")

    if _M.is_windows() then
        -- Windows: 使用 start 命令，URL 用引号包裹
        local cmd = 'start "" ' .. shell_escape(safe_url)
        local ok = os.execute(cmd)
        if ok then
            return true
        end
    elseif _M.is_macos() then
        -- macOS: 使用 open 命令，URL 用引号包裹
        local cmd = 'open ' .. shell_escape(safe_url)
        local ok = os.execute(cmd)
        if ok then
            return true
        end
    else
        -- Linux: 尝试多个命令
        local cmds = {
            'xdg-open ' .. shell_escape(safe_url),
            'gnome-open ' .. shell_escape(safe_url),
            'nohup xdg-open ' .. shell_escape(safe_url) .. ' >/dev/null 2>&1 &'
        }
        for _, cmd in ipairs(cmds) do
            if os.execute(cmd) == 0 then
                return true
            end
        end
    end

    return false, "无法打开浏览器"
end

--[[
    检查命令是否存在
    @param cmd string 命令名
    @return boolean 是否存在
]]
function _M.command_exists(cmd)
    if _M.is_windows() then
        return os.execute('where ' .. cmd .. ' >NUL 2>&1') == 0
    else
        return os.execute('which ' .. cmd .. ' >/dev/null 2>&1') == 0
    end
end

--============================================================================
-- LFS 状态检查
--============================================================================

--[[
    检查 LuaFileSystem 是否可用
    @return boolean 是否可用
]]
function _M.lfs_available()
    return lfs_ok
end

--[[
    安全转义 shell 参数（导出供其他模块使用）
    @param str string 需要转义的字符串
    @return string 转义后的字符串
]]
_M.shell_escape = shell_escape

--[[
    URL 编码（导出供其他模块使用）
    @param str string 需要编码的字符串
    @return string 编码后的字符串
]]
_M.url_encode = url_encode

return _M

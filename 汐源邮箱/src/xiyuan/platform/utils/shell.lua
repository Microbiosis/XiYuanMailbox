--[[
    Shell命令工具
    跨平台Shell命令执行封装

    Author: 汐源邮箱团队
    Version: 1.0.0
]]
local _M = {}
-- Windows平台标识
local is_windows = package.config:sub(1,1) == "\\"
-- LuaFileSystem / Lua文件系统
local ok, lfs = pcall(require, "lfs")
if not ok then
    lfs = nil
end
--[[
    执行Shell命令
    @param cmd string 命令
    @param options table 选项
    @return number, string, string 退出码, 标准输出, 错误输出
]]
function _M.exec(cmd, options)
    options = options or {}

    if options.shell == nil then
        options.shell = true
    end

    local full_cmd

    if is_windows then
        full_cmd = "cmd /c " .. cmd
    else
        if options.shell then
            full_cmd = "/bin/sh -c " .. "'" .. cmd:gsub("'", "'\\''") .. "'"
        else
            full_cmd = cmd
        end
    end

    if options.capture_output == false then
        -- 不捕获输出
        local result = os.execute(full_cmd)
        return result, "", ""
    end

    -- 捕获输出
    local f
    if is_windows then
        f = io.popen(full_cmd .. " 2>&1")
    else
        f = io.popen(full_cmd)
    end

    if not f then
        return 1, "", "无法执行命令"
    end

    local result_output = f:read("*a")
    f:close()

    -- 获取退出码
    local exit_code = os.execute(full_cmd)

    return exit_code, result_output, ""
end
--[[
    同步执行命令并获取结果
    @param cmd string 命令
    @return boolean, string, number 成功标志, 输出, 退出码
]]
function _M.run(cmd)
    local f
    if is_windows then
        f = io.popen(cmd .. " 2>&1")
    else
        f = io.popen(cmd .. " 2>&1")
    end

    if not f then
        return false, "", -1
    end

    local output = f:read("*a")
    f:close()

    -- 获取退出码
    local exit_code = os.execute(cmd)

    return exit_code == 0, output, exit_code
end
--[[
    执行命令（带超时）
    @param cmd string 命令
    @param timeout number 超时时间（秒）
    @return boolean, string, number 成功标志, 输出, 退出码
]]
function _M.exec_timeout(cmd, timeout)
    timeout = timeout or 30

    -- 使用后台执行 + 进程检查
    local pid_file = "/tmp/shell_exec_" .. os.time() .. "_" .. math.random(1000, 9999) .. ".pid"
    if is_windows then
        pid_file = os.getenv("TEMP") .. "\\shell_exec_" .. os.time() .. "_" .. math.random(1000, 9999) .. ".pid"
    end

    local wrapper_cmd
    if is_windows then
        wrapper_cmd = string.format(
            'start /b /wait cmd /c "%s > %s 2>&1 && echo %%ERRORLEVEL%% >> %s"',
            cmd, pid_file, pid_file
        )
    else
        wrapper_cmd = string.format(
            "(%s > %s 2>&1; echo $? >> %s) &",
            cmd, pid_file, pid_file
        )
    end

    os.execute(wrapper_cmd)

    -- 等待文件出现或超时
    local start_time = os.time()
    while os.difftime(os.time(), start_time) < timeout do
        local f = io.open(pid_file, "r")
        if f then
            local content = f:read("*a")
            f:close()
            os.remove(pid_file)

            -- 解析退出码
            local exit_code = tonumber(content:match("%d+$")) or 1
            return exit_code == 0, content, exit_code
        end
        -- 简短睡眠
        os.execute("sleep 0.1 2>/dev/null || timeout /t 0 /nobreak > NUL 2>&1")
    end

    return false, "执行超时", -1
end
--[[
    检查命令是否存在
    @param cmd string 命令名
    @return boolean
]]
function _M.which(cmd)
    if is_windows then
        local f = io.popen('where ' .. cmd .. " 2>NUL")
        if f then
            local result = f:read("*a")
            f:close()
            return result ~= "" and result:find(cmd, 1, true) ~= nil
        end
    else
        local f = io.popen("which " .. cmd .. " 2>/dev/null")
        if f then
            local result = f:read("*a")
            f:close()
            return result and result ~= ""
        end
    end
    return false
end
--[[
    获取命令路径
    @param cmd string 命令名
    @return string|nil 路径
]]
function _M.which_path(cmd)
    if is_windows then
        local f = io.popen('where ' .. cmd .. " 2>NUL")
        if f then
            local result = f:read("*a")
            f:close()
            if result and result ~= "" then
                return result:gsub("%s+$", ""):match("[^\n]+")
            end
        end
    else
        local f = io.popen("which " .. cmd .. " 2>/dev/null")
        if f then
            local result = f:read("*a")
            f:close()
            if result and result ~= "" then
                return result:gsub("%s+$", "")
            end
        end
    end
    return nil
end
--[[
    执行后台命令
    @param cmd string 命令
    @return thread, pipe 后台进程和输出管道
]]
function _M.bg(cmd)
    local full_cmd
    if is_windows then
        full_cmd = 'cmd /c start /b ' .. cmd
    else
        full_cmd = cmd .. " &"
    end

    local f = io.popen(full_cmd .. " 2>&1")
    return nil, f  -- 后台进程无法直接获取
end
--[[
    管道操作
    @param ... string 命令序列
    @return function 执行函数
]]
function _M.pipeline(...)
    local commands = {...}

    return function(input)
        local cmd = table.concat(commands, is_windows and " | " or " | ")

        if input then
            if is_windows then
                cmd = 'echo ' .. input .. ' | ' .. cmd
            else
                cmd = 'echo "' .. input:gsub('"', '\\"') .. '" | ' .. cmd
            end
        end

        local f = io.popen(cmd)
        if f then
            local output = f:read("*a")
            f:close()
            return output
        end
        return nil
    end
end
--[[
    创建文件
    @param path string 文件路径
    @param content string 内容
    @return boolean 是否成功
]]
function _M.touch(path, content)
    content = content or ""

    local f = io.open(path, "w")
    if f then
        f:write(content)
        f:close()
        return true
    end
    return false
end
--[[
    读取文件
    @param path string 文件路径
    @return string|nil 内容
]]
function _M.cat(path)
    local f = io.open(path, "r")
    if f then
        local content = f:read("*a")
        f:close()
        return content
    end
    return nil
end
--[[
    复制文件
    @param src string 源路径
    @param dst string 目标路径
    @return boolean 是否成功
]]
function _M.cp(src, dst)
    local cmd
    if is_windows then
        cmd = string.format('copy /Y "%s" "%s"', src, dst)
    else
        cmd = string.format("cp '%s' '%s'", src, dst)
    end
    return os.execute(cmd) == 0
end
--[[
    移动文件
    @param src string 源路径
    @param dst string 目标路径
    @return boolean 是否成功
]]
function _M.mv(src, dst)
    local cmd
    if is_windows then
        cmd = string.format('move /Y "%s" "%s"', src, dst)
    else
        cmd = string.format("mv '%s' '%s'", src, dst)
    end
    return os.execute(cmd) == 0
end
--[[
    删除文件
    @param path string 文件路径
    @return boolean 是否成功
]]
function _M.rm(path)
    local cmd
    if is_windows then
        cmd = string.format('del /Q "%s"', path)
    else
        cmd = string.format("rm '%s'", path)
    end
    return os.execute(cmd) == 0
end
--[[
    创建目录
    @param path string 目录路径
    @param recursive boolean 是否递归创建
    @return boolean 是否成功
]]
function _M.mkdir(path, recursive)
    if recursive then
        local cmd
        if is_windows then
            cmd = string.format('mkdir "%s" 2>nul || echo', path)
        else
            cmd = string.format("mkdir -p '%s'", path)
        end
        return os.execute(cmd) == 0
    else
        local cmd
        if is_windows then
            cmd = string.format('mkdir "%s"', path)
        else
            cmd = string.format("mkdir '%s'", path)
        end
        return os.execute(cmd) == 0
    end
end
--[[
    删除目录
    @param path string 目录路径
    @param recursive boolean 是否递归删除
    @return boolean 是否成功
]]
function _M.rmdir(path, recursive)
    if recursive then
        local cmd
        if is_windows then
            cmd = string.format('rmdir /S /Q "%s"', path)
        else
            cmd = string.format("rm -rf '%s'", path)
        end
        return os.execute(cmd) == 0
    else
        local cmd
        if is_windows then
            cmd = string.format('rmdir "%s"', path)
        else
            cmd = string.format("rmdir '%s'", path)
        end
        return os.execute(cmd) == 0
    end
end
--[[
    检查路径是否存在
    @param path string 路径
    @return boolean
]]
function _M.exists(path)
    local cmd
    if is_windows then
        cmd = string.format('if exist "%s" echo exists', path)
    else
        cmd = string.format("test -e '%s' && echo exists", path)
    end

    local f = io.popen(cmd)
    if f then
        local result = f:read("*a")
        f:close()
        return result:find("exists") ~= nil
    end
    return false
end
--[[
    检查是否为目录
    @param path string 路径
    @return boolean
]]
function _M.isdir(path)
    local cmd
    if is_windows then
        cmd = string.format('if exist "%s\\" echo isdir', path)
    else
        cmd = string.format("test -d '%s' && echo isdir", path)
    end

    local f = io.popen(cmd)
    if f then
        local result = f:read("*a")
        f:close()
        return result:find("isdir") ~= nil
    end
    return false
end
--[[
    切换工作目录
    @param path string 目录路径
    @return boolean 是否成功
]]
function _M.cd(path)
    local ok = lfs and lfs.chdir(path)
    if ok then
        return true
    end

    local cmd
    if is_windows then
        cmd = string.format('cd /d "%s"', path)
    else
        cmd = string.format("cd '%s'", path)
    end
    return os.execute(cmd) == 0
end
--[[
    获取当前工作目录
    @return string 目录路径
]]
function _M.pwd()
    if is_windows then
        local f = io.popen("cd")
        if f then
            local result = f:read("*a"):gsub("%s+$", "")
            f:close()
            return result
        end
    else
        local f = io.popen("pwd")
        if f then
            local result = f:read("*a"):gsub("%s+$", "")
            f:close()
            return result
        end
    end
    return "."
end
--[[
    列出目录内容
    @param path string 目录路径
    @return table 文件列表
]]
function _M.ls(path)
    path = path or "."
    local cmd
    if is_windows then
        cmd = string.format('dir /b "%s"', path)
    else
        cmd = string.format("ls '%s'", path)
    end

    local f = io.popen(cmd)
    if f then
        local output = f:read("*a")
        f:close()

        local files = {}
        for line in output:gmatch("[^\r\n]+") do
            table.insert(files, line)
        end
        return files
    end
    return {}
end
--[[
    获取文件信息
    @param path string 文件路径
    @return table|nil 文件信息
]]
function _M.stat(path)
    local cmd
    if is_windows then
        cmd = string.format('dir /a "%s"', path)
    else
        cmd = string.format("stat '%s'", path)
    end

    local f = io.popen(cmd)
    if f then
        local output = f:read("*a")
        f:close()
        return { raw = output }
    end
    return nil
end
return _M

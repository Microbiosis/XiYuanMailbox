--[[
    xiyuan.platform._M.io
    跨平台IO操作封装
    统一 io.open / io.popen / os.execute 调用

    Author: 汐源邮箱团队
    Version: 1.0.0
]]
local _M = {}
local path_utils = require("xiyuan.platform.utils.path")

-- ============================================================================
-- Platform Detection / 平台检测
-- ============================================================================
local IS_WINDOWS = package.config:sub(1, 1) == "\\"

-- ============================================================================
-- File Operations / 文件操作
-- ============================================================================
--- 安全读取文件
function _M.read_file(path, binary)
    local mode = binary and "rb" or "r"
    local file, err = io.open(path, mode)
    if not file then
        return nil, err
    end

    local content = file:read("*a")
    file:close()
    return content, nil
end

--- 安全写入文件
function _M.write_file(path, content, binary)
    -- 确保目录存在
    local dir = path_utils.dirname(path)
    if dir and dir ~= "." and dir ~= "" then
        local mk_ok = os.execute("mkdir -p " .. dir:gsub("\\", "/"))
        if not mk_ok then
            return false, "无法创建目录: " .. dir
        end
    end

    local mode = binary and "wb" or "w"
    local file, err = io.open(path, mode)
    if not file then
        return false, err
    end

    local ok, write_err = file:write(content)
    file:close()

    if not ok then
        return false, write_err
    end
    return true, nil
end

--- 追加写入文件
function _M.append_file(path, content, binary)
    local mode = binary and "ab" or "a"
    local file, err = io.open(path, mode)
    if not file then
        return false, err
    end

    local ok, write_err = file:write(content)
    file:close()

    if not ok then
        return false, write_err
    end
    return true, nil
end

--- 读取文件行（迭代器）
function _M.lines(path)
    local file = io.open(path, "r")
    if not file then
        return function() end
    end

    return function()
        local line = file:read("l")
        if line then
            return line
        end
        file:close()
        return nil
    end
end

-- ============================================================================
-- Shell Operations / Shell操作
-- ============================================================================
--- 执行命令并返回输出
function _M.execute(cmd)
    local handle, err = io.popen(cmd .. " 2>&1")
    if not handle then
        return nil, err
    end

    local output = handle:read("*a")
    local _, code = handle:close()

    return output, code
end

--- 执行命令并返回退出码
function _M.exec(cmd)
    local ok = os.execute(cmd)
    return ok == 0 or ok == true, ok
end

--- 检查命令是否存在
function _M.command_exists(cmd)
    if IS_WINDOWS then
        local handle = io.popen('where ' .. cmd .. " 2>NUL")
        if handle then
            local result = handle:read("*a")
            handle:close()
            return result ~= ""
        end
    else
        local handle = io.popen("which " .. cmd .. " 2>/dev/null")
        if handle then
            local result = handle:read("*a")
            handle:close()
            return result ~= ""
        end
    end
    return false
end

-- ============================================================================
-- Process Operations / 进程操作
-- ============================================================================
--- 获取当前进程ID
function _M.getpid()
    if IS_WINDOWS then
        local handle = io.popen("echo %PID%")
        if handle then
            local pid = handle:read("*a"):match("%d+")
            handle:close()
            return tonumber(pid)
        end
    else
        local handle = io.popen("echo $$")
        if handle then
            local pid = handle:read("*a"):match("%d+")
            handle:close()
            return tonumber(pid)
        end
    end
    return nil
end

--- Sleep（毫秒）
function _M.msleep(ms)
    if IS_WINDOWS then
        os.execute("ping -n " .. (ms // 1000 + 1) .. " 127.0.0.1 > NUL 2>&1")
    else
        os.execute("sleep " .. (ms / 1000))
    end
end

--- Sleep（秒）
function _M.sleep(seconds)
    if IS_WINDOWS then
        os.execute("timeout /t " .. seconds .. " /nobreak > NUL 2>&1")
    else
        os.execute("sleep " .. seconds)
    end
end

-- ============================================================================
-- Environment / 环境变量
-- ============================================================================
--- 获取环境变量
function _M.getenv(key)
    return os.getenv(key)
end

--- 设置环境变量
function _M.setenv(key, value)
    if IS_WINDOWS then
        return os.execute('setx ' .. key .. ' "' .. value .. '" > nul 2>&1') == 0
    else
        return os.execute('export ' .. key .. '="' .. value .. '"') == 0
    end
end

--- 取消设置环境变量
function _M.unsetenv(key)
    if IS_WINDOWS then
        return os.execute('reg delete HKCU\\Environment /v ' .. key .. ' > nul 2>&1') == 0
    else
        return os.execute("unset " .. key) == 0
    end
end

-- ============================================================================
-- Directory Operations / 目录操作
-- ============================================================================
--- 获取当前工作目录
function _M.getcwd()
    if IS_WINDOWS then
        local handle = io.popen("cd")
        if handle then
            local cwd = handle:read("*a"):match("[^\r\n]+")
            handle:close()
            return cwd
        end
    else
        local handle = io.popen("pwd")
        if handle then
            local cwd = handle:read("*a"):match("[^\r\n]+")
            handle:close()
            return cwd
        end
    end
    return nil
end

--- 改变工作目录
function _M.chdir(path)
    if IS_WINDOWS then
        return os.execute('cd /d "' .. path .. '" > nul 2>&1') == 0
    else
        return os.execute('cd "' .. path .. '" > /dev/null 2>&1') == 0
    end
end

--- 创建目录（跨平台）
function _M.mkdir(path)
    if IS_WINDOWS then
        return os.execute('mkdir "' .. path .. '" 2>nul') == 0
    else
        return os.execute("mkdir -p " .. path) == 0
    end
end

--- 删除文件或空目录
function _M.remove(path)
    return os.remove(path) ~= nil
end

-- ============================================================================
-- Export / 导出
-- ============================================================================
return _M

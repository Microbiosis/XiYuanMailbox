--[[
    Safe Shell Utilities / 安全 Shell 工具模块

    提供安全的命令执行和参数转义功能
    防止命令注入攻击

    Usage:
        local shell = require("xiyuan.lib.utils.shell_safe")

        -- 转义命令参数
        local safe_arg = shell.escape("argument with spaces")

        -- 安全执行命令
        local ok, output = shell.exec("echo", {"hello", "world"})
]]

local _M = {}

--============================================================================
-- 参数转义函数
--============================================================================

--[[
    转义单个 shell 参数（适配 POSIX 和 Windows）
    @param arg string 需要转义的参数
    @return string 转义后的参数
]]
function _M.escape(arg)
    if not arg then
        return "''"
    end

    local t = type(arg)
    if t ~= "string" and t ~= "number" then
        arg = tostring(arg)
    end

    -- Windows CMD 转义
    if package.config:sub(1,1) == "\\" then
        -- 转义双引号和特殊 CMD 字符
        arg = arg:gsub('"', '""')
        -- 不在参数中转义 %（CMD 变量）
        arg = arg:gsub("[<>|&]", "^%1")
        return '"' .. arg .. '"'
    end

    -- Unix Shell 转义（使用单引号）
    -- 将单引号转义为 '\''（结束当前引号，转义单引号，开始新引号）
    arg = arg:gsub("'", "'\\''")
    return "'" .. arg .. "'"
end

--[[
    转义环境变量名
    @param name string 变量名
    @return boolean, string 是否有效, 转义后的变量名
]]
function _M.escape_var_name(name)
    if not name or type(name) ~= "string" then
        return false, nil
    end
    -- 只允许字母、数字、下划线
    if not name:match("^[a-zA-Z_][a-zA-Z0-9_]*$") then
        return false, nil
    end
    return true, name
end

--[[
    验证命令名称（仅包含安全字符）
    @param cmd string 命令名
    @return boolean 是否有效
]]
function _M.validate_cmd(cmd)
    if not cmd or type(cmd) ~= "string" then
        return false
    end
    -- 只允许字母、数字、斜杠、点、下划线、连字符
    if not cmd:match("^[a-zA-Z0-9_.%/%-]+$") then
        return false
    end
    -- 禁止路径遍历
    if cmd:match("%.%.") then
        return false
    end
    return true
end

--[[
    构建安全的命令字符串
    @param cmd string 命令
    @param args table 参数列表
    @return boolean, string 是否成功, 命令字符串
]]
function _M.build_cmd(cmd, args)
    if not _M.validate_cmd(cmd) then
        return false, nil
    end

    local parts = {_M.escape(cmd)}

    if args then
        for _, arg in ipairs(args) do
            table.insert(parts, _M.escape(tostring(arg)))
        end
    end

    return true, table.concat(parts, " ")
end

--============================================================================
-- 安全执行函数
--============================================================================

--[[
    安全执行命令（捕获输出）
    @param cmd string 命令
    @param args table|nil 参数列表
    @return boolean, string, number 成功标志, 输出, 退出码
]]
function _M.exec(cmd, args)
    local ok, cmd_str = _M.build_cmd(cmd, args)
    if not ok then
        return false, "", -1
    end

    -- Unix 重定向 stderr
    if package.config:sub(1,1) ~= "\\" then
        cmd_str = cmd_str .. " 2>&1"
    end

    local handle, err = io.popen(cmd_str)
    if not handle then
        return false, "无法执行命令: " .. tostring(err), -1
    end

    local output = handle:read("*a")
    handle:close()

    return true, output, 0
end

--[[
    安全执行命令（不捕获输出）
    @param cmd string 命令
    @param args table|nil 参数列表
    @return boolean, number 成功标志, 退出码
]]
function _M.run(cmd, args)
    local ok, cmd_str = _M.build_cmd(cmd, args)
    if not ok then
        return false, -1
    end

    local result = os.execute(cmd_str)

    if result == 0 or result == true then
        return true, 0
    elseif type(result) == "number" then
        return false, result
    else
        return false, 1
    end
end

--============================================================================
-- 便捷函数
--============================================================================

--[[
    检查命令是否存在
    @param cmd string 命令名
    @return boolean 是否存在
]]
function _M.exists(cmd)
    if not _M.validate_cmd(cmd) then
        return false
    end

    if package.config:sub(1,1) == "\\" then
        return os.execute("where " .. cmd .. " >NUL 2>&1") == 0
    else
        return os.execute("which " .. cmd .. " >/dev/null 2>&1") == 0
    end
end

--[[
    获取命令路径
    @param cmd string 命令名
    @return string|nil 命令路径
]]
function _M.which(cmd)
    if not _M.validate_cmd(cmd) then
        return nil
    end

    local handle
    if package.config:sub(1,1) == "\\" then
        handle = io.popen("where " .. cmd .. " 2>NUL")
    else
        handle = io.popen("which " .. cmd .. " 2>/dev/null")
    end

    if not handle then
        return nil
    end

    local path = handle:read("*l")
    handle:close()

    return path ~= "" and path or nil
end

-- Module export
return _M

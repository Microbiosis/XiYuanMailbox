--[[
    跨平台 Shell 命令模块 / Cross-Platform Shell Commands

    提供跨平台的 Shell 命令执行接口
    Cross-platform shell command execution

    @module xiyuan.platform.shell
    @version 1.0
]]

local _M = {}

--------------------------------------------------------------------------------
-- 内部引用
--------------------------------------------------------------------------------

local runtime = require("xiyuan.platform.runtime")

--------------------------------------------------------------------------------
-- 常量
--------------------------------------------------------------------------------

local WINDOWS = runtime.is_windows()

--------------------------------------------------------------------------------
-- 内部函数
--------------------------------------------------------------------------------

-- 转义 Shell 参数
local function escape_arg(arg)
    if not arg then return '""' end

    if WINDOWS then
        -- Windows: 使用双引号转义
        arg = arg:gsub('"', '\\"')
        if arg:match("[%s%^&%<%>%|]") then
            return '"' .. arg .. '"'
        end
        return arg
    else
        -- Unix: 使用单引号并转义内部单引号
        arg = arg:gsub("'", "'\\''")
        return "'" .. arg .. "'"
    end
end

-- 构建命令
local function build_cmd(cmd, args, options)
    options = options or {}
    local shell = options.shell or (WINDOWS and "cmd" or "/bin/sh")

    local full_cmd = cmd
    if args then
        local escaped_args = {}
        for _, arg in ipairs(args) do
            table.insert(escaped_args, escape_arg(tostring(arg)))
        end
        full_cmd = cmd .. " " .. table.concat(escaped_args, " ")
    end

    if WINDOWS then
        return full_cmd
    else
        if options.cwd then
            full_cmd = "cd " .. escape_arg(options.cwd) .. " && " .. full_cmd
        end
        if options.env then
            local env_parts = {}
            for k, v in pairs(options.env) do
                table.insert(env_parts, k .. "=" .. escape_arg(v))
            end
            full_cmd = table.concat(env_parts, " ") .. " " .. full_cmd
        end
        if options.shell_cmd then
            full_cmd = shell .. " -c " .. escape_arg(full_cmd)
        else
            full_cmd = shell .. " -c " .. escape_arg(full_cmd)
        end
        return full_cmd
    end
end

--------------------------------------------------------------------------------
-- 命令执行
--------------------------------------------------------------------------------

--[[
    执行 Shell 命令并获取输出
    @param cmd string 命令
    @param options table|nil 选项
        - timeout: number 超时秒数
        - cwd: string 工作目录
        - env: table 环境变量
        - shell: string 指定 shell
    @return number 退出码
    @return string 标准输出
    @return string 标准错误
]]
function _M.exec(cmd, options)
    options = options or {}

    local full_cmd
    if options.args then
        full_cmd = build_cmd(cmd, options.args, options)
    else
        full_cmd = build_cmd(cmd, nil, options)
    end

    if options.cwd then
        local dir = options.cwd
        if WINDOWS then
            full_cmd = 'cd /d "' .. dir .. '" && ' .. full_cmd
        else
            full_cmd = 'cd "' .. dir .. '"; ' .. full_cmd
        end
    end

    local handle, err = io.popen(full_cmd)
    if not handle then
        return -1, "", err or "Failed to execute command"
    end

    local output = handle:read("*a")
    local exit_code = handle:close()

    -- 提取退出码
    local code
    if WINDOWS then
        code = exit_code and 0 or 1
    else
        if type(exit_code) == "number" then
            code = exit_code
        elseif exit_code then
            code = 0
        else
            code = 1
        end
    end

    return code, output, ""
end

--[[
    执行命令并返回单行结果
    @param cmd string 命令
    @param options table|nil 选项
    @return string|nil 结果行
]]
function _M.exec_line(cmd, options)
    local _, output = _M.exec(cmd, options)
    return output:gsub("[\r\n]+$", ""):match("^[^\r\n]+")
end

--[[
    执行命令并解析为行列表
    @param cmd string 命令
    @param options table|nil 选项
    @return table 行列表
]]
function _M.exec_lines(cmd, options)
    local _, output = _M.exec(cmd, options)
    local lines = {}
    for line in output:gmatch("[^\r\n]+") do
        table.insert(lines, line)
    end
    return lines
end

--[[
    执行命令并检查退出码
    @param cmd string 命令
    @param options table|nil 选项
    @return boolean 是否成功（退出码为0）
]]
function _M.run(cmd, options)
    local code = _M.exec(cmd, options)
    return code == 0
end

--[[
    执行管道命令
    @param commands table 命令链 (e.g., {"cat file", "grep pattern", "wc -l"})
    @param options table|nil 选项
    @return number 退出码
    @return string 输出
]]
function _M.pipe(commands, options)
    if WINDOWS then
        local cmd = table.concat(commands, " & ")
        return _M.exec(cmd, options)
    else
        local cmd = table.concat(commands, " | ")
        return _M.exec(cmd, options)
    end
end

--------------------------------------------------------------------------------
-- Shell 工具
--------------------------------------------------------------------------------

--[[
    获取环境变量
    @param name string 变量名
    @param default string|nil 默认值
    @return string 值或默认值
]]
function _M.getenv(name, default)
    return os.getenv(name) or default
end

--[[
    设置环境变量
    @param name string 变量名
    @param value string 值
]]
function _M.setenv(name, value)
    os.execute(WINDOWS
        and 'setx ' .. name .. ' "' .. tostring(value) .. '" >nul'
        or name .. '="' .. tostring(value) .. '"')
end

--[[
    检查命令是否存在
    @param cmd string 命令名
    @return boolean 是否存在
]]
function _M.which(cmd)
    if WINDOWS then
        local code = os.execute('where ' .. cmd .. ' >nul 2>nul')
        return code == 0 or code == true
    else
        local code = os.execute('which ' .. cmd .. ' >/dev/null 2>&1')
        return code == 0 or code == true
    end
end

--[[
    获取命令路径
    @param cmd string 命令名
    @return string|nil 路径
]]
function _M.which_path(cmd)
    if WINDOWS then
        local handle = io.popen('where ' .. cmd .. ' 2>nul')
        if handle then
            local result = handle:read("*a")
            handle:close()
            return result:gsub("[\r\n]+$", ""):match("^[^\r\n]+")
        end
    else
        local handle = io.popen('which ' .. cmd .. ' 2>/dev/null')
        if handle then
            local result = handle:read("*a")
            handle:close()
            return result:gsub("[\r\n]+$", "")
        end
    end
    return nil
end

--[[
    展开环境变量
    @param str string 字符串
    @return string 展开后的字符串
]]
function _M.expand(str)
    if not str then return nil end

    return str
        :gsub("%$([A-Za-z_][A-Za-z0-9_]*)", os.getenv)
        :gsub("%${([A-Za-z_][A-Za-z0-9_]*)}", os.getenv)
        :gsub("~", os.getenv("HOME") or os.getenv("USERPROFILE") or "")
end

--------------------------------------------------------------------------------
-- 平台特定
--------------------------------------------------------------------------------

--[[
    是否为 Windows
    @return boolean
]]
function _M.is_windows()
    return WINDOWS
end

--[[
    是否为 Unix
    @return boolean
]]
function _M.is_unix()
    return not WINDOWS
end

--[[
    获取 Shell 类型
    @return string "cmd", "powershell", "bash", "sh"
]]
function _M.shell_type()
    if WINDOWS then
        local ps = os.getenv("PSModulePath")
        if ps then
            return "powershell"
        end
        return "cmd"
    else
        local shell = os.getenv("SHELL") or ""
        if shell:match("bash") then
            return "bash"
        end
        return "sh"
    end
end

--------------------------------------------------------------------------------
-- 命令构建器
--------------------------------------------------------------------------------

--[[
    创建命令构建器
    @return table 命令构建器
]]
function _M.builder()
    local self = {
        cmd = "",
        args = {},
        cwd = nil,
        env = {}
    }

    function self:command(cmd)
        self.cmd = cmd
        return self
    end

    function self:arg(value)
        table.insert(self.args, value)
        return self
    end

    function self:args(...)
        for _, v in ipairs({...}) do
            table.insert(self.args, v)
        end
        return self
    end

    function self:cwd(dir)
        self.cwd = dir
        return self
    end

    function self:env(key, value)
        self.env[key] = value
        return self
    end

    function self:exec()
        local options = {
            cwd = self.cwd,
            env = next(self.env) and self.env or nil
        }
        return _M.exec(self.cmd, options)
    end

    function self:run()
        local code = self:exec()
        return code == 0
    end

    function self:to_string()
        return build_cmd(self.cmd, self.args, {cwd = self.cwd})
    end

    return self
end

--------------------------------------------------------------------------------
-- 便捷函数
--------------------------------------------------------------------------------

--[[
    转义命令行参数（Unix 兼容）
    @param arg string 待转义参数
    @return string 转义后的参数
]]
function _M.escape(arg)
    if not arg or arg == "" then
        return "''"
    end
    -- Unix: 使用单引号并转义内部单引号
    arg = tostring(arg):gsub("'", "'\\''")
    return "'" .. arg .. "'"
end

--------------------------------------------------------------------------------
-- 模块导出
--------------------------------------------------------------------------------

return _M

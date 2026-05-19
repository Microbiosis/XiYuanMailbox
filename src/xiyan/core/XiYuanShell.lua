--[[
XiYuanShell.lua — XiYuan Mailbox 跨平台 Shell 抽象层
汐源邮箱 - 潮汐之源，连接无限

提供跨平台的系统命令执行抽象，消除代码库中重复的:
- safe_popen (72 处独立定义)
- redirect_null / rd_null (多个本地副本)
- stat 平台检测 (GNU vs BSD 分支)

Source: AGENTS.md §2.1 — 禁止硬编码 Unix 重定向
]]

local XiYuanShell = {}

-- ══════════════════════════════════════════════
-- 平台检测
-- ══════════════════════════════════════════════

function XiYuanShell.is_windows()
    return package.config:sub(1, 1) == "\\"
end

function XiYuanShell.is_unix()
    return not XiYuanShell.is_windows()
end

-- ══════════════════════════════════════════════
-- 跨平台 stderr 重定向
-- ══════════════════════════════════════════════

--- 返回当前平台的 stderr 抑制重定向符
-- Windows → ">NUL 2>&1", Unix → ">/dev/null 2>&1"
-- 用法: local cmd = "some_command " .. Shell.null_redirect()
function XiYuanShell.null_redirect()
    if XiYuanShell.is_windows() then
        return ">NUL 2>&1"
    end
    return ">/dev/null 2>&1"
end

-- ══════════════════════════════════════════════
-- 安全的 popen 封装
-- ══════════════════════════════════════════════

--- 安全的 io.popen 封装 — pcall 保护平台不支持的情况
function XiYuanShell.safe_popen(cmd, mode)
    mode = mode or "r"
    local ok, handle = pcall(io.popen, cmd, mode)
    if ok and handle then return handle end
    return nil
end

-- ══════════════════════════════════════════════
-- 跨平台 stat 命令生成
-- ══════════════════════════════════════════════

--- 生成跨平台 stat 文件大小命令
function XiYuanShell.stat_size(path)
    if XiYuanShell.is_windows() then
        return ('dir /b "%s"'):format(path:gsub("/", "\\"))
    end
    -- macOS 用 BSD stat (-f %z), Linux/Android 用 GNU stat (-c %s)
    -- 检测: sw_vers 存在 → macOS
    local is_macos = false
    if XiYuanShell.is_unix() then
        local handle = XiYuanShell.safe_popen("sw_vers 2>/dev/null")
        if handle then
            is_macos = true
            handle:close()
        end
    end
    if is_macos then
        return ("stat -f %%z '%s'"):format(path)
    end
    return ("stat -c %%s '%s'"):format(path)
end

--- 生成跨平台 stat 修改时间命令
function XiYuanShell.stat_mtime(path)
    if XiYuanShell.is_windows() then
        return ('for %%I in ("%s") do @echo %%~tI'):format(path)
    end
    local is_macos = false
    if XiYuanShell.is_unix() then
        local handle = XiYuanShell.safe_popen("sw_vers 2>/dev/null")
        if handle then
            is_macos = true
            handle:close()
        end
    end
    if is_macos then
        return ("stat -f %%m '%s'"):format(path)
    end
    return ("stat -c %%Y '%s'"):format(path)
end

return XiYuanShell

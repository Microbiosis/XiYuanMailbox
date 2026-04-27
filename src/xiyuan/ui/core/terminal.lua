--[[
    跨平台终端控制模块
    Cross-platform Terminal Control Module

    纯 Lua 实现，不依赖外部命令。

    注意: Lua 标准库不直接支持终端控制（原始模式/ cooked 模式切换）。
    此模块提供有限的功能，在不支持的平台上会明确告知用户限制。

    使用方法:
        local terminal = require("xiyuan.ui.core.terminal")

        -- 检查功能可用性
        if not terminal.is_supported() then
            print("警告: 终端控制功能不可用")
            return
        end

        -- 设置原始模式 (如支持)
        local ok = terminal.set_raw_mode()
        if not ok then
            print("错误: 无法设置原始模式")
            return
        end

        -- 恢复终端设置
        terminal.restore_terminal()

    @version 3.0.0  -- 纯 Lua 实现版本
]]
local _M = {}
-- 检测平台
local is_windows = package.config:sub(1,1) == "\\"
local is_unix = not is_windows
-- 终端状态标记
_M.terminal_raw_mode = false
-- 功能支持状态
local _supported = false
local _support_checked = false
--[[
    检查终端控制功能是否受支持
    @return boolean 是否支持
]]
function _M.is_supported()
    if _support_checked then
        return _supported
    end

    _support_checked = true

    -- Lua 标准库不提供终端控制功能
    -- 我们只能检测运行环境并告知用户
    if is_unix then
        -- Unix 系统理论上可以使用 stty，但已被禁用
        -- 检查是否在真正的终端中运行
        local term = os.getenv("TERM")
        if term and term ~= "" and term ~= "dumb" then
            -- 在终端中运行，但出于安全考虑，我们不使用 stty
            -- 纯 Lua 环境下这些功能不可用
            _supported = false
        else
            _supported = false
        end
    else
        -- Windows 系统
        -- 控制台默认行为，无需特殊设置
        _supported = false
    end

    return _supported
end
--[[
    获取支持状态描述
    @return string 状态描述
]]
function _M.get_support_info()
    if _M.is_supported() then
        return "终端控制功能可用"
    end

    if is_unix then
        return [[
终端控制功能受限说明:
- Lua 标准库不提供终端控制 API
- 无法切换原始模式/标准模式
- 如需此功能，请考虑:
  1. 使用支持终端控制的 Lua 库（如 linenoise、lua-readline）
  2. 或使用 FFI 调用底层 C 库
当前运行模式: 有限支持]]
    else
        return [[
终端控制功能说明:
- Windows 控制台默认处于原始模式
- 无需特殊设置即可读取按键
- 建议使用其他方式处理用户输入
当前运行模式: 有限支持]]
    end
end
--[[
    设置原始模式
    @return boolean 是否成功
    @return string|nil 错误信息
]]
function _M.set_raw_mode()
    if _M.terminal_raw_mode then
        return true
    end

    -- 纯 Lua 实现不支持真正的原始模式
    if not _M.is_supported() then
        return false, "终端控制功能不可用\n" .. _M.get_support_info()
    end

    -- 如果未来实现了真正的支持，在这里添加逻辑
    return false, "功能未实现"
end
--[[
    恢复终端设置
    @return boolean 是否成功
    @return string|nil 错误信息
]]
function _M.restore_terminal()
    if not _M.terminal_raw_mode then
        return true
    end

    if not _M.is_supported() then
        return false, "终端控制功能不可用\n" .. _M.get_support_info()
    end

    -- 如果未来实现了真正的支持，在这里添加逻辑
    _M.terminal_raw_mode = false
    return true
end
--[[
    检查是否为 Unix 系统
    @return boolean
]]
function _M.is_unix()
    return is_unix
end
--[[
    检查是否为 Windows 系统
    @return boolean
]]
function _M.is_windows()
    return is_windows
end
--[[
    获取平台名称
    @return string "windows" | "unix" | "unknown"
]]
function _M.get_platform()
    if is_windows then
        return "windows"
    elseif is_unix then
        return "unix"
    end
    return "unknown"
end
--[[
    获取终端类型
    @return string 终端类型
]]
function _M.get_terminal_type()
    return os.getenv("TERM") or "unknown"
end
--[[
    获取终端宽度
    @return number 宽度（默认 80）
    @return string|nil 错误信息
]]
function _M.get_width()
    -- 尝试环境变量
    local cols = os.getenv("COLUMNS")
    if cols then
        local n = tonumber(cols)
        if n then
            return n
        end
    end

    -- Unix 上可以使用 stty size，但已被禁用
    -- 返回默认值
    return 80, "无法获取实际宽度，返回默认值"
end
--[[
    获取终端高度
    @return number 高度（默认 24）
    @return string|nil 错误信息
]]
function _M.get_height()
    -- 尝试环境变量
    local lines = os.getenv("LINES")
    if lines then
        local n = tonumber(lines)
        if n then
            return n
        end
    end

    -- Unix 上可以使用 stty size，但已被禁用
    -- 返回默认值
    return 24, "无法获取实际高度，返回默认值"
end
--[[
    清除屏幕
    @return boolean 是否成功
]]
function _M.clear()
    if is_windows then
        os.execute("cls")
    else
        os.execute("clear")
    end
    return true
end
--[[
    移动光标
    @param x number 列 (1-based)
    @param y number 行 (1-based)
    @return boolean 是否成功
]]
function _M.move_cursor(x, y)
    -- ANSI 转义序列（可能被忽略）
    io.write(string.format("\027[%d;%dH", y, x))
    io.flush()
    return true
end
--[[
    隐藏光标
    @return boolean 是否成功
]]
function _M.hide_cursor()
    io.write("\027[?25l")
    io.flush()
    return true
end
--[[
    显示光标
    @return boolean 是否成功
]]
function _M.show_cursor()
    io.write("\027[?25h")
    io.flush()
    return true
end
--[[
    读取单个按键（简化的非阻塞实现）
    @param timeout number 超时时间（秒），nil 表示无限等待
    @return string|nil 按键字符，超时返回 nil
    @return string|nil 错误信息
]]
function _M.read_key(_)
    -- 纯 Lua 无法实现真正的非阻塞按键读取
    -- 这是一个简化实现，仅供参考
    return nil, "read_key 功能需要终端控制支持，当前不可用"
end
return _M

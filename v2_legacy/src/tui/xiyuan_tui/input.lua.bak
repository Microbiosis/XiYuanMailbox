--[[
  xiyuan_tui/input.lua - TUI 输入处理

  处理键盘输入、鼠标事件、终端特性检测
]]

local Input = {}
Input.__index = Input

-- 按键类型
local KEY_TYPE = {
    CHAR = "char",           -- 普通字符
    FUNCTION = "function",   -- 功能键
    MODIFIER = "modifier",   -- 修饰键
    MOUSE = "mouse",         -- 鼠标事件
    SPECIAL = "special",      -- 特殊键
}

-- 修饰键
local MODIFIER = {
    CTRL = 1,
    ALT = 2,
    SHIFT = 4,
    META = 8,
}

-- 功能键映射
local FUNCTION_KEYS = {
    ["\027OP"] = "F1",
    ["\027OQ"] = "F2",
    ["\027OR"] = "F3",
    ["\027OS"] = "F4",
    ["\027[15~"] = "F5",
    ["\027[17~"] = "F6",
    ["\027[18~"] = "F7",
    ["\027[19~"] = "F8",
    ["\027[20~"] = "F9",
    ["\027[21~"] = "F10",
    ["\027[23~"] = "F11",
    ["\027[24~"] = "F12",
}

-- 方向键和特殊键映射
local SPECIAL_KEYS = {
    ["\027[A"] = "Up",
    ["\027[B"] = "Down",
    ["\027[C"] = "Right",
    ["\027[D"] = "Left",
    ["\027[H"] = "Home",
    ["\027[F"] = "End",
    ["\027[5~"] = "PageUp",
    ["\027[6~"] = "PageDown",
    ["\027[2~"] = "Insert",
    ["\027[3~"] = "Delete",
    ["\027OP"] = "F1",
    ["\027OQ"] = "F2",
    ["\027OR"] = "F3",
    ["\027OS"] = "F4",
    ["\010"] = "Enter",
    ["\013"] = "Enter",
    ["\009"] = "Tab",
    ["\027[Z"] = "Shift-Tab",
    ["\127"] = "Backspace",
    ["\008"] = "Ctrl-H",
    ["\027"] = "Escape",
}

-- 创建输入处理器
function Input.new(config)
    local self = setmetatable({}, Input)

    self.mode = "raw"  -- raw, curses, termbox
    self.echo = config.echo ~= false
    self.key_handler = config.key_handler
    self.mouse_handler = config.mouse_handler

    -- 输入缓冲
    self.buffer = ""

    -- 鼠标状态
    self.mouse_enabled = false
    self.mouse_x = 0
    self.mouse_y = 0
    self.mouse_buttons = {}

    -- 修饰键状态
    self.modifiers = {
        ctrl = false,
        alt = false,
        shift = false,
        meta = false,
    }

    return self
end

-- 启用鼠标支持
function Input:enable_mouse()
    -- 启用鼠标追踪（XTerm 兼容）
    io.write("\027[?1000h")
    io.flush()
    self.mouse_enabled = true
end

-- 禁用鼠标支持
function Input:disable_mouse()
    -- 禁用鼠标追踪
    io.write("\027[?1000l")
    io.flush()
    self.mouse_enabled = false
end

-- 读取按键
function Input:get_key(timeout)
    timeout = timeout or 0.1

    -- 非阻塞读取
    local socket = require("socket")
    local deadline = socket.gettime() + timeout

    while socket.gettime() < deadline do
        local s, err = socket.skip(1, socket.connect("localhost", 0))
        if s then
            s:close()
        end

        -- 使用 socket.sleep 实现延迟
        socket.sleep(0.01)

        -- 检查输入
        local ready = io.input():read(0)
        if ready then
            return self:_read_key()
        end
    end

    return nil
end

-- 内部：读取按键
function Input:_read_key()
    local c = io.read(1)
    if not c then
        return nil
    end

    -- 检查是否是 ESC 开头（特殊键）
    if c == "\027" then
        return self:_read_special_key()
    end

    -- 检查普通字符
    if c:match("%c") then
        -- 控制字符
        return self:_handle_control_char(c)
    end

    return c
end

-- 处理控制字符
function Input:_handle_control_char(c)
    local byte = string.byte(c)

    -- Ctrl + 字母
    if byte >= 1 and byte <= 26 then
        local letter = string.char(byte + 96)
        return "Ctrl-" .. letter
    end

    return c
end

-- 读取特殊键
function Input:_read_special_key()
    -- 尝试读取更多字符
    local seq = "\027"

    -- 读取下一个字符（最多等待 50ms）
    local socket = require("socket")
    local start = socket.gettime()

    while socket.gettime() - start < 0.05 do
        local c = io.read(0)
        if c then
            seq = seq .. c

            -- 检查是否是已知序列
            if SPECIAL_KEYS[seq] then
                return SPECIAL_KEYS[seq]
            end

            -- 防止无限读取
            if #seq > 10 then
                break
            end
        else
            socket.sleep(0.01)
        end
    end

    -- 未识别的序列，返回 Escape
    return "Escape"
end

-- 解析按键序列
function Input:parse_keyseq(keyseq)
    local parts = {}

    -- 分割修饰键
    for part in keyseq:gmatch("[^%-]+") do
        table.insert(parts, part)
    end

    local modifiers = {
        ctrl = false,
        alt = false,
        shift = false,
        meta = false,
    }

    local key = parts[#parts]

    for i = 1, #parts - 1 do
        local mod = parts[i]:lower()
        if mod == "ctrl" or mod == "c" then
            modifiers.ctrl = true
        elseif mod == "alt" or mod == "a" then
            modifiers.alt = true
        elseif mod == "shift" or mod == "s" then
            modifiers.shift = true
        elseif mod == "meta" or mod == "m" then
            modifiers.meta = true
        end
    end

    return key, modifiers
end

-- 构建按键序列
function Input:build_keyseq(key, modifiers)
    modifiers = modifiers or {}

    local parts = {}
    if modifiers.ctrl then
        table.insert(parts, "Ctrl")
    end
    if modifiers.alt then
        table.insert(parts, "Alt")
    end
    if modifiers.shift then
        table.insert(parts, "Shift")
    end
    if modifiers.meta then
        table.insert(parts, "Meta")
    end

    table.insert(parts, key)

    return table.concat(parts, "-")
end

-- 检查按键匹配
function Input:matches(keyseq, event)
    local expected_key, expected_mods = self:parse_keyseq(keyseq)
    local actual_key, actual_mods = self:parse_keyseq(event)

    -- 检查修饰键
    if expected_mods.ctrl ~= actual_mods.ctrl then
        return false
    end
    if expected_mods.alt ~= actual_mods.alt then
        return false
    end
    if expected_mods.shift ~= actual_mods.shift then
        return false
    end
    if expected_mods.meta ~= actual_mods.meta then
        return false
    end

    -- 检查键
    return expected_key == actual_key
end

-- 获取终端大小
function Input:get_terminal_size()
    local size = { width = 80, height = 24 }

    -- 尝试通过 ANSI 转义序列获取
    io.write("\027[6n")
    io.flush()

    local response = io.read("*l")
    if response and response:match("\027%[%d+;%d+R") then
        local rows, cols = response:match("\027%[%d+;%d+R"):match("(%d+);(%d+)")
        if rows and cols then
            size.width = tonumber(cols)
            size.height = tonumber(rows)
        end
    end

    return size.width, size.height
end

-- 检测终端类型
function Input:detect_terminal()
    local term = os.getenv("TERM") or "unknown"

    local capabilities = {
        ansi = false,
        vt100 = false,
        xterm = false,
        screen = false,
        tmux = false,
    }

    if term:match("xterm") then
        capabilities.xterm = true
        capabilities.ansi = true
    elseif term:match("screen") then
        capabilities.screen = true
        capabilities.xterm = true
    elseif term:match("vt100") then
        capabilities.vt100 = true
    elseif term:match("ansi") then
        capabilities.ansi = true
    end

    -- 检测 tmux
    if os.getenv("TMUX") then
        capabilities.tmux = true
    end

    return term, capabilities
end

-- 设置原始模式
function Input:set_raw_mode(enabled)
    if enabled then
        os.execute("stty raw -echo")
    else
        os.execute("stty -raw echo")
    end
end

-- 读取行（带编辑）
function Input:readline(prompt, max_length, history)
    prompt = prompt or ""
    max_length = max_length or 255
    history = history or {}
    local history_index = #history + 1

    local buffer = ""
    local cursor = #buffer + 1

    -- 显示提示符
    io.write(prompt)
    io.flush()

    while true do
        local key = self:get_key()

        if key == "Enter" then
            print()
            return buffer
        elseif key == "Escape" then
            -- 取消输入
            print()
            return nil
        elseif key == "Ctrl-C" then
            -- 取消输入
            print("^C")
            return nil
        elseif key == "Backspace" or key == "Ctrl-H" then
            if cursor > 1 then
                buffer = buffer:sub(1, cursor - 2) .. buffer:sub(cursor)
                cursor = cursor - 1
                io.write("\b" .. buffer:sub(cursor) .. " " .. "\b")
                io.flush()
            end
        elseif key == "Ctrl-U" then
            -- 清空行
            io.write(string.rep("\b \b", #buffer))
            buffer = ""
            cursor = 1
        elseif key == "Ctrl-K" then
            -- 删除到行尾
            local deleted = buffer:sub(cursor)
            buffer = buffer:sub(1, cursor - 1)
            io.write(string.rep(" ", #deleted) .. string.rep("\b", #deleted))
            io.flush()
        elseif key == "Left" or key == "Ctrl-B" then
            if cursor > 1 then
                cursor = cursor - 1
                io.write("\b")
                io.flush()
            end
        elseif key == "Right" or key == "Ctrl-F" then
            if cursor <= #buffer then
                io.write(buffer:sub(cursor, cursor))
                cursor = cursor + 1
                io.flush()
            end
        elseif key == "Home" or key == "Ctrl-A" then
            io.write("\b"):write(string.rep("\027[C", cursor - 1))
            cursor = 1
            io.flush()
        elseif key == "End" or key == "Ctrl-E" then
            io.write(buffer:sub(cursor))
            cursor = #buffer + 1
            io.flush()
        elseif #key == 1 and #buffer < max_length then
            -- 普通字符
            buffer = buffer:sub(1, cursor - 1) .. key .. buffer:sub(cursor)
            io.write(key .. buffer:sub(cursor + 1, #buffer))
            if cursor < #buffer then
                io.write(string.rep("\b", #buffer - cursor))
            end
            cursor = cursor + 1
            io.flush()
        end
    end
end

Input.KEY_TYPE = KEY_TYPE
Input.MODIFIER = MODIFIER

return Input

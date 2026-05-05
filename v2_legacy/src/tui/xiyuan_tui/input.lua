--[[
  xiyuan_tui.input - TUI 输入处理

  处理键盘和鼠标输入
]]

local M = {}

-- 特殊键码映射
M.KEYS = {
    -- 控制键
    enter = "\n",
    tab = "\t",
    escape = "\027",
    backspace = "\b",
    delete = "\177",
    space = " ",

    -- 方向键
    up = "\027[A",
    down = "\027[B",
    right = "\027[C",
    left = "\027[D",

    -- 功能键
    f1 = "\027[OP",
    f2 = "\027[OQ",
    f3 = "\027[OR",
    f4 = "\027[OS",
    f5 = "\027[15~",
    f6 = "\027[17~",
    f7 = "\027[18~",
    f8 = "\027[19~",
    f9 = "\027[20~",
    f10 = "\027[21~",
    f11 = "\027[23~",
    f12 = "\027[24~",

    -- 小键盘
    kp_up = "\027[A",
    kp_down = "\027[B",
    kp_left = "\027[D",
    kp_right = "\027[C",
    kp_home = "\027[H",
    kp_end = "\027[F",
    kp_pageup = "\027[5~",
    kp_pagedown = "\027[6~",
    kp_insert = "\027[2~",
    kp_delete = "\027[3~",
    kp_enter = "\n",
    kp_plus = "+",
    kp_minus = "-",
    kp_multiply = "*",
    kp_divide = "/",
    kp_decimal = ".",
    kp_0 = "0",
    kp_1 = "1",
    kp_2 = "2",
    kp_3 = "3",
    kp_4 = "4",
    kp_5 = "5",
    kp_6 = "6",
    kp_7 = "7",
    kp_8 = "8",
    kp_9 = "9",
}

-- 反向键码映射
local key_reverse = {}
for k, v in pairs(M.KEYS) do
    key_reverse[v] = k
end

-- 读取单个字符
function M.get_char()
    local char = io.read(1)
    return char
end

-- 读取转义序列
function M.get_escape_sequence()
    local seq = ""

    -- 超时时间（毫秒）
    local timeout = 100
    local start = os.time()

    while os.difftime(os.time(), start) * 1000 < timeout do
        local char = io.read(1)

        if char then
            seq = seq .. char

            -- 检查是否完整
            if seq:match("^\027%[") then
                -- CSI 序列
                if seq:match("^\027%[[0-9;]*[A-Za-z~]$") then
                    break
                end
            elseif seq:match("^\027[O") then
                -- OSC 序列
                if seq:match("^\027[O[A-Za-z]$") then
                    break
                end
            elseif seq == "\027" then
                -- ESC 单独按键
                return "\027"
            else
                break
            end
        end
    end

    return seq
end

-- 解析键码
function M.parse_key(raw_key)
    -- 检查是否为特殊键
    if key_reverse[raw_key] then
        return key_reverse[raw_key]
    end

    -- 检查 CSI 序列
    if raw_key:match("^\027%[") then
        local code = raw_key:sub(3, -2)  -- 移除 ESC[ 和 最后一个字符
        local suffix = raw_key:sub(-1)

        -- 检查修饰键
        local modifiers = {}
        if code:find(";") then
            local parts = {}
            for part in code:gmatch("[^;]+") do
                table.insert(parts, part)
            end
            code = parts[1]
            if #parts >= 2 then
                local mod = tonumber(parts[2])
                if mod % 2 == 1 then modifiers.shift = true end
                if mod % 4 >= 2 then modifiers.alt = true end
                if mod % 8 >= 4 then modifiers.ctrl = true end
            end
        end

        -- 解析基本键码
        local key_map = {
            ["A"] = "up",
            ["B"] = "down",
            ["C"] = "right",
            ["D"] = "left",
            ["H"] = "home",
            ["F"] = "end",
            ["P"] = "f1",
            ["Q"] = "f2",
            ["R"] = "f3",
            ["S"] = "f4",
        }

        if key_map[code] then
            local key = key_map[code]
            if modifiers.ctrl then
                key = "ctrl_" .. key
            end
            return key
        end

        -- 数字码
        local num = tonumber(code)
        if num then
            local num_key_map = {
                [1] = "home",
                [2] = "insert",
                [3] = "delete",
                [4] = "end",
                [5] = "pageup",
                [6] = "pagedown",
                [11] = "f1",
                [12] = "f2",
                [13] = "f3",
                [14] = "f4",
                [15] = "f5",
                [17] = "f6",
                [18] = "f7",
                [19] = "f8",
                [20] = "f9",
                [21] = "f10",
                [23] = "f11",
                [24] = "f12",
            }
            if num_key_map[num] then
                return num_key_map[num]
            end
        end
    end

    -- 返回普通字符
    return raw_key
end

-- 解析鼠标事件
function M.parse_mouse(seq)
    if seq:match("^\027%[<") then
        -- SGR 扩展鼠标协议
        local params, button, x, y = seq:match("^\027%[<(%d+);(%d+);(%d+)")
        if params and x and y then
            params = tonumber(params)
            button = tonumber(button)
            x = tonumber(x)
            y = tonumber(y)

            local event = {
                x = x,
                y = y,
            }

            if params >= 0 and params <= 2 then
                -- 鼠标按钮
                if params == 0 then
                    event.button = "left"
                elseif params == 1 then
                    event.button = "middle"
                elseif params == 2 then
                    event.button = "right"
                end
            elseif params == 32 then
                event.button = "move"
            end

            return event
        end
    elseif seq:match("^\027%[M") then
        -- 普通鼠标协议
        local char1 = seq:byte(3)
        local char2 = seq:byte(4)
        local char3 = seq:byte(5)

        if char1 and char2 and char3 then
            local button = (char1 - 32) % 3
            local x = char2 - 32
            local y = char3 - 32

            local event = {
                x = x,
                y = y,
            }

            if button == 0 then
                event.button = "left"
            elseif button == 1 then
                event.button = "middle"
            elseif button == 2 then
                event.button = "right"
            end

            return event
        end
    end

    return nil
end

-- 读取输入（阻塞）
function M.read()
    -- 设置非阻塞模式
    os.execute("stty raw -echo 2>/dev/null")

    local char = io.read(1)

    if char == "\027" then
        -- 检查是否为转义序列
        os.execute("stty -raw echo 2>/dev/null")
        char = M.get_escape_sequence()
    else
        os.execute("stty -raw echo 2>/dev/null")
    end

    return char
end

-- 读取输入（非阻塞）
function M.read_nonblock()
    -- 使用 poll 检查是否有输入
    local handle = io.popen("if read -t 0; then echo yes; else echo no; fi")
    local result = handle:read("*a")
    handle:close()

    if result:match("no") then
        return nil
    end

    return M.read()
end

-- 读取按键
function M.get_key()
    local char = M.read()

    if char == "\027" then
        return M.get_escape_sequence()
    elseif char == "\b" then
        return "backspace"
    elseif char == "\t" then
        return "tab"
    elseif char == "\n" then
        return "enter"
    elseif char == "\027" then
        return "escape"
    else
        return char
    end
end

-- 读取一行
function M.get_line()
    local line = ""
    local cursor_pos = 1

    while true do
        local key = M.get_key()

        if key == "enter" then
            print()
            return line
        elseif key == "backspace" then
            if #line > 0 then
                line = line:sub(1, -2)
                cursor_pos = cursor_pos - 1
                io.write("\b \b")
            end
        elseif key == "delete" then
            if cursor_pos <= #line then
                line = line:sub(1, cursor_pos - 1) .. line:sub(cursor_pos + 1)
                -- 重绘剩余字符
                local rest = line:sub(cursor_pos)
                io.write(rest .. " \b")
                for _ = 1, #rest do
                    io.write("\b")
                end
            end
        elseif key == "left" then
            if cursor_pos > 1 then
                cursor_pos = cursor_pos - 1
                io.write("\b")
            end
        elseif key == "right" then
            if cursor_pos <= #line then
                io.write(line:sub(cursor_pos, cursor_pos))
                cursor_pos = cursor_pos + 1
            end
        elseif key == "home" then
            for _ = 1, cursor_pos - 1 do
                io.write("\b")
            end
            cursor_pos = 1
        elseif key == "end" then
            io.write(line:sub(cursor_pos))
            cursor_pos = #line + 1
        elseif key == "escape" then
            return nil  -- 用户取消
        elseif #key == 1 then
            line = line:sub(1, cursor_pos - 1) .. key .. line:sub(cursor_pos)
            io.write(key .. line:sub(cursor_pos + 1))
            for _ = 1, #line - cursor_pos do
                io.write("\b")
            end
            cursor_pos = cursor_pos + 1
        end

        io.flush()
    end
end

-- 读取密码（不回显）
function M.get_password()
    os.execute("stty -echo 2>/dev/null")

    local line = M.get_line()

    os.execute("stty echo 2>/dev/null")

    return line
end

-- 选择菜单项
function M.select_menu(items, prompt)
    prompt = prompt or "选择: "

    print(prompt)

    for i, item in ipairs(items) do
        print(string.format("  %d. %s", i, item))
    end

    while true do
        io.write("> ")
        io.flush()

        local line = M.get_line()
        if not line then
            return nil
        end

        local num = tonumber(line)
        if num and num >= 1 and num <= #items then
            return num
        end

        print("无效选择，请重试")
    end
end

-- 确认
function M.confirm(prompt)
    prompt = prompt or "确认? (y/n) "

    while true do
        io.write(prompt)
        io.flush()

        local key = M.get_key()

        if key == "y" or key == "Y" then
            return true
        elseif key == "n" or key == "N" then
            return false
        elseif key == "enter" then
            return false
        end
    end
end

-- 创建输入处理器实例（跨平台兼容）
local InputHandler = {}
InputHandler.__index = InputHandler

function InputHandler:enable_mouse()
end

function InputHandler:disable_mouse()
end

function InputHandler:set_raw_mode(enable)
end

function InputHandler:get_terminal_size()
    return { width = 80, height = 24 }
end

function InputHandler:get_key(nonblock)
    return nil
end

function M.new(config)
    return setmetatable({ config = config or {} }, InputHandler)
end

return M

--- XiYuanDialog.lua - GUI 对话框
-- GUI 对话框模块
-- @module XiYuanDialog
-- @release v3.3.0

local XiYuanDialog = {}
XiYuanDialog.__index = XiYuanDialog

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- 对话框类型
XiYuanDialog.TYPE = {
    MESSAGE = "message",
    CONFIRM = "confirm",
    INPUT = "input",
    FILE = "file",
    COLOR = "color",
    FOLDER = "folder",
    ABOUT = "about",
    PROGRESS = "progress",
    CUSTOM = "custom",
}

--- 消息类型
XiYuanDialog.MESSAGE_TYPE = {
    INFO = "info",
    WARNING = "warning",
    ERROR = "error",
    QUESTION = "question",
}

--- 按钮类型
XiYuanDialog.BUTTON = {
    OK = "ok",
    CANCEL = "cancel",
    YES = "yes",
    NO = "no",
    CLOSE = "close",
    APPLY = "apply",
    SAVE = "save",
    DONT_SAVE = "dont_save",
}

--- 默认按钮
XiYuanDialog.DEFAULT_BUTTONS = {
    OK = { XiYuanDialog.BUTTON.OK },
    OK_CANCEL = { XiYuanDialog.BUTTON.OK, XiYuanDialog.BUTTON.CANCEL },
    YES_NO = { XiYuanDialog.BUTTON.YES, XiYuanDialog.BUTTON.NO },
    YES_NO_CANCEL = { XiYuanDialog.BUTTON.YES, XiYuanDialog.BUTTON.NO, XiYuanDialog.BUTTON.CANCEL },
    SAVE_CANCEL = { XiYuanDialog.BUTTON.SAVE, XiYuanDialog.BUTTON.CANCEL },
    DONT_SAVE_CANCEL = { XiYuanDialog.BUTTON.DONT_SAVE, XiYuanDialog.BUTTON.CANCEL },
}

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------

--- 创建对话框模块
---@param gui table GUI 实例
---@return table
function XiYuanDialog.new(gui)
    local self = setmetatable({}, XiYuanDialog)

    self._gui = gui
    self._dialogs = {}
    self._next_id = 1

    return self
end

------------------------------------------------------------------------------
-- 显示对话框
------------------------------------------------------------------------------

--- 显示对话框
---@param dialog_type string 对话框类型
---@param options table|nil 选项
---@return any
function XiYuanDialog:show(dialog_type, options)
    options = options or {}

    local method_name = "show_" .. dialog_type
    if self[method_name] then
        return self[method_name](self, options)
    else
        return self:show_custom(dialog_type, options)
    end
end

--- 显示消息对话框
---@param options table 选项
---@return string|nil
function XiYuanDialog:show_message(options)
    options.type = options.type or XiYuanDialog.MESSAGE_TYPE.INFO
    options.buttons = options.buttons or XiYuanDialog.DEFAULT_BUTTONS.OK

    -- 在终端模式下，使用简单输出
    if self._gui:is_terminal() then
        return self:_show_terminal_message(options)
    end

    -- 在 GUI 模式下，调用平台特定实现
    return self:_platform_show_message(options)
end

--- 显示确认对话框
---@param options table 选项
---@return string|nil
function XiYuanDialog:show_confirm(options)
    options.buttons = options.buttons or XiYuanDialog.DEFAULT_BUTTONS.OK_CANCEL

    if self._gui:is_terminal() then
        return self:_show_terminal_confirm(options)
    end

    return self:_platform_show_confirm(options)
end

--- 显示输入对话框
---@param options table 选项
---@return string|nil
function XiYuanDialog:show_input(options)
    options.type = XiYuanDialog.TYPE.INPUT

    if self._gui:is_terminal() then
        return self:_show_terminal_input(options)
    end

    return self:_platform_show_input(options)
end

--- 显示文件选择对话框
---@param options table 选项
---@return string|nil, string|nil
function XiYuanDialog:show_file(options)
    options.type = XiYuanDialog.TYPE.FILE
    options.multiple = options.multiple or false
    options.filters = options.filters or {
        {name = "All Files", patterns = {"*"}},
    }

    if self._gui:is_terminal() then
        return self:_show_terminal_file(options)
    end

    return self:_platform_show_file(options)
end

--- 显示文件夹选择对话框
---@param options table 选项
---@return string|nil, string|nil
function XiYuanDialog:show_folder(options)
    options.type = XiYuanDialog.TYPE.FOLDER

    if self._gui:is_terminal() then
        return self:_show_terminal_folder(options)
    end

    return self:_platform_show_folder(options)
end

--- 显示颜色选择对话框
---@param options table 选项
---@return string|nil, string|nil
function XiYuanDialog:show_color(options)
    options.type = XiYuanDialog.TYPE.COLOR
    options.value = options.value or "#000000"

    if self._gui:is_terminal() then
        return self:_show_terminal_color(options)
    end

    return self:_platform_show_color(options)
end

--- 显示关于对话框
---@param options table 选项
---@return string|nil
function XiYuanDialog:show_about(options)
    options.type = XiYuanDialog.TYPE.ABOUT

    if self._gui:is_terminal() then
        return self:_show_terminal_about(options)
    end

    return self:_platform_show_about(options)
end

--- 显示进度对话框
---@param options table 选项
---@return table, function
function XiYuanDialog:show_progress(options)
    options.type = XiYuanDialog.TYPE.PROGRESS
    options.title = options.title or "Progress"
    options.message = options.message or "Please wait..."
    options.value = options.value or 0
    options.can_cancel = options.can_cancel ~= false

    if self._gui:is_terminal() then
        return self:_show_terminal_progress(options)
    end

    return self:_platform_show_progress(options)
end

--- 显示自定义对话框
---@param options table 选项
---@return any
function XiYuanDialog:show_custom(dialog_type, options)
    if self._gui:is_terminal() then
        return self:_show_terminal_custom(dialog_type, options)
    end

    return self:_platform_show_custom(dialog_type, options)
end

------------------------------------------------------------------------------
-- 终端模式实现
------------------------------------------------------------------------------

--- 显示终端消息
---@private
function XiYuanDialog:_show_terminal_message(options)
    local prefix = ""
    if options.type == XiYuanDialog.MESSAGE_TYPE.WARNING then
        prefix = "[WARNING] "
    elseif options.type == XiYuanDialog.MESSAGE_TYPE.ERROR then
        prefix = "[ERROR] "
    elseif options.type == XiYuanDialog.MESSAGE_TYPE.QUESTION then
        prefix = "[?] "
    end

    print(prefix .. (options.message or ""))

    return XiYuanDialog.BUTTON.OK
end

--- 显示终端确认
---@private
function XiYuanDialog:_show_terminal_confirm(options)
    io.write((options.message or "Confirm?") .. " (y/n): ")
    local response = io.read()
    if response and response:lower() == "y" then
        return XiYuanDialog.BUTTON.YES
    else
        return XiYuanDialog.BUTTON.NO
    end
end

--- 显示终端输入
---@private
function XiYuanDialog:_show_terminal_input(options)
    io.write((options.message or "Input:"))
    if options.default then
        io.write(" [" .. options.default .. "]")
    end
    io.write(": ")
    local value = io.read()
    if value == "" and options.default then
        value = options.default
    end
    return value
end

--- 显示终端文件选择
---@private
function XiYuanDialog:_show_terminal_file(options)
    io.write("Enter file path: ")
    local path = io.read()
    return path
end

--- 显示终端文件夹选择
---@private
function XiYuanDialog:_show_terminal_folder(options)
    io.write("Enter folder path: ")
    local path = io.read()
    return path
end

--- 显示终端颜色选择
---@private
function XiYuanDialog:_show_terminal_color(options)
    io.write("Enter color (hex): ")
    local color = io.read()
    return color or options.value
end

--- 显示终端关于
---@private
function XiYuanDialog:_show_terminal_about(options)
    print("==================================")
    print("  " .. (options.title or "About"))
    print("==================================")
    print(options.message or "")
    if options.version then
        print("Version: " .. options.version)
    end
    return XiYuanDialog.BUTTON.OK
end

--- 显示终端进度
---@private
function XiYuanDialog:_show_terminal_progress(options)
    local progress = {
        value = options.value,
        message = options.message,
        cancel_callback = nil,
    }

    local function update(value, message)
        progress.value = value
        progress.message = message
        io.write("\rProgress: " .. value .. "% " .. (message or ""))
        io.flush()
    end

    local function close()
        print("")
    end

    return progress, update, close
end

--- 显示终端自定义
---@private
function XiYuanDialog:_show_terminal_custom(dialog_type, options)
    return nil
end

------------------------------------------------------------------------------
-- 平台特定实现（需原生 GUI 库；TUI 模式通过 CLI 交互回退）
------------------------------------------------------------------------------

function XiYuanDialog:_platform_show_message(options)
    -- 回退到控制台输出
    print("[DIALOG] " .. (options.title or "Message") .. ": " .. (options.text or ""))
    return { response = 0 }
end

function XiYuanDialog:_platform_show_confirm(options)
    io.write((options.text or "Confirm?") .. " (y/N): ")
    local input = io.read()
    return { confirmed = input and input:lower() == "y" }
end

function XiYuanDialog:_platform_show_input(options)
    io.write((options.text or "Input") .. ": ")
    local input = io.read()
    return { text = input or "" }
end

function XiYuanDialog:_platform_show_file(options)
    -- 文件选择需要原生后端，返回 nil
    return nil
end

function XiYuanDialog:_platform_show_folder(options)
    return nil
end

function XiYuanDialog:_platform_show_color(options)
    return { color = "#000000" }
end

function XiYuanDialog:_platform_show_about(options)
    print(string.format("XiYuan Mailbox v3.3.0\n汐源邮箱 - 潮汐之源，连接无限"))
    return true
end

function XiYuanDialog:_platform_show_progress(options)
    -- 控制台进度条
    local total = options.total or 100
    local current = options.current or 0
    local pct = math.floor(current / total * 100)
    io.write(string.format("\r[%-50s] %d%%", string.rep("=", pct // 2), pct))
    if pct >= 100 then io.write("\n") end
    return true
end
function XiYuanDialog:_platform_show_custom(dialog_type, options) end

------------------------------------------------------------------------------
-- 常用对话框快捷方法
------------------------------------------------------------------------------

--- 显示错误对话框
---@param message string 错误消息
---@param title string|nil 标题
function XiYuanDialog:error(message, title)
    return self:show_message({
        type = XiYuanDialog.MESSAGE_TYPE.ERROR,
        title = title or "Error",
        message = message,
    })
end

--- 显示警告对话框
---@param message string 警告消息
---@param title string|nil 标题
function XiYuanDialog:warning(message, title)
    return self:show_message({
        type = XiYuanDialog.MESSAGE_TYPE.WARNING,
        title = title or "Warning",
        message = message,
    })
end

--- 显示信息对话框
---@param message string 信息消息
---@param title string|nil 标题
function XiYuanDialog:info(message, title)
    return self:show_message({
        type = XiYuanDialog.MESSAGE_TYPE.INFO,
        title = title or "Information",
        message = message,
    })
end

--- 显示问题对话框
---@param message string 问题消息
---@param title string|nil 标题
function XiYuanDialog:question(message, title)
    return self:show_message({
        type = XiYuanDialog.MESSAGE_TYPE.QUESTION,
        title = title or "Question",
        message = message,
    })
end

--- 显示保存文件对话框
---@param options table|nil 选项
---@return string|nil, string|nil
function XiYuanDialog:save_file(options)
    options = options or {}
    options.title = options.title or "Save File"
    return self:show_file(options)
end

--- 显示打开文件对话框
---@param options table|nil 选项
---@return string|nil, string|nil
function XiYuanDialog:open_file(options)
    options = options or {}
    options.title = options.title or "Open File"
    return self:show_file(options)
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanDialog

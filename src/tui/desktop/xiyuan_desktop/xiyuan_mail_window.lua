--[[
  xiyuan_desktop/xiyuan_mail_window.lua - 邮件主窗口组件

  整合文件夹列表、邮件列表、邮件阅读器为一个完整的邮件界面
]]

local EventBus = require("tui.desktop.xiyuan_desktop.event_bus")

local MailList = require("src.ui.xiyuan_widget.maillist")
local MailView = require("src.ui.xiyuan_widget.mailview")
local FolderList = require("src.ui.xiyuan_widget.folderlist")

local MailWindow = {}
MailWindow.__index = MailWindow

-- 视图模式
MailWindow.VIEW_MODE = {
    THREE_PANE = "three_pane",     -- 三栏视图
    LIST_ONLY = "list_only",      -- 仅列表
    READING = "reading",          -- 阅读视图
}

-- 创建邮件窗口
function MailWindow.new(config)
    local self = setmetatable({}, MailWindow)

    config = config or {}

    -- 窗口配置
    self.title = config.title or "汐源邮箱"
    self.width = config.width or 1200
    self.height = config.height or 800

    -- 回调
    self.on_folder_change = config.on_folder_change
    self.on_message_select = config.on_message_select
    self.on_message_double_click = config.on_message_double_click
    self.on_compose = config.on_compose
    self.on_reply = config.on_reply
    self.on_forward = config.on_forward
    self.on_delete = config.on_delete
    self.on_refresh = config.on_refresh
    self.on_search = config.on_search

    -- 状态
    self.current_folder_id = "inbox"
    self.selected_message = nil
    self.view_mode = config.view_mode or MailWindow.VIEW_MODE.THREE_PANE

    -- 布局比例
    self.folder_width = config.folder_width or 200
    self.list_width_ratio = config.list_width_ratio or 0.4
    self.read_width_ratio = config.read_width_ratio or 0.6

    -- 组件引用
    self.folder_list = nil
    self.mail_list = nil
    self.mail_view = nil
    self.status_info = {folder = "收件箱", count = 0}

    -- 事件总线
    self.event_bus = EventBus.new()

    return self
end

-- ============================================
-- 初始化
-- ============================================

function MailWindow:initialize()
    self:_create_folder_list()
    self:_create_mail_list()
    self:_create_mail_view()
    self:_setup_event_handlers()
end

-- 创建文件夹列表
function MailWindow:_create_folder_list()
    self.folder_list = FolderList.new({
        selected_id = self.current_folder_id,
        show_counts = true,
        on_folder_select = function(_, folder_id)
            self:on_folder_change_handler(folder_id)
        end
    })
end

-- 创建邮件列表
function MailWindow:_create_mail_list()
    self.mail_list = MailList.new({
        messages = {},
        sort_option = MailList.SORT.DATE_DESC,
        on_message_select = function(message, index)
            self:on_message_select_handler(message)
        end,
        on_message_activate = function(message, index)
            self:on_message_double_click_handler(message)
        end
    })
end

-- 创建邮件阅读器
function MailWindow:_create_mail_view()
    self.mail_view = MailView.new({
        message = nil,
        mode = MailView.MODE.PLAIN,
        show_toolbar = true,
        show_headers = true,
        show_attachments = true,
        on_reply = function(message)
            self:on_reply_handler(message)
        end,
        on_forward = function(message)
            self:on_forward_handler(message)
        end,
        on_delete = function(message)
            self:on_delete_handler(message)
        end,
        on_archive = function(message)
            self:on_archive_handler(message)
        end,
        on_decrypt = function(message, password)
            if self.on_decrypt then
                return self.on_decrypt(message, password)
            end
            return false, "未配置解密"
        end
    })
end

-- 设置事件处理器
function MailWindow:_setup_event_handlers()
    self.event_bus:on("folder:change", function(folder_id)
        self:switch_folder(folder_id)
    end)

    self.event_bus:on("mail:select", function(message)
        self:show_message(message)
    end)
end

-- ============================================
-- 事件处理
-- ============================================

function MailWindow:on_folder_change_handler(folder_id)
    -- 只处理回调，不重复调用 switch_folder
    -- switch_folder 已经在 set_selected_id 之后被调用
    self.current_folder_id = folder_id
    if self.on_folder_change then
        self.on_folder_change(folder_id)
    end
end

function MailWindow:on_message_select_handler(message)
    self.selected_message = message
    self.mail_view:set_message(message)
end

function MailWindow:on_message_double_click_handler(message)
    if self.on_message_double_click then
        self.on_message_double_click(message)
    end
end

function MailWindow:on_reply_click()
    if self.selected_message and self.on_reply then
        self.on_reply(self.selected_message)
    end
end

function MailWindow:on_forward_click()
    if self.selected_message and self.on_forward then
        self.on_forward(self.selected_message)
    end
end

function MailWindow:on_delete_click()
    if self.selected_message and self.on_delete then
        self.on_delete(self.selected_message)
    end
end

function MailWindow:on_archive_click()
    if self.selected_message and self.on_archive then
        self.on_archive(self.selected_message)
    end
end

function MailWindow:on_mark_click()
    if self.selected_message then
        self.mail_list:toggle_star(self.selected_message.id)
    end
end

function MailWindow:on_refresh_click()
    if self.on_refresh then
        self.on_refresh(self.current_folder_id)
    end
end

-- 回复处理器
function MailWindow:on_reply_handler(message)
    if self.on_reply then
        self.on_reply(message)
    end
end

-- 转发处理器
function MailWindow:on_forward_handler(message)
    if self.on_forward then
        self.on_forward(message)
    end
end

-- 删除处理器
function MailWindow:on_delete_handler(message)
    if self.on_delete then
        self.on_delete(message)
    end
end

-- 存档处理器
function MailWindow:on_archive_handler(message)
    if self.on_archive then
        self.on_archive(message)
    end
end

-- ============================================
-- 公共方法
-- ============================================

-- 切换文件夹
function MailWindow:switch_folder(folder_id)
    if folder_id then
        self.current_folder_id = folder_id
        self.folder_list:set_selected_id(folder_id)

        local folder = self.folder_list:get_folder_by_id(folder_id)
        if folder then
            self.status_info.folder = folder.name
        end
        return folder_id
    end
    return nil
end

-- 显示邮件
function MailWindow:show_message(message)
    self.selected_message = message
    self.mail_view:set_message(message)

    if message and message.unread then
        self.mail_list:mark_as_read(message.id)
    end
end

-- 设置邮件列表
function MailWindow:set_messages(messages)
    self.mail_list:set_messages(messages)
end

-- 添加邮件
function MailWindow:add_message(message)
    self.mail_list:add_message(message)
end

-- 移除邮件
function MailWindow:remove_message(message_id)
    if self.mail_list:remove_message(message_id) then
        if self.selected_message and self.selected_message.id == message_id then
            self.selected_message = nil
            self.mail_view:clear()
        end
        return true
    end
    return false
end

-- 更新文件夹计数
function MailWindow:update_folder_counts(counts)
    self.folder_list:update_counts(counts)
end

-- 设置搜索结果
function MailWindow:set_search_results(results)
    self.mail_list:set_messages(results)
end

-- 清除搜索
function MailWindow:clear_search()
    if self.on_folder_change then
        self.on_folder_change(self.current_folder_id)
    end
end

-- 获取当前选中的邮件
function MailWindow:get_selected_message()
    return self.selected_message
end

-- 获取当前文件夹 ID
function MailWindow:get_current_folder_id()
    return self.current_folder_id
end

-- ============================================
-- 导出
-- ============================================

return MailWindow

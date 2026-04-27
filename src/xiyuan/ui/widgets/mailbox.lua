--[[
    GUI Mailbox Widget
    GUI 邮箱专用控件

    Mailbox-specific widgets like mail list, mail preview
    邮件列表、邮件预览等邮箱专用控件
    New features: Virtual scrolling optimization, mail state management, quick actions
    新增：虚拟滚动优化、邮件状态管理、快捷操作
]]
local _M = {}
-- 引入基础模块
local Base = require("xiyuan.ui.core.base")
local Event = require("xiyuan.ui.core.event")
local Style = require("xiyuan.ui.core.style")
local List = require("xiyuan.ui.widgets.list")
--============================================
-- 邮件项数据结构
--============================================
_M.MailItem = {
    id = "",           -- 邮件ID
    from = "",         -- 发件人
    fromName = "",    -- 发件人显示名
    to = "",           -- 收件人
    subject = "",     -- 主题
    preview = "",      -- 预览文本
    date = "",         -- 日期
    time = "",         -- 时间
    size = "",         -- 大小
    sizeBytes = 0,     -- 大小（字节）
    unread = false,    -- 是否未读
    starred = false,   -- 是否星标
    attachment = false,-- 是否有附件
    selected = false,  -- 是否选中
    flagged = false,   -- 是否标记
    draft = false,     -- 是否草稿
    answered = false,  -- 是否已回复
    forwarded = false, -- 是否已转发
}
--[[
    创建邮件项
    @param data table 邮件数据
    @return table 邮件项
]]
function _M.newMailItem(data)
    local item = {}
    for k, v in pairs(_M.MailItem) do
        item[k] = data and data[k] or v
    end

    -- 格式化日期
    if item.date == "" and data and data.timestamp then
        item.date = os.date("%Y-%m-%d", data.timestamp)
        item.time = os.date("%H:%M", data.timestamp)
    end

    -- 格式化大小
    if item.size == "" and item.sizeBytes > 0 then
        item.size = _M.formatSize(item.sizeBytes)
    end

    return item
end
--[[
    格式化文件大小
    @param bytes number 字节数
    @return string 格式化后的大小
]]
function _M.formatSize(bytes)
    if bytes < 1024 then
        return bytes .. " B"
    elseif bytes < 1024 * 1024 then
        return string.format("%.1f KB", bytes / 1024)
    elseif bytes < 1024 * 1024 * 1024 then
        return string.format("%.1f MB", bytes / 1024 / 1024)
    else
        return string.format("%.1f GB", bytes / 1024 / 1024 / 1024)
    end
end
--============================================
-- 邮件列表
--============================================
--[[
    创建邮件列表
    @param options table 配置选项
    @return MailList
]]
function _M.newMailList(options)
    options = options or {}

    -- 使用基础列表，但配置邮件列
    options.columns = {
        { title = "status", data = "statusIcon", width = 2 },   -- 状态图标
        { title = "star", data = "starIcon", width = 1 },       -- 星标
        { title = "from", data = "from", width = 18 },          -- 发件人
        { title = "subject", data = "subject", width = 40 },   -- 主题
        { title = "date", data = "date", width = 12 },          -- 日期
        { title = "size", data = "size", width = 8 },           -- 大小
    }

    options.itemHeight = options.itemHeight or 2

    local mailList = List.new(options)
    setmetatable(mailList, { __index = _M.MailList })

    -- 邮件列表特定属性
    mailList.type = "MailList"
    mailList.filterType = "all"  -- all, unread, starred, flagged, draft
    mailList.searchQuery = ""

    -- 颜色配置
    mailList.colors = {
        unread = Style.color(255, 255, 255),
        read = Style.color(180, 180, 180),
        starred = Style.color(255, 215, 0),
        flagged = Style.color(255, 100, 100),
        attachment = Style.color(100, 180, 255),
        draft = Style.color(150, 150, 150),
        answered = Style.color(100, 200, 100),
        forwarded = Style.color(180, 100, 200),
    }

    -- 邮件计数
    mailList.unreadCount = 0
    mailList.totalCount = 0

    -- 过滤器
    mailList._filteredItems = nil

    -- 绑定邮件特定事件
    mailList:_bindMailEvents()

    return mailList
end
-- MailList 继承自 List
_M.MailList = setmetatable({}, { __index = List.List })
--[[
    绑定邮件特定事件
]]
function _M.MailList:_bindMailEvents()
    -- 双击打开邮件
    Event.on(self, Event.EventType.CLICK, function(event)
        local item = self:getItemAtPosition(event.pos.y)
        if item then
            -- 双击检测
            local now = os.time()
            if self._lastClickIndex == item.index and now - (self._lastClickTime or 0) < 0.3 then
                if self.onMailOpen then
                    self:onMailOpen(item.index, item.data)
                end
                self._lastClickIndex = nil
            else
                self._lastClickIndex = item.index
                self._lastClickTime = now
            end
        end
    end)

    -- 右键菜单（通过长按模拟）
    Event.on(self, "longpress", function(event)
        local item = self:getItemAtPosition(event.pos.y)
        if item and self.onMailContextMenu then
            self:onMailContextMenu(item.index, item.data, event)
        end
    end)
end
--============================================
-- 邮件数据管理
--============================================
--[[
    添加邮件
    @param mail table 邮件数据
]]
function _M.MailList:addMail(mail)
    local item = _M.newMailItem(mail)
    self:addItem(item)
    self:_updateMailCounts()
    self:_invalidateFilter()
end
--[[
    批量添加邮件
    @param mails table 邮件列表
]]
function _M.MailList:addMails(mails)
    for _, mail in ipairs(mails) do
        self:addMail(mail)
    end
end
--[[
    设置邮件列表
    @param mails table 邮件列表
]]
function _M.MailList:setMails(mails)
    self:clear()
    for _, mail in ipairs(mails) do
        self:addMail(mail)
    end
    self:_updateMailCounts()
end
--[[
    获取邮件
    @param index number 索引
    @return table|nil 邮件数据
]]
function _M.MailList:getMail(index)
    return self:getItem(index)
end
--[[
    删除邮件
    @param index number 索引
]]
function _M.MailList:deleteMail(index)
    self:removeItem(index)
    self:_updateMailCounts()
end
--[[
    删除选中邮件
]]
function _M.MailList:deleteSelectedMail()
    if self.selectedIndex > 0 then
        self:deleteMail(self.selectedIndex)
    end
end
--============================================
-- 过滤器
--============================================
--[[
    设置过滤器
    @param filterType string 过滤类型
    @param searchQuery string 搜索关键词
]]
function _M.MailList:setFilter(filterType, searchQuery)
    self.filterType = filterType or "all"
    self.searchQuery = searchQuery or ""
    self:_invalidateFilter()
end
--[[
    使过滤器失效
]]
function _M.MailList:_invalidateFilter()
    self._filteredItems = nil
    self:_applyFilter()
end
--[[
    应用过滤器
]]
function _M.MailList:_applyFilter()
    if self._filteredItems then return end

    local filtered = {}

    for _, item in ipairs(self.items) do
        local match = true

        -- 类型过滤
        if self.filterType == "unread" then
            match = item.unread
        elseif self.filterType == "starred" then
            match = item.starred
        elseif self.filterType == "flagged" then
            match = item.flagged
        elseif self.filterType == "draft" then
            match = item.draft
        end

        -- 搜索过滤
        if match and self.searchQuery ~= "" then
            local query = self.searchQuery:lower()
            match = item.subject:lower():find(query) or
                    item.from:lower():find(query) or
                    item.preview:lower():find(query)
        end

        if match then
            table.insert(filtered, item)
        end
    end

    self._filteredItems = filtered
end
--[[
    获取过滤后的项
    @return table 过滤后的邮件列表
]]
function _M.MailList:getFilteredItems()
    self:_applyFilter()
    return self._filteredItems or self.items
end
--============================================
-- 邮件状态管理
--============================================
--[[
    标记邮件为已读
    @param index number 索引
]]
function _M.MailList:markAsRead(index)
    local mail = self:getItem(index)
    if mail then
        mail.unread = false
        self:_updateItemDirty(index)
        self:_updateMailCounts()
    end
end
--[[
    标记邮件为未读
    @param index number 索引
]]
function _M.MailList:markAsUnread(index)
    local mail = self:getItem(index)
    if mail then
        mail.unread = true
        self:_updateItemDirty(index)
        self:_updateMailCounts()
    end
end
--[[
    切换已读/未读状态
    @param index number 索引
]]
function _M.MailList:toggleRead(index)
    local mail = self:getItem(index)
    if mail then
        mail.unread = not mail.unread
        self:_updateItemDirty(index)
        self:_updateMailCounts()
    end
end
--[[
    切换星标状态
    @param index number 索引
]]
function _M.MailList:toggleStar(index)
    local mail = self:getItem(index)
    if mail then
        mail.starred = not mail.starred
        self:_updateItemDirty(index)
    end
end
--[[
    切换标记状态
    @param index number 索引
]]
function _M.MailList:toggleFlag(index)
    local mail = self:getItem(index)
    if mail then
        mail.flagged = not mail.flagged
        self:_updateItemDirty(index)
    end
end
--============================================
-- 邮件计数
--============================================
--[[
    更新邮件计数
]]
function _M.MailList:_updateMailCounts()
    local unread = 0
    local total = #self.items

    for _, mail in ipairs(self.items) do
        if mail.unread then
            unread = unread + 1
        end
    end

    self.unreadCount = unread
    self.totalCount = total

    self:emit("countChanged", self.unreadCount, self.totalCount)
end
--============================================
-- 渲染优化
--============================================
--[[
    更新单项渲染
    @param index number 索引
]]
function _M.MailList:_updateItemDirty(_)
    self:mark_dirty()
end
--[[
    渲染邮件项
    @param renderer table 渲染器
    @param x number X 坐标
    @param y number Y 坐标
    @param index number 索引
    @param item table 项数据
]]
function _M.MailList:_renderItem(renderer, x, y, index, item)
    -- 计算图标
    local statusIcon = " "
    if item.unread then
        statusIcon = "●"
    elseif item.draft then
        statusIcon = "📝"
    end

    local starIcon = item.starred and "★" or " "

    -- 状态图标颜色
    local statusFg = self.colors.read
    if item.unread then
        statusFg = self.colors.unread
    elseif item.draft then
        statusFg = self.colors.draft
    end

    -- 确定颜色
    local bg = self.colors.itemBg
    local fg = self.colors.fg

    if index == self.selectedIndex then
        bg = self.colors.itemSelected
        fg = self.colors.itemSelectedText
    elseif index == self.hoverIndex then
        bg = self.colors.itemHover
    end

    -- 未读高亮
    if item.unread and index ~= self.selectedIndex then
        fg = Style.color(255, 255, 255)
    end

    -- 绘制背景
    renderer:fill(x + 1, y, self.width - 2, self.itemHeight, " ", bg)

    -- 绘制内容
    local colX = x + 1

    -- 状态图标
    renderer:text(colX, y, statusIcon, statusFg, bg)
    colX = colX + 2

    -- 星标
    renderer:text(colX, y, starIcon, self.colors.starred, bg)
    colX = colX + 1

    -- 发件人
    local fromText = item.from or ""
    if item.fromName and item.fromName ~= "" then
        fromText = item.fromName
    end
    renderer:text(colX, y, _M.truncateText(fromText, 18), fg, bg)
    colX = colX + 18

    -- 主题
    local subjectText = item.subject or ""
    if item.unread then
        subjectText = "📧 " .. subjectText  -- 未读标记
    end
    if item.attachment then
        subjectText = subjectText .. " 📎"  -- 附件标记
    end
    renderer:text(colX, y, _M.truncateText(subjectText, 40), fg, bg)
    colX = colX + 40

    -- 日期
    renderer:text(colX, y, item.date or "", fg, bg)
    colX = colX + 12

    -- 大小
    renderer:text(colX, y, item.size or "", fg, bg)
end
--============================================
-- 邮件预览面板
--============================================
--[[
    创建邮件预览面板
    @param options table 配置选项
    @return MailPreview
]]
function _M.newMailPreview(options)
    options = options or {}

    local preview = Base.new()
    setmetatable(preview, { __index = _M.MailPreview })

    -- 预览面板特定属性
    preview.type = "MailPreview"
    preview.width = options.width or 60
    preview.height = options.height or 15
    preview.currentMail = nil

    -- 颜色
    preview.colors = {
        headerBg = Style.color(40, 40, 40),
        headerFg = Style.color(255, 255, 255),
        bodyBg = Style.color(30, 30, 30),
        bodyFg = Style.color(220, 220, 220),
        subjectFg = Style.color(255, 255, 255),
        metaFg = Style.color(180, 180, 180),
    }

    -- 启用事件
    Event.enable_events(preview)

    return preview
end
_M.MailPreview = setmetatable({}, { __index = Base.Widget })
--[[
    设置邮件
    @param mail table 邮件数据
]]
function _M.MailPreview:setMail(mail)
    self.currentMail = mail
    self:mark_dirty()
    self:emit("mailChanged", mail)
end
--[[
    清空预览
]]
function _M.MailPreview:clear()
    self.currentMail = nil
    self:mark_dirty()
end
--[[
    渲染预览面板
    @param renderer table 渲染器
    @param theme table 主题
]]
function _M.MailPreview:render(renderer,_)
    if not self.flags.visible then return end

    local x, y = self.x, self.y

    -- 清空区域
    renderer:fill(x, y, self.width, self.height, " ", self.colors.bodyBg)

    -- 渲染边框
    renderer:border(x, y, self.width, self.height, "single", self.colors.headerBg)

    if self.currentMail then
        self:_renderMailHeader(renderer, x, y)
        self:_renderMailBody(renderer, x, y)
    else
        self:_renderEmptyState(renderer, x, y)
    end
end
--[[
    渲染邮件头部
]]
function _M.MailPreview:_renderMailHeader(renderer, x, y)
    local mail = self.currentMail
    local headerY = y + 1
    local contentX = x + 1
    local contentWidth = self.width - 2

    -- 发件人
    renderer:text(contentX, headerY, "发件人:", self.colors.metaFg)
    renderer:text(contentX + 8, headerY, mail.from or "", self.colors.headerFg)
    headerY = headerY + 1

    -- 收件人
    renderer:text(contentX, headerY, "收件人:", self.colors.metaFg)
    renderer:text(contentX + 8, headerY, mail.to or "", self.colors.headerFg)
    headerY = headerY + 1

    -- 主题
    renderer:text(contentX, headerY, "主  题:", self.colors.metaFg)
    renderer:text(contentX + 8, headerY, mail.subject or "", self.colors.subjectFg)
    headerY = headerY + 1

    -- 时间
    renderer:text(contentX, headerY, "时  间:", self.colors.metaFg)
    renderer:text(contentX + 8, headerY, (mail.date or "") .. " " .. (mail.time or ""), self.colors.metaFg)
    headerY = headerY + 1

    -- 分隔线
    headerY = headerY + 1
    for i = 0, contentWidth - 1 do
        renderer:text(x + 1 + i, headerY, "─", self.colors.metaFg)
    end
end
--[[
    渲染邮件正文
]]
function _M.MailPreview:_renderMailBody(renderer, x, y)
    local mail = self.currentMail
    local bodyY = y + 7
    local maxY = y + self.height - 2
    local contentX = x + 1
    local contentWidth = self.width - 2

    -- 预览文本
    local preview = mail.preview or mail.body or "[无正文]"
    local lines = _M.wrapText(preview, contentWidth)

    for i, line in ipairs(lines) do
        if bodyY + i - 1 > maxY then break end
        renderer:text(contentX, bodyY + i - 1, line, self.colors.bodyFg)
    end
end
--[[
    渲染空状态
]]
function _M.MailPreview:_renderEmptyState(renderer, x, y)
    local centerX = x + (self.width // 2) - 5
    local centerY = y + (self.height // 2)

    renderer:text(centerX, centerY, "选择一个邮件查看", self.colors.metaFg)
end
--[[
    包装文本到多行
    @param text string 文本
    @param width number 最大宽度
    @return table 行列表
]]
function _M.wrapText(text, width)
    local lines = {}
    local currentLine = ""

    for i = 1, #text do
    -- [REFACTOR: deep nesting detected, depth=4]
        local char = text:sub(i, i)
        local charWidth = 1

        -- 简单的字符宽度估计
        local byte = string.byte(char)
        if byte > 127 then
            charWidth = 2
        end

        if _M.textWidth(currentLine) + charWidth > width then
            if currentLine ~= "" then
                table.insert(lines, currentLine)
                currentLine = ""
            end
        end

        currentLine = currentLine .. char
    end

    if currentLine ~= "" then
        table.insert(lines, currentLine)
    end

    return lines
end
--============================================
-- 邮箱侧边栏
--============================================
--[[
    创建邮箱侧边栏
    @param options table 配置选项
    @return MailboxSidebar
]]
function _M.newMailboxSidebar(options)
    options = options or {}

    local sidebar = Base.new()
    setmetatable(sidebar, { __index = _M.MailboxSidebar })

    sidebar.type = "MailboxSidebar"
    sidebar.width = options.width or 20
    sidebar.height = options.height or 30

    -- 邮箱文件夹
    sidebar.folders = {
        { id = "inbox", name = "收件箱", icon = "📥", count = 0 },
        { id = "sent", name = "已发送", icon = "📤", count = 0 },
        { id = "drafts", name = "草稿箱", icon = "📝", count = 0 },
        { id = "trash", name = "垃圾箱", icon = "🗑️", count = 0 },
        { id = "starred", name = "星标邮件", icon = "⭐", count = 0 },
    }

    sidebar.selectedFolder = "inbox"

    -- 颜色
    sidebar.colors = {
        bg = Style.color(35, 35, 35),
        fg = Style.color(200, 200, 200),
        selectedBg = Style.color(0, 80, 150),
        selectedFg = Style.color(255, 255, 255),
        hoverBg = Style.color(50, 50, 50),
    }

    -- 启用事件
    Event.enable_events(sidebar)

    return sidebar
end
_M.MailboxSidebar = setmetatable({}, { __index = Base.Widget })
--[[
    设置文件夹计数
    @param folderId string 文件夹ID
    @param count number 计数
]]
function _M.MailboxSidebar:setFolderCount(folderId, count)
    for _, folder in ipairs(self.folders) do
        if folder.id == folderId then
            folder.count = count
            self:mark_dirty()
            break
        end
    end
end
--[[
    选择文件夹
    @param folderId string 文件夹ID
]]
function _M.MailboxSidebar:selectFolder(folderId)
    if self.selectedFolder == folderId then return end

    self.selectedFolder = folderId
    self:mark_dirty()
    self:emit("folderSelected", folderId)
end
--[[
    渲染侧边栏
    @param renderer table 渲染器
    @param theme table 主题
]]
function _M.MailboxSidebar:render(renderer,_)
    if not self.flags.visible then return end

    local x, y = self.x, self.y

    -- 背景
    renderer:fill(x, y, self.width, self.height, " ", self.colors.bg)

    -- 文件夹列表
    local folderY = y + 1
    for _, folder in ipairs(self.folders) do
        local isSelected = folder.id == self.selectedFolder
        local bg = isSelected and self.colors.selectedBg or self.colors.bg
        local fg = isSelected and self.colors.selectedFg or self.colors.fg

        -- 文件夹行
        renderer:fill(x, folderY, self.width, 2, " ", bg)

        -- 图标和名称
        local name = folder.icon .. " " .. folder.name
        renderer:text(x + 1, folderY, name, fg, bg)

        -- 计数
        if folder.count > 0 then
            local countText = " (" .. folder.count .. ")"
            renderer:text(x + self.width - #countText - 1, folderY, countText, fg, bg)
        end

        folderY = folderY + 2
    end
end
--============================================
-- 导出
--============================================
_M.List = _M.MailList
return _M

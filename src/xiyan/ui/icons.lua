--[[
XiYuan Icons — 内嵌 SVG 图标库
Phosphor 风格线性图标 · 统一 24x24 画布 · 描边 1.5px
用于 IUP canvas 自绘或 TUI 字符渲染
]]

local icons = {}

-- 基本图标数据：{ viewBox, paths[] }
-- paths 中的字符串是 SVG d 属性数据

icons.inbox = [[M3 4h18a2 2 0 012 2v12a2 2 0 01-2 2H3a2 2 0 01-2-2V6a2 2 0 012-2zm0 2v2h18V6H3zm0 4v8h18v-8h-5l-2 2H8l-2-2H3z]]
icons.inbox_filled = icons.inbox  -- 备用

icons.send = [[M2 21l19-9L2 3v7l12 2-12 2v7z]]
icons.sent = icons.send
icons.outbox = icons.send

icons.draft = [[M14 2H6a2 2 0 00-2 2v16a2 2 0 002 2h12a2 2 0 002-2V8l-6-6zM6 20V4h7v5h5v11H6zm2-6h8v2H8v-2zm0-4h4v2H8v-2z]]
icons.drafts = icons.draft

icons.trash = [[M3 6h18M8 6V4a2 2 0 012-2h4a2 2 0 012 2v2m3 0v14a2 2 0 01-2 2H7a2 2 0 01-2-2V6h14M10 11v6M14 11v6]]
icons.delete = icons.trash

icons.archive = [[M3 4h18v4H3V4zm2 6h14v8a2 2 0 01-2 2H7a2 2 0 01-2-2v-8zm4 3h6v2H9v-2z]]
icons.archive_box = icons.archive

icons.spam = [[M12 2l9 4v6c0 5.5-3.8 10.7-9 12-5.2-1.3-9-6.5-9-12V6l9-4zm0 2.2L5 6.3V12c0 4.5 3 9 7 10.7 4-1.7 7-6.2 7-10.7V6.3l-7-4.1zM8 9h8v2H8V9zm0 4h8v2H8v-2z]]

icons.star = [[M12 2l2.4 7.4h7.6l-6 4.6 2.4 7.4L12 17l-6.4 4.6L8 14.2l-6-4.6h7.6L12 2z]]
icons.star_filled = [[M12 2l2.4 7.4h7.6l-6 4.6 2.4 7.4L12 17l-6.4 4.6L8 14.2l-6-4.6h7.6L12 2z]]

icons.attachment = [[M21 7l-9 9a5 5 0 01-7-7l9-9a3 3 0 014 4l-9 9a1 1 0 01-1.4-1.4l8-8]]

icons.encrypt = [[M8 11V7a4 4 0 018 0v4m-4 2v2m4-2a2 2 0 012 2v4a2 2 0 01-2 2H6a2 2 0 01-2-2v-4a2 2 0 012-2h10z]]
icons.lock = icons.encrypt
icons.encrypted = icons.encrypt

icons.reply = [[M2 12l7-7v4c5 0 8 0 11 6-2-4-6-5-11-5v4l-7-2z]]
icons.reply_all = [[M2 12l5-5v3c3 0 6 0 9 4-1.5-2.5-4-3-9-3v3l-5-2zm8 0l5-5v3h5l-5 5v-3h-5z]]

icons.forward = [[M22 12l-7 7v-4c-5 0-8 0-11-6 2 4 6 5 11 5v4l7-6z]]

icons.compose = [[M3 17.25V21h3.75L17.81 9.94l-3.75-3.75L3 17.25zM20.71 7.04a1 1 0 000-1.41l-2.34-2.34a1 1 0 00-1.41 0l-1.83 1.83 3.75 3.75 1.83-1.83z]]
icons.edit = icons.compose
icons.new_mail = icons.compose

icons.search = [[M21 21l-4.35-4.35M19 11a8 8 0 11-16 0 8 8 0 0116 0z]]

icons.contact = [[M20 21v-2a4 4 0 00-4-4H8a4 4 0 00-4 4v2M12 11a4 4 0 100-8 4 4 0 000 8z]]
icons.contacts = [[M17 21v-2a4 4 0 00-3-3.87M13 7a4 4 0 00-8 0 4 4 0 004 4 4 4 0 004-4zm8 2a3 3 0 00-3-3M20 13h0M9 21v-2a4 4 0 013-3.87]]

icons.calendar = [[M8 2v3M16 2v3M3 9h18M21 8.5V17a4 4 0 01-4 4H7a4 4 0 01-4-4V8.5a2.5 2.5 0 012.5-2.5h13A2.5 2.5 0 0121 8.5z]]

icons.settings = [[M12 15a3 3 0 100-6 3 3 0 000 6zm9.4-2.6a9.2 9.2 0 00-.8-2l1.8-1.3-1.5-2.6-2.3.7a8.5 8.5 0 00-1.7-1l-.3-2.4h-3l-.3 2.4a8.1 8.1 0 00-1.7 1l-2.4-.7-1.4 2.5 1.8 1.4a8.2 8.2 0 00-.6 2L7 14v3l2.3.3a8.7 8.7 0 00.6 1.7l-1.8 1.4 1.5 2.6 2.4-.7a8.5 8.5 0 001.7 1l.4 2.3h2.9l.4-2.3a8.5 8.5 0 001.7-1l2.3.7 1.5-2.6-1.8-1.3a9.2 9.2 0 00.8-2l2.1-.2V12.5l-2.2-.1z]]
icons.gear = icons.settings

icons.folder = [[M2 5a2 2 0 012-2h5l2 2h8a2 2 0 012 2v10a2 2 0 01-2 2H4a2 2 0 01-2-2V5z]]
icons.folder_open = [[M2 5a2 2 0 012-2h5l2 2h8a2 2 0 012 2v2H2V5zm0 4h20l-1.6 8a2 2 0 01-2 1.6H5.6a2 2 0 01-2-1.6L2 9z]]

icons.label = [[M20 10l-8 8H3v-9l8-8 9 9-9 9v-2l7-7-7-7H5v7h5l2-2 6 6z]]
icons.tag = icons.label

icons.check = [[M5 13l4 4L19 7]]
icons.check_circle = [[M12 2a10 10 0 100 20 10 10 0 000-20zm5.6 8.6l-7 7L7 14]]

icons.close = [[M18 6L6 18M6 6l12 12]]

icons.arrow_down = [[M6 9l6 6 6-6]]
icons.arrow_up = [[M18 15l-6-6-6 6]]
icons.arrow_left = [[M15 6l-6 6 6 6]]
icons.arrow_right = [[M9 6l6 6-6 6]]
icons.chevron_down = icons.arrow_down
icons.chevron_right = icons.arrow_right
icons.chevron_left = icons.arrow_left

icons.plus = [[M12 5v14M5 12h14]]
icons.minus = [[M5 12h14]]

icons.more = [[M12 13a1 1 0 100-2 1 1 0 000 2zm7 0a1 1 0 100-2 1 1 0 000 2zM5 13a1 1 0 100-2 1 1 0 000 2z]]
icons.dots = icons.more

icons.menu = [[M4 6h16M4 12h16M4 18h16]]
icons.hamburger = icons.menu

icons.home = [[M3 9l9-7 9 7v11a2 2 0 01-2 2H5a2 2 0 01-2-2V9zm4 11h3v-6h4v6h3v-9.2L12 5.7 7 10.8V20z]]

icons.help = [[M12 2a10 10 0 100 20 10 10 0 000-20zm0 15h0m0-4a3 3 0 01.8-2.2L14 9.5a2 2 0 00-3-3L9.5 8]]
icons.question = icons.help

icons.info = [[M12 2a10 10 0 100 20 10 10 0 000-20zm1 14h-2v-4h2v4zm0-6h-2V8h2v2z]]

icons.warning = [[M12 2L2 22h20L12 2zm0 4v8m0 4h0]]

icons.refresh = [[M1 12a11 11 0 0122 0 11 11 0 01-22 0h0m2 0a9 9 0 0018 0 9 9 0 00-18 0zm13-10l-4 4h3a7 7 0 01-7 7]]
icons.sync = icons.refresh

icons.eye = [[M1 12s4-8 11-8 11 8 11 8-4 8-11 8-11-8-11-8zm11 3a3 3 0 100-6 3 3 0 000 6z]]
icons.eye_off = [[M14.1 9.9l-4.2 4.2M9.9 9.9l4.2 4.2M3 3l18 18M10.6 6.2c.5-.1 1-.2 1.4-.2 7 0 11 8 11 8s-.7 1.4-1.9 3M6.4 8.6A11.3 11.3 0 001 12s4 8 11 8c1.2 0 2.3-.2 3.3-.6M4.2 4.2l15.6 15.6]]

icons.copy = [[M8 5H5a2 2 0 00-2 2v12a2 2 0 002 2h12a2 2 0 002-2v-3M16 3H9a2 2 0 00-2 2v10a2 2 0 002 2h7a2 2 0 002-2V5a2 2 0 00-2-2z]]

icons.print = [[M6 9V3h12v6M6 17H4a2 2 0 01-2-2v-5a2 2 0 012-2h16a2 2 0 012 2v5a2 2 0 01-2 2h-2M6 13h12v8H6v-8z]]

icons.move = [[M12 2v20M2 12h20M7 7l5-5 5 5M7 17l5 5 5-5]]

icons.rule = [[M9 5H7a2 2 0 00-2 2v12a2 2 0 002 2h10a2 2 0 002-2V7a2 2 0 00-2-2h-2M9 5a2 2 0 002 2h2a2 2 0 002-2M9 5a2 2 0 012-2h2a2 2 0 012 2m-6 9l2 2 4-4]]
icons.filter = icons.rule

icons.spinner = [[M12 4V2m0 20v-2m8-8h2M2 12h2m12.7 7.3l1.4 1.4M7.3 4.9L5.9 3.5m12.7-1.4l1.4 1.4M4.9 16.7l-1.4 1.4]]

icons.download = [[M12 3v14M7 12l5 5 5-5M5 20h14]]
icons.upload = [[M12 17V3M7 8l5-5 5 5M5 20h14]]

icons.link = [[M10 13a5 5 0 007.1.2l3-3a5 5 0 00-7.1-7.1l-1.6 1.6M14 11a5 5 0 00-7.1-.2l-3 3a5 5 0 007.1 7.1l1.6-1.6]]

icons.palette = [[M12 2a10 10 0 100 20h0a2 2 0 002-2v-1a1 1 0 011-1h2.3a4.7 4.7 0 004.7-4.7A10 10 0 0012 2zM7 13a1.5 11.5 0 100-3 1.5 11.5 0 000 3zm8 0a1.5 11.5 0 100-3 1.5 11.5 0 000 3zm-4 3a1.5 11.5 0 100-3 1.5 11.5 0 000 3z]]
icons.theme = icons.palette

icons.night = [[M21 12.8A9 9 0 1111.2 3a7 7 0 009.8 9.8z]]
icons.day = [[M12 17a5 5 0 100-10 5 5 0 000 10zm0-15v2m0 16v2M2 12h2m16 0h2M4.9 4.9l1.4 1.4M17.7 17.7l1.4 1.4M4.9 19.1l1.4-1.4M17.7 6.3l1.4-1.4]]

icons.logout = [[M9 21H5a2 2 0 01-2-2V5a2 2 0 012-2h4M16 17l5-5-5-5M21 12H9]]

icons.user = [[M20 21v-2a4 4 0 00-4-4H8a4 4 0 00-4 4v2M12 11a4 4 0 100-8 4 4 0 000 8z]]
icons.profile = icons.user

icons.bell = [[M18 8A6 6 0 006 8c0 7-3 9-3 9h18s-3-2-3-9M13.7 21a2 2 0 01-3.4 0]]
icons.notification = icons.bell

icons.keyboard = [[M4 7h16a2 2 0 012 2v8a2 2 0 01-2 2H4a2 2 0 01-2-2V9a2 2 0 012-2zm3 4h2M9 13H7m4-2h2m-2 3h2m4-3h2m-2 3h2m-8-2v-2h2v2h-2zm6 0v-2h2v2h-2z]]

icons.globe = [[M12 2a10 10 0 100 20 10 10 0 000-20zM2 12h20M12 2a15.3 15.3 0 014 10 15.3 15.3 0 01-4 10 15.3 15.3 0 01-4-10 15.3 15.3 0 014-10z]]
icons.language = icons.globe

icons.code = [[M16 18l6-6-6-6M8 6l-6 6 6 6]]

icons.database = [[M4 6a2 2 0 012-2h12a2 2 0 012 2v12a2 2 0 01-2 2H6a2 2 0 01-2-2V6zm4 6h8M8 10h8M8 14h4]]

icons.clock = [[M12 2a10 10 0 100 20 10 10 0 000-20zm0 4v6l4 2]]

icons.offline = [[M1 1l22 22M16.7 16.7A5 5 0 107.3 7.3M12 7V3M4.9 4.9L2 7.8M19.1 4.9L22 7.8M5 12H1M23 12h-4]]

icons.plugin = [[M12 2l2 4h4l-3 3 1 7-4-2-4 2 1-7-3-3h4l2-4z]]
icons.extension = icons.plugin

-- 获取图标 SVG 路径
function icons.get(name)
    return icons[name]
end

-- 检查图标是否存在
function icons.has(name)
    return icons[name] ~= nil
end

-- 列出所有可用图标
function icons.list()
    local result = {}
    for name, _ in pairs(icons) do
        if type(icons[name]) == "string" and name ~= "get" and name ~= "has" and name ~= "list" then
            table.insert(result, name)
        end
    end
    table.sort(result)
    return result
end

return icons

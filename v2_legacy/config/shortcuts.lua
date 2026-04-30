#[[
  shortcuts.lua - 汐源邮箱快捷键配置

  自定义快捷键配置
]]

--[[
  快捷键格式:
  {
    key = "键名",
    modifiers = { "ctrl", "shift", "alt", "meta" },
    action = "action_name",
    description = "描述"
  }

  常用键名:
  - 字母: a-z
  - 数字: 0-9
  - 功能键: f1-f12
  - 方向键: up, down, left, right
  - 控制键: enter, space, tab, escape, backspace, delete, insert
  - 标点: home, end, pageup, pagedown

  修饰符:
  - ctrl: Ctrl 键
  - shift: Shift 键
  - alt: Alt/Option 键
  - meta: Command 键 (macOS) / Super 键 (Linux)
]]

-- 全局快捷键
local shortcuts = {
    -- 文件操作
    {
        key = "n",
        modifiers = { "ctrl" },
        action = "file.new",
        description = "新建邮件",
    },
    {
        key = "o",
        modifiers = { "ctrl" },
        action = "file.open",
        description = "打开附件",
    },
    {
        key = "s",
        modifiers = { "ctrl" },
        action = "file.save",
        description = "保存草稿",
    },
    {
        key = "w",
        modifiers = { "ctrl" },
        action = "file.close",
        description = "关闭窗口",
    },
    {
        key = "q",
        modifiers = { "ctrl" },
        action = "file.quit",
        description = "退出程序",
    },

    -- 编辑操作
    {
        key = "z",
        modifiers = { "ctrl" },
        action = "edit.undo",
        description = "撤销",
    },
    {
        key = "z",
        modifiers = { "ctrl", "shift" },
        action = "edit.redo",
        description = "重做",
    },
    {
        key = "x",
        modifiers = { "ctrl" },
        action = "edit.cut",
        description = "剪切",
    },
    {
        key = "c",
        modifiers = { "ctrl" },
        action = "edit.copy",
        description = "复制",
    },
    {
        key = "v",
        modifiers = { "ctrl" },
        action = "edit.paste",
        description = "粘贴",
    },
    {
        key = "a",
        modifiers = { "ctrl" },
        action = "edit.select_all",
        description = "全选",
    },
    {
        key = "f",
        modifiers = { "ctrl" },
        action = "edit.find",
        description = "查找",
    },

    -- 邮件操作
    {
        key = "r",
        modifiers = { "ctrl" },
        action = "mail.reply",
        description = "回复",
    },
    {
        key = "r",
        modifiers = { "ctrl", "shift" },
        action = "mail.reply_all",
        description = "回复全部",
    },
    {
        key = "f",
        modifiers = { "ctrl", "shift" },
        action = "mail.forward",
        description = "转发",
    },
    {
        key = "d",
        modifiers = { "ctrl" },
        action = "mail.delete",
        description = "删除",
    },
    {
        key = "e",
        modifiers = { "ctrl" },
        action = "mail.archive",
        description = "归档",
    },
    {
        key = "i",
        modifiers = { "ctrl" },
        action = "mail.mark_important",
        description = "标记重要",
    },
    {
        key = "m",
        modifiers = { "ctrl" },
        action = "mail.move",
        description = "移动到",
    },
    {
        key = "j",
        modifiers = { "ctrl" },
        action = "mail.junk",
        description = "标记垃圾邮件",
    },
    {
        key = "u",
        modifiers = { "ctrl" },
        action = "mail.mark_unread",
        description = "标记未读",
    },
    {
        key = "enter",
        modifiers = { "ctrl" },
        action = "mail.open",
        description = "打开邮件",
    },

    -- 文件夹操作
    {
        key = "g",
        modifiers = { "ctrl" },
        action = "folder.goto",
        description = "跳转到文件夹",
    },
    {
        key = "1",
        modifiers = { "ctrl" },
        action = "folder.inbox",
        description = "收件箱",
    },
    {
        key = "2",
        modifiers = { "ctrl" },
        action = "folder.sent",
        description = "已发送",
    },
    {
        key = "3",
        modifiers = { "ctrl" },
        action = "folder.drafts",
        description = "草稿箱",
    },
    {
        key = "4",
        modifiers = { "ctrl" },
        action = "folder.trash",
        description = "垃圾箱",
    },

    -- 同步操作
    {
        key = "l",
        modifiers = { "ctrl" },
        action = "sync.sync",
        description = "同步邮件",
    },
    {
        key = "l",
        modifiers = { "ctrl", "shift" },
        action = "sync.sync_all",
        description = "同步所有账户",
    },

    -- 搜索
    {
        key = "k",
        modifiers = { "ctrl" },
        action = "search.focus",
        description = "聚焦搜索框",
    },
    {
        key = "k",
        modifiers = { "ctrl", "shift" },
        action = "search.advanced",
        description = "高级搜索",
    },

    -- 视图操作
    {
        key = "h",
        modifiers = { "ctrl" },
        action = "view.toggle_sidebar",
        description = "切换侧边栏",
    },
    {
        key = "v",
        modifiers = { "ctrl", "shift" },
        action = "view.toggle_preview",
        description = "切换预览窗格",
    },
    {
        key = "1",
        modifiers = { "ctrl", "shift" },
        action = "view.compact",
        description = "紧凑视图",
    },
    {
        key = "2",
        modifiers = { "ctrl", "shift" },
        action = "view.comfortable",
        description = "舒适视图",
    },
    {
        key = "t",
        modifiers = { "ctrl" },
        action = "view.toggle_threads",
        description = "切换会话模式",
    },

    -- 邮件列表导航
    {
        key = "j",
        modifiers = { },
        action = "list.next",
        description = "下一封邮件",
    },
    {
        key = "k",
        modifiers = { },
        action = "list.previous",
        description = "上一封邮件",
    },
    {
        key = "o",
        modifiers = { },
        action = "list.open",
        description = "打开选中邮件",
    },
    {
        key = "escape",
        modifiers = { },
        action = "list.back",
        description = "返回列表",
    },
    {
        key = "home",
        modifiers = { },
        action = "list.first",
        description = "第一封邮件",
    },
    {
        key = "end",
        modifiers = { },
        action = "list.last",
        description = "最后一封邮件",
    },
    {
        key = "pageup",
        modifiers = { },
        action = "list.page_up",
        description = "上一页",
    },
    {
        key = "pagedown",
        modifiers = { },
        action = "list.page_down",
        description = "下一页",
    },
    {
        key = "space",
        modifiers = { },
        action = "list.page_down",
        description = "下一页",
    },

    -- 星标和标记
    {
        key = "s",
        modifiers = { },
        action = "mail.toggle_star",
        description = "切换星标",
    },
    {
        key = "plus",
        modifiers = { "ctrl" },
        action = "mail.flag",
        description = "添加标记",
    },
    {
        key = "minus",
        modifiers = { "ctrl" },
        action = "mail.unflag",
        description = "移除标记",
    },

    -- 帮助和设置
    {
        key = ",",
        modifiers = { "ctrl" },
        action = "settings.open",
        description = "打开设置",
    },
    {
        key = "f1",
        modifiers = { },
        action = "help.contents",
        description = "帮助目录",
    },
    {
        key = "/",
        modifiers = { "ctrl" },
        action = "help.shortcuts",
        description = "快捷键帮助",
    },

    -- 写作
    {
        key = "enter",
        modifiers = { "ctrl", "shift" },
        action = "compose.send",
        description = "发送邮件",
    },
    {
        key = "d",
        modifiers = { "ctrl" },
        action = "compose.save_draft",
        description = "保存草稿",
    },
    {
        key = "escape",
        modifiers = { "ctrl" },
        action = "compose.discard",
        description = "放弃草稿",
    },
    {
        key = "tab",
        modifiers = { "ctrl" },
        action = "compose.next_field",
        description = "下一个字段",
    },
    {
        key = "tab",
        modifiers = { "ctrl", "shift" },
        action = "compose.prev_field",
        description = "上一个字段",
    },
    {
        key = "b",
        modifiers = { "ctrl" },
        action = "compose.add_attachment",
        description = "添加附件",
    },
}

-- 返回快捷键配置
return {
    shortcuts = shortcuts,
    version = "1.0",
}

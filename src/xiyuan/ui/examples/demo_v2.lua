--[[
    GUI Usage Demo
    GUI 使用示例

    Demonstrates various features of the new GUI framework
    展示新版本 GUI 框架的各种特性
]]
-- 引入模块
local Base = require("xiyuan.ui.core.base")
local Event = require("xiyuan.ui.core.event")
local Style = require("xiyuan.ui.core.style")
local Layout = require("xiyuan.ui.core.layout")
local TUI = require("xiyuan.ui.platform.tui")
local Mixin = require("xiyuan.lib.utils.mixin")
local Mailbox = require("xiyuan.ui.widgets.mailbox")
print("========================================")
print("  汐源Lua邮箱 GUI 特性演示")
print("========================================")
--============================================
-- 1. module() 工厂函数演示
--============================================
print("\n【1. module() 工厂函数】")
local Button = Base.module("Button", {
    onCreate = function(self, opts)
        self.text = opts and opts.text or "Button"
        self.width = opts and opts.width or 10
        self.height = opts and opts.height or 3
    end,

    render = function(self, renderer)
        renderer:fill(self.x, self.y, self.width, self.height, " ", Style.color(60, 60, 60))
        renderer:text(self.x + 1, self.y + 1, self.text, Style.color(255, 255, 255))
    end
})
local btn = Button({ text = "Hello!", width = 15 })
print("  创建按钮:", btn.type, btn.text, btn.width .. "x" .. btn.height)
--============================================
-- 2. 声明式通知系统演示
--============================================
print("\n【2. 声明式通知系统】")
local Widget = Base.Widget
-- 添加通知
Widget:addClassNotify("disabled", Event.EventType.CHANGE, function(args)
    print("  通知: disabled 状态变为", args[0])
end)
local toggleWidget = Base.new()
toggleWidget.disabled = false
toggleWidget:setValue("disabled", true)  -- 触发通知
--============================================
-- 3. 事件冒泡和捕获演示
--============================================
print("\n【3. 事件冒泡和捕获】")
local parent = Base.new()
parent.type = "Parent"
local child = Base.new()
child.type = "Child"
parent:add_child(child)
-- 在父组件监听
Event.on(parent, Event.EventType.CLICK, function(_, event)
    print("  父组件收到事件:", event.target.type, "阶段:", event.phase)
end)
-- 在子组件监听
Event.on(child, Event.EventType.CLICK, function(_, event)
    print("  子组件收到事件:", event.target.type, "阶段:", event.phase)
end)
-- 分发事件
local event = Event.new_event(Event.EventType.CLICK, child)
event.target = child
print("  分发事件...")
event:capture()  -- 捕获阶段
event:bubble()   -- 冒泡阶段
--============================================
-- 4. Mixin 系统演示
--============================================
print("\n【4. Mixin 系统】")
local scrollableWidget = Base.new()
Mixin.include(scrollableWidget, Mixin.Scrollable)
print("  应用 Scrollable Mixin:")
print("    scrollX:", scrollableWidget.scrollX)
print("    scrollY:", scrollableWidget.scrollY)
print("    hasAnimations:", scrollableWidget.hasAnimations())
-- 启动动画
scrollableWidget:startAnimation({
    name = "slide",
    duration = 1.0,
    onUpdate = function(_)
        -- 模拟动画
    end,
    onComplete = function()
        print("    动画完成!")
    end
})
print("  启动动画后 hasAnimations:", scrollableWidget.hasAnimations())
scrollableWidget:stopAllAnimations()
--============================================
-- 5. CSS 样式级联演示
--============================================
print("\n【5. CSS 样式级联】")
-- 创建样式表
local theme = Style.darkTheme()
local ss = theme.stylesheet
-- 添加样式规则
ss:rule("Button", {
    backgroundColor = Style.color(66, 133, 244),
    color = Style.color(255, 255, 255),
    padding = 10,
})
ss:rule("Button:hover", {
    backgroundColor = Style.color(50, 110, 200),
})
ss:rule("Button.primary", {
    backgroundColor = Style.color(52, 168, 83),  -- 绿色
})
-- 模拟元素
local button = Base.new()
button.type = "Button"
button.classes = { primary = true }
button.style = {
    padding = 20,  -- 内联样式优先级更高
}
-- 计算样式
local computed = Style.computeStyle(button, ss)
print("  计算后样式:")
print("    backgroundColor:", computed.backgroundColor.r, computed.backgroundColor.g, computed.backgroundColor.b)
print("    padding:", computed.padding)
--============================================
-- 6. 中文字符宽度演示
--============================================
print("\n【6. 中文字符宽度】")
local testStrings = {
    "Hello",
    "你好",
    "Hello世界",
    "🚀 rocket",
    "测试文本abc123",
}
print("  字符串宽度测试:")
for _, str in ipairs(testStrings) do
    local width = TUI.textWidth(str)
    print("    \"" .. str .. "\" 宽度:", width)
end
print("  文本截断测试:")
local truncated = TUI.truncateText("这是一段很长的中英文混合文本", 15)
print("    原始: 这是一段很长的中英文混合文本")
print("    截断(15): " .. truncated)
print("  文本居中对齐:")
local centered = TUI.centerText("居中", 20)
print("    [" .. centered .. "]")
--============================================
-- 7. 双缓冲渲染演示
--============================================
print("\n【7. 双缓冲渲染】")
local screen = TUI.createScreen(40, 10)
print("  创建缓冲区:", screen.width .. "x" .. screen.height)
print("  初始脏区域:", screen.dirtyRect.dirty and "整个屏幕" or "无")
-- 绘制内容
TUI.drawText(screen, 5, 3, "Hello 世界!", Style.color(255, 255, 255), Style.color(30, 30, 30))
TUI.drawBorder(screen, 1, 1, 38, 8, "single", Style.color(200, 200, 200))
print("  绘制后脏区域:",
    screen.dirtyRect.left .. "," .. screen.dirtyRect.top ..
    " - " .. screen.dirtyRect.right .. "," .. screen.dirtyRect.bottom)
-- 检查单元格变化
local cell = screen.buffer[3][6]
print("  单元格检查:", cell.char,
    cell.fg.r .. "," .. cell.fg.g .. "," .. cell.fg.b)
--============================================
-- 8. 邮件列表演示
--============================================
print("\n【8. 邮件列表】")
local mailList = Mailbox.newMailList({
    width = 60,
    height = 20,
})
print("  添加邮件:")
mailList:addMail({
    id = "1",
    from = "发件人1",
    fromName = "张三",
    subject = "测试邮件",
    preview = "这是一封测试邮件的内容...",
    date = "2025-01-15",
    time = "10:30",
    size = "5 KB",
    sizeBytes = 5120,
    unread = true,
    starred = true,
    attachment = true,
})
mailList:addMail({
    id = "2",
    from = "发件人2",
    subject = "会议通知",
    preview = "明天下午3点有项目会议...",
    date = "2025-01-14",
    time = "15:00",
    size = "3 KB",
    sizeBytes = 3072,
    unread = false,
    starred = false,
})
print("    总数:", mailList.getItemCount())
print("    未读:", mailList.unreadCount)
print("    虚拟滚动范围:", mailList.visibleStartIndex, "-", mailList.visibleEndIndex)
-- 模拟滚动
mailList.scrollY = 10
mailList:_updateVisibleRange()
print("    滚动后范围:", mailList.visibleStartIndex, "-", mailList.visibleEndIndex)
--============================================
-- 9. 两阶段布局演示
--============================================
print("\n【9. 两阶段布局】")
local container = Base.new()
container.width = 100
container.height = 50
container.padding = { left = 5, right = 5, top = 5, bottom = 5 }
local child1 = Base.new()
child1.width = 30
child1.height = 20
child1.style = { flexGrow = 1 }
local child2 = Base.new()
child2.width = 50
child2.height = 20
child2.style = { flexGrow = 2 }
container:add_child(child1)
container:add_child(child2)
-- 创建布局上下文
local ctx = Layout.LayoutContext.new(container)
print("  布局上下文:")
print("    容器尺寸:", ctx.containerWidth .. "x" .. ctx.containerHeight)
print("    可用空间:", ctx:getAvailableWidth() .. "x" .. ctx:getAvailableHeight())
-- Flex 布局
Layout.flex_layout(container)
print("  Flex 布局后:")
for i, _child in ipairs(container.children) do
    print("    子项" .. i .. ":", _child.x .. "," .. _child.y .. " " .. _child.width .. "x" .. _child.height)
end
--============================================
-- 10. 生命周期钩子演示
--============================================
print("\n【10. 生命周期钩子】")
local LifecycleDemo = Base.module("LifecycleDemo", {
    onCreate = function(_)
        print("  [生命周期] onCreate")
    end,

    onMount = function(_)
        print("  [生命周期] onMount")
    end,

    onUnmount = function(_)
        print("  [生命周期] onUnmount")
    end,

    onDestroy = function(_)
        print("  [生命周期] onDestroy")
    end,
})
local demo = LifecycleDemo()
print("  创建实例")
demo:onMount()
print("  添加到父组件")
parent:add_child(demo)
print("  移除组件")
parent:remove_child(demo)
print("  销毁")
demo:onDestroy()
--============================================
-- 总结
--============================================
print("\n========================================")
print("  演示完成!")
print("========================================")
print("\n主要特性:")
print("  ✓ module() 工厂函数 - 简洁的组件创建")
print("  ✓ 声明式通知系统 - 自动属性通知")
print("  ✓ 事件冒泡/捕获 - DOM 风格事件")
print("  ✓ Mixin 系统 - 灵活的功能混入")
print("  ✓ CSS 样式级联 - Web 风格样式")
print("  ✓ 中文字符支持 - 完整 CJK 宽度")
print("  ✓ 双缓冲渲染 - 流畅的界面更新")
print("  ✓ 虚拟滚动 - 高性能大列表")
print("  ✓ 两阶段布局 - Flexbox 布局引擎")
print("  ✓ 生命周期钩子 - 清晰的阶段管理")

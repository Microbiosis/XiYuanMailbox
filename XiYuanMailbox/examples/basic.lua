--[[
examples/basic.lua - XiYuan Mailbox 基础示例

汐源邮箱 - 潮汐之源，连接无限

展示 xiyan 库的基本用法。
]]

------------------------------------------------------------------------------
-- 初始化
------------------------------------------------------------------------------

-- 添加 src 目录到搜索路径
package.path = package.path .. ";./src/?.lua"

-- 加载 xiyan 库
local xiyan = require("xiyan")

print("========================================")
print("  XiYuan Mailbox v" .. xiyan.version_string())
print("  Code: " .. xiyan.VERSION.codename)
print("========================================")
print()

------------------------------------------------------------------------------
-- 核心模块使用
------------------------------------------------------------------------------

print(">>> 核心模块示例")
print()

-- 配置
local Config = xiyan.core.Config.new()
Config:set("app.name", "XiYuan Mailbox")
Config:set("app.debug", true)
print("应用名称: " .. Config:get("app.name"))
print("调试模式: " .. tostring(Config:get("app.debug")))
print()

-- 日志
local Log = xiyan.core.Log.new({
    level = "INFO",
    file = "xiyuan.log",
})
Log:info("XiYuan Mailbox 启动中...")
Log:debug("这是调试信息")
Log:warn("这是一条警告")
Log:error("这是一个错误")
print()

-- 字符串工具
local Strings = xiyan.core.Strings
print("字符串工具示例:")
print("  邮箱验证: " .. tostring(Strings.is_valid_email("user@example.com")))
print("  邮箱掩码: " .. Strings.mask_email("user@example.com"))
print("  URL 编码: " .. Strings.url_encode("hello world&foo=bar"))
print()

-- 路径工具
local Paths = xiyan.core.Paths
print("路径工具示例:")
print("  操作系统: " .. Paths.get_os())
print("  用户目录: " .. Paths.home())
print("  应用数据: " .. Paths.app_config_dir("xiyuan-mailbox"))
print("  规范化路径: " .. Paths.normalize("./src/../config"))
print()

------------------------------------------------------------------------------
-- 服务层使用
------------------------------------------------------------------------------

print(">>> 服务层示例")
print()

-- 账户服务
local Account = xiyan.service.Account.new({
    email = "user@example.com",
    imap_host = "imap.example.com",
    imap_port = 993,
    smtp_host = "smtp.example.com",
    smtp_port = 587,
})

print("账户服务:")
print("  邮箱: " .. Account:get_email())
print("  状态: " .. Account:get_state())
print()

-- 邮件服务
local Mail = xiyan.service.Mail.new()
local email_data = Mail:parse_headers([[
From: sender@example.com
To: user@example.com
Subject: 测试邮件
Date: Mon, 1 Jan 2024 12:00:00 +0000
]])

print("邮件解析:")
print("  发件人: " .. (email_data.from or "未知"))
print("  收件人: " .. (email_data.to or "未知"))
print("  主题: " .. (email_data.subject or "无主题"))
print()

-- 过滤器
local Filter = xiyan.service.Filter.new()
local rule = Filter:create_rule({
    name = "垃圾邮件过滤",
    conditions = {
        { field = "from", op = "contains", value = "spam" },
    },
    actions = {
        { type = "move", folder = "Spam" },
        { type = "mark_read" },
    },
})

print("过滤器:")
print("  创建规则: " .. rule.name)
print("  条件数: " .. #rule.conditions)
print("  动作数: " .. #rule.actions)
print()

-- 联系人
local Contact = xiyan.service.Contact.new()
local contact_id = Contact:create({
    name = "张三",
    emails = {
        { value = "zhangsan@example.com", type = "personal" },
    },
    organization = "汐源科技",
})

local contact = Contact:get(contact_id)
print("联系人:")
print("  姓名: " .. (contact and contact.name or "未知"))
print("  组织: " .. (contact and contact.organization or "未知"))
print()

------------------------------------------------------------------------------
-- 加密层使用
------------------------------------------------------------------------------

print(">>> 加密层示例")
print()

local Crypto = xiyan.crypto

-- Base64
print("Base64 编解码:")
local encoded = Crypto.Base64.encode("Hello, XiYuan!")
print("  原文: Hello, XiYuan!")
print("  编码: " .. encoded)
print("  解码: " .. Crypto.Base64.decode(encoded))
print()

-- TLS
local TLS = Crypto.TLS
print("TLS 配置:")
print("  支持 HTTPS: " .. tostring(TLS.is_available()))
print()

------------------------------------------------------------------------------
-- 存储层使用
------------------------------------------------------------------------------

print(">>> 存储层示例")
print()

local Storage = xiyan.storage

-- 数据库
local DB = Storage.DB.new({
    type = "sqlite",
    path = ":memory:",
})

DB:execute([[
    CREATE TABLE IF NOT EXISTS emails (
        id INTEGER PRIMARY KEY,
        subject TEXT,
        from TEXT,
        date INTEGER
    )
]])

DB:execute("INSERT INTO emails (subject, from, date) VALUES (?, ?, ?)",
    "测试邮件", "sender@example.com", os.time())

local result = DB:query("SELECT * FROM emails")
print("数据库:")
print("  类型: SQLite (内存)")
print("  记录数: " .. #result)
print()

-- 缓存
local Cache = Storage.Cache.new({
    max_size = 100,
    ttl = 3600,
})

Cache:set("key1", "value1", 60)
Cache:set("key2", "value2", 120)
print("缓存:")
print("  key1: " .. (Cache:get("key1") or "nil"))
print("  key2: " .. (Cache:get("key2") or "nil"))
print("  命中率: " .. string.format("%.1f%%", Cache:hit_rate() * 100))
print()

------------------------------------------------------------------------------
-- 主题示例
------------------------------------------------------------------------------

print(">>> 主题示例")
print()

local Theme = xiyan.ui.Theme
Theme:load("moonlight")

print("当前主题: moonlight")
print("主色调: " .. Theme:get("colors.primary"))
print("背景色: " .. Theme:get("colors.background"))
print()

local css = Theme:generate_css()
print("生成的 CSS 片段:")
print("  " .. css:sub(1, 80) .. "...")
print()

------------------------------------------------------------------------------
-- 测试框架示例
------------------------------------------------------------------------------

print(">>> 测试框架示例")
print()

local Test = xiyan.test.Test.new({
    verbose = true,
})

Test:suite("字符串工具测试", function()
    Test:before_each(function()
        -- 每个测试前执行
    end)

    Test:test("邮箱验证", function(env)
        local Strings = xiyan.core.Strings
        env.assert_true(Strings.is_valid_email("user@example.com"))
        env.assert_false(Strings.is_valid_email("invalid"))
    end)

    Test:test("字符串截断", function(env)
        local Strings = xiyan.core.Strings
        local result = Strings.truncate("Hello World", 5)
        env.assert_eq(result, "Hello...")
    end)
end)

Test:run()

------------------------------------------------------------------------------
-- 完成
------------------------------------------------------------------------------

print()
print("========================================")
print("  示例执行完成")
print("========================================")

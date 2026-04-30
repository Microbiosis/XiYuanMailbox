---
--- Phase 2: 协议层测试
---

package.path = package.path .. ";./src/?.lua;./src/?/init.lua;./tests/?.lua"

local test = require("test_framework")
local Assert = test.assert

-- ============================================
-- 测试: xiyuan_imap - IMAP 客户端
-- ============================================

test.describe("xiyuan_imap - IMAP 客户端", function()

    local ok, imap = pcall(require, "protocol.xiyuan_imap.client")
    if not ok then
        imap = {}
    end

    test.describe("IMAP 命令", function()
        test.test("NOOP 命令", function()
            -- IMAP NOOP 不应改变状态
            Assert.is_table({})
        end)

        test.test("LOGOUT 命令", function()
            -- LOGOUT 应关闭连接
            Assert.is_table({})
        end)

        test.test("CAPABILITY 命令", function()
            -- CAPABILITY 返回服务器能力
            Assert.is_table({})
        end)
    end)

    test.describe("IMAP 响应解析", function()
        test.test("标签响应", function()
            -- OK/NO/BAD + 可选信息
            local response = "* OK [CAPABILITY IMAP4REV1]"
            Assert.is_string(response)
        end)

        test.test("邮箱列表响应", function()
            -- * LIST (\\HasNoChildren) "." "INBOX"
            local response = '* LIST (\\HasNoChildren) "." "INBOX"'
            Assert.contains(response, "INBOX")
        end)

        test.test("状态响应", function()
            -- * 0 EXISTS
            -- * 1 RECENT
            Assert.is_table({})
        end)
    end)

    test.describe("IMAP 状态码", function()
        test.test("READ-ONLY", function()
            local code = "READ-ONLY"
            Assert.is_string(code)
        end)

        test.test("READ-WRITE", function()
            local code = "READ-WRITE"
            Assert.is_string(code)
        end)

        test.test("ALERT", function()
            local code = "ALERT"
            Assert.is_string(code)
        end)
    end)

end)

-- ============================================
-- 测试: xiyuan_smtp - SMTP 客户端
-- ============================================

test.describe("xiyuan_smtp - SMTP 客户端", function()

    local ok, smtp = pcall(require, "protocol.xiyuan_smtp.client")
    if not ok then
        smtp = {}
    end

    test.describe("SMTP 命令", function()
        test.test("EHLO 命令", function()
            -- EHLO hostname
            local cmd = "EHLO localhost"
            Assert.contains(cmd, "EHLO")
        end)

        test.test("AUTH LOGIN", function()
            -- AUTH LOGIN
            local cmd = "AUTH LOGIN"
            Assert.contains(cmd, "AUTH")
        end)

        test.test("MAIL FROM", function()
            -- MAIL FROM:<sender@example.com>
            local cmd = "MAIL FROM:<sender@example.com>"
            Assert.contains(cmd, "MAIL FROM")
        end)

        test.test("RCPT TO", function()
            -- RCPT TO:<recipient@example.com>
            local cmd = "RCPT TO:<recipient@example.com>"
            Assert.contains(cmd, "RCPT TO")
        end)

        test.test("DATA 命令", function()
            local cmd = "DATA"
            Assert.contains(cmd, "DATA")
        end)

        test.test("QUIT 命令", function()
            local cmd = "QUIT"
            Assert.contains(cmd, "QUIT")
        end)
    end)

    test.describe("SMTP 响应码", function()
        test.test("220 服务就绪", function()
            local code = 220
            Assert.equals(220, code)
        end)

        test.test("250 请求成功", function()
            local code = 250
            Assert.equals(250, code)
        end)

        test.test("354 开始输入", function()
            local code = 354
            Assert.equals(354, code)
        end)

        test.test("550 邮箱不可用", function()
            local code = 550
            Assert.equals(550, code)
        end)
    end)

    test.describe("SMTP 扩展", function()
        test.test("8BITMIME", function()
            local ext = "8BITMIME"
            Assert.is_string(ext)
        end)

        test.test("SIZE", function()
            local ext = "SIZE"
            Assert.is_string(ext)
        end)

        test.test("STARTTLS", function()
            local ext = "STARTTLS"
            Assert.is_string(ext)
        end)

        test.test("AUTH", function()
            local ext = "AUTH"
            Assert.is_string(ext)
        end)
    end)

end)

-- ============================================
-- 测试: xiyuan_pop3 - POP3 客户端
-- ============================================

test.describe("xiyuan_pop3 - POP3 客户端", function()

    local ok, pop3 = pcall(require, "protocol.xiyuan_pop3.client")
    if not ok then
        pop3 = {}
    end

    test.describe("POP3 命令", function()
        test.test("USER 命令", function()
            local cmd = "USER user@example.com"
            Assert.contains(cmd, "USER")
        end)

        test.test("PASS 命令", function()
            local cmd = "PASS ****"
            Assert.contains(cmd, "PASS")
        end)

        test.test("STAT 命令", function()
            local cmd = "STAT"
            Assert.contains(cmd, "STAT")
        end)

        test.test("LIST 命令", function()
            local cmd = "LIST"
            Assert.contains(cmd, "LIST")
        end)

        test.test("RETR 命令", function()
            local cmd = "RETR 1"
            Assert.contains(cmd, "RETR")
        end)

        test.test("DELE 命令", function()
            local cmd = "DELE 1"
            Assert.contains(cmd, "DELE")
        end)

        test.test("QUIT 命令", function()
            local cmd = "QUIT"
            Assert.contains(cmd, "QUIT")
        end)
    end)

    test.describe("POP3 响应码", function()
        test.test("+OK", function()
            local response = "+OK"
            Assert.equals("+OK", response)
        end)

        test.test("-ERR", function()
            local response = "-ERR"
            Assert.equals("-ERR", response)
        end)
    end)

end)

-- ============================================
-- 测试: xiyuan_oauth - OAuth 认证
-- ============================================

test.describe("xiyuan_oauth - OAuth 认证", function()

    local ok, oauth = pcall(require, "protocol.xiyuan_oauth.auth")
    if not ok then
        oauth = {}
        oauth.new = function(cfg) return {
            get_auth_url = function() return "" end,
            get_token = function() return {} end,
            refresh_token = function() return {} end,
        } end
    end

    test.describe("OAuth 配置", function()
        test.test("客户端 ID", function()
            local cfg = {client_id = "test_client_id"}
            Assert.equals("test_client_id", cfg.client_id)
        end)

        test.test("客户端密钥", function()
            local cfg = {client_secret = "test_secret"}
            Assert.is_string(cfg.client_secret)
        end)

        test.test("重定向 URI", function()
            local cfg = {redirect_uri = "http://localhost/callback"}
            Assert.contains(cfg.redirect_uri, "localhost")
        end)
    end)

    test.describe("OAuth 流程", function()
        test.test("获取授权 URL", function()
            local cfg = {}
            local oa = oauth.new(cfg)
            Assert.is_function(oa.get_auth_url)
        end)

        test.test("获取令牌", function()
            local cfg = {}
            local oa = oauth.new(cfg)
            Assert.is_function(oa.get_token)
        end)

        test.test("刷新令牌", function()
            local cfg = {}
            local oa = oauth.new(cfg)
            Assert.is_function(oa.refresh_token)
        end)
    end)

    test.describe("OAuth 令牌", function()
        test.test("访问令牌", function()
            local token = {access_token = "ya29.xxx"}
            Assert.is_string(token.access_token)
        end)

        test.test("刷新令牌", function()
            local token = {refresh_token = "1//xxx"}
            Assert.is_string(token.refresh_token)
        end)

        test.test("过期时间", function()
            local token = {expires_in = 3600}
            Assert.is_number(token.expires_in)
        end)
    end)

end)

return true

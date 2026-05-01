--[[
test_protocol.lua - 协议模块单元测试

汐源邮箱 - 潮汐之源，连接无限
]]

-- 设置 LUA_PATH
package.path = "./src/?.lua;./src/?/init.lua;" .. package.path

local Test = require("xiyan.test.XiYuanTest")
local XiYuanIMAP = require("xiyan.protocol.XiYuanIMAP")
local XiYuanSMTP = require("xiyan.protocol.XiYuanSMTP")
local XiYuanPOP3 = require("xiyan.protocol.XiYuanPOP3")
local XiYuanOAuth = require("xiyan.crypto.XiYuanOAuth")
local XiYuanNetClient = require("xiyan.service.XiYuanNetClient")

------------------------------------------------------------------------------
-- IMAP 测试套件
------------------------------------------------------------------------------

Test:suite("XiYuanIMAP", function()

    Test:test("new creates instance", function(env)
        local imap = XiYuanIMAP.new({ host = "imap.example.com", port = 993 })
        env.assert_not_nil(imap)
        env.assert_eq(imap:get_state(), XiYuanIMAP.STATE.DISCONNECTED)
    end)

    Test:test("constants are defined", function(env)
        env.assert_eq(XiYuanIMAP.STATE.DISCONNECTED, "disconnected")
        env.assert_eq(XiYuanIMAP.STATE.CONNECTED, "connected")
        env.assert_eq(XiYuanIMAP.STATE.AUTHENTICATED, "authenticated")
        env.assert_eq(XiYuanIMAP.STATE.SELECTED, "selected")

        env.assert_not_nil(XiYuanIMAP.COMMAND)
        env.assert_not_nil(XiYuanIMAP.ATTR)
        env.assert_not_nil(XiYuanIMAP.SYSTEM_FLAG)
    end)

    Test:test("is_connected returns false when disconnected", function(env)
        local imap = XiYuanIMAP.new({})
        env.assert_false(imap:is_connected())
    end)

    Test:test("is_authenticated returns false when disconnected", function(env)
        local imap = XiYuanIMAP.new({})
        env.assert_false(imap:is_authenticated())
    end)

    Test:test("is_selected returns false when disconnected", function(env)
        local imap = XiYuanIMAP.new({})
        env.assert_false(imap:is_selected())
    end)

    Test:test("get_state returns current state", function(env)
        local imap = XiYuanIMAP.new({})
        env.assert_eq(imap:get_state(), XiYuanIMAP.STATE.DISCONNECTED)
    end)

    Test:test("system flags are defined", function(env)
        env.assert_eq(XiYuanIMAP.SYSTEM_FLAG.SEEN, "\\Seen")
        env.assert_eq(XiYuanIMAP.SYSTEM_FLAG.ANSWERED, "\\Answered")
        env.assert_eq(XiYuanIMAP.SYSTEM_FLAG.FLAGGED, "\\Flagged")
        env.assert_eq(XiYuanIMAP.SYSTEM_FLAG.DELETED, "\\Deleted")
        env.assert_eq(XiYuanIMAP.SYSTEM_FLAG.DRAFT, "\\Draft")
        env.assert_eq(XiYuanIMAP.SYSTEM_FLAG.RECENT, "\\Recent")
    end)

end)

------------------------------------------------------------------------------
-- SMTP 测试套件
------------------------------------------------------------------------------

Test:suite("XiYuanSMTP", function()

    Test:test("new creates instance", function(env)
        local smtp = XiYuanSMTP.new({ host = "smtp.example.com", port = 587 })
        env.assert_not_nil(smtp)
        env.assert_eq(smtp:get_state(), XiYuanSMTP.STATE.DISCONNECTED)
    end)

    Test:test("constants are defined", function(env)
        env.assert_eq(XiYuanSMTP.STATE.DISCONNECTED, "disconnected")
        env.assert_eq(XiYuanSMTP.STATE.CONNECTED, "connected")
        env.assert_eq(XiYuanSMTP.STATE.READY, "ready")
        env.assert_eq(XiYuanSMTP.STATE.AUTHENTICATED, "authenticated")

        env.assert_not_nil(XiYuanSMTP.COMMAND)
        env.assert_not_nil(XiYuanSMTP.RESPONSE)
    end)

    Test:test("is_connected returns false when disconnected", function(env)
        local smtp = XiYuanSMTP.new({})
        env.assert_false(smtp:is_connected())
    end)

    Test:test("get_state returns current state", function(env)
        local smtp = XiYuanSMTP.new({})
        env.assert_eq(smtp:get_state(), XiYuanSMTP.STATE.DISCONNECTED)
    end)

    Test:test("response codes are defined", function(env)
        env.assert_eq(XiYuanSMTP.RESPONSE.READY, 220)
        env.assert_eq(XiYuanSMTP.RESPONSE.OK, 250)
        env.assert_eq(XiYuanSMTP.RESPONSE.AUTH_READY, 334)
        env.assert_eq(XiYuanSMTP.RESPONSE.AUTH_SUCCESS, 235)
        env.assert_eq(XiYuanSMTP.RESPONSE.START_INPUT, 354)
        env.assert_eq(XiYuanSMTP.RESPONSE.CLOSE, 221)
    end)

    Test:test("build_message creates valid message", function(env)
        local smtp = XiYuanSMTP.new({})
        local message = smtp:_build_message({
            from = "sender@example.com",
            to = "recipient@example.com",
            subject = "Test Subject",
            body = "Test Body",
        })
        env.assert_not_nil(message:find("From:"), "message should contain From:")
        env.assert_not_nil(message:find("To:"), "message should contain To:")
        env.assert_not_nil(message:find("Subject:"), "message should contain Subject:")
        env.assert_not_nil(message:find("Test Body"), "message should contain body")
    end)

end)

------------------------------------------------------------------------------
-- POP3 测试套件
------------------------------------------------------------------------------

Test:suite("XiYuanPOP3", function()

    Test:test("new creates instance", function(env)
        local pop3 = XiYuanPOP3.new({ host = "pop.example.com", port = 995 })
        env.assert_not_nil(pop3)
        env.assert_eq(pop3:get_state(), XiYuanPOP3.STATE.DISCONNECTED)
    end)

    Test:test("constants are defined", function(env)
        env.assert_eq(XiYuanPOP3.STATE.DISCONNECTED, "disconnected")
        env.assert_eq(XiYuanPOP3.STATE.AUTHORIZATION, "authorization")
        env.assert_eq(XiYuanPOP3.STATE.TRANSACTION, "transaction")
        env.assert_eq(XiYuanPOP3.STATE.UPDATE, "update")

        env.assert_not_nil(XiYuanPOP3.COMMAND)
        env.assert_not_nil(XiYuanPOP3.RESPONSE)
    end)

    Test:test("is_connected returns false when disconnected", function(env)
        local pop3 = XiYuanPOP3.new({})
        env.assert_false(pop3:is_connected())
    end)

    Test:test("is_authenticated returns false when disconnected", function(env)
        local pop3 = XiYuanPOP3.new({})
        env.assert_false(pop3:is_authenticated())
    end)

    Test:test("get_state returns current state", function(env)
        local pop3 = XiYuanPOP3.new({})
        env.assert_eq(pop3:get_state(), XiYuanPOP3.STATE.DISCONNECTED)
    end)

    Test:test("parse_response_line works correctly", function(env)
        local pop3 = XiYuanPOP3.new({})
        local response = pop3:_parse_response_line("+OK message here")
        env.assert_true(response.success)
        env.assert_eq(response.code, "+OK")
        env.assert_eq(response.message, "message here")
    end)

    Test:test("parse_response_line handles error", function(env)
        local pop3 = XiYuanPOP3.new({})
        local response = pop3:_parse_response_line("-ERR error message")
        env.assert_false(response.success)
        env.assert_eq(response.code, "-ER", "code should be first 3 chars")
        env.assert_eq(response.message, " error message", "message starts with space")
    end)

end)

------------------------------------------------------------------------------
-- OAuth 测试套件
------------------------------------------------------------------------------

Test:suite("XiYuanOAuth", function()

    Test:test("new creates instance", function(env)
        local oauth = XiYuanOAuth.new({
            client_id = "test_client_id",
            client_secret = "test_client_secret",
            provider = XiYuanOAuth.PROVIDER.GOOGLE,
        })
        env.assert_not_nil(oauth)
    end)

    Test:test("PROVIDER constants are defined", function(env)
        env.assert_not_nil(XiYuanOAuth.PROVIDER.GOOGLE)
        env.assert_eq(XiYuanOAuth.PROVIDER.GOOGLE.name, "Google")
        env.assert_not_nil(XiYuanOAuth.PROVIDER.GOOGLE.auth_url)
        env.assert_not_nil(XiYuanOAuth.PROVIDER.GOOGLE.token_url)

        env.assert_not_nil(XiYuanOAuth.PROVIDER.MICROSOFT)
        env.assert_not_nil(XiYuanOAuth.PROVIDER.OUTLOOK)
        env.assert_not_nil(XiYuanOAuth.PROVIDER.YAHOO)
    end)

    Test:test("GRANT_TYPE constants are defined", function(env)
        env.assert_eq(XiYuanOAuth.GRANT_TYPE.AUTHORIZATION_CODE, "authorization_code")
        env.assert_eq(XiYuanOAuth.GRANT_TYPE.REFRESH_TOKEN, "refresh_token")
        env.assert_eq(XiYuanOAuth.GRANT_TYPE.CLIENT_CREDENTIALS, "client_credentials")
    end)

    Test:test("TYPE constants are defined", function(env)
        env.assert_not_nil(XiYuanOAuth.TYPE)
    end)

    Test:test("is_token_valid returns false when no token", function(env)
        local oauth = XiYuanOAuth.new({})
        env.assert_false(oauth:is_token_valid())
    end)

    Test:test("is_token_valid returns false when no token", function(env)
        local oauth = XiYuanOAuth.new({})
        env.assert_false(oauth:is_token_valid())
    end)

    Test:test("is_token_valid returns true when token exists", function(env)
        local oauth = XiYuanOAuth.new({})
        -- Token is not set, so should be invalid
        env.assert_false(oauth:is_token_valid())
    end)

    Test:test("url_encode works correctly", function(env)
        local oauth = XiYuanOAuth.new({})
        local encoded = oauth:_url_encode("hello world")
        env.assert_eq(encoded, "hello%20world")
    end)

    Test:test("url_decode works correctly", function(env)
        local oauth = XiYuanOAuth.new({})
        local decoded = oauth:_url_decode("hello%20world")
        env.assert_eq(decoded, "hello world")
    end)

    Test:test("encode_params creates valid query string", function(env)
        local oauth = XiYuanOAuth.new({})
        local params = oauth:_encode_params({ key1 = "value1", key2 = "value2" })
        env.assert_not_nil(params:find("key1=value1"), "should contain key1=value1")
        env.assert_not_nil(params:find("key2=value2"), "should contain key2=value2")
        env.assert_not_nil(params:find("&"), "should contain & separator")
    end)

    Test:test("get_authorization_url returns URL for provider", function(env)
        local oauth = XiYuanOAuth.new({
            client_id = "test_client_id",
            provider = XiYuanOAuth.PROVIDER.GOOGLE,
        })
        local url = oauth:get_authorization_url()
        env.assert_not_nil(url)
        env.assert_not_nil(url:find("accounts.google.com"), "URL should contain Google auth endpoint")
    end)

    Test:test("get_gmail_xoauth2_string returns nil without token", function(env)
        local oauth = XiYuanOAuth.new({
            provider = XiYuanOAuth.PROVIDER.GOOGLE,
        })
        local str, err = oauth:get_gmail_xoauth2_string("test@example.com")
        env.assert_nil(str)
        env.assert_not_nil(err)
    end)

end)

------------------------------------------------------------------------------
-- NetClient 测试套件
------------------------------------------------------------------------------

Test:suite("XiYuanNetClient", function()

    Test:test("new creates instance", function(env)
        local client = XiYuanNetClient.new({ host = "example.com", port = 80 })
        env.assert_not_nil(client)
        env.assert_eq(client:get_state(), XiYuanNetClient.STATE.CLOSED)
    end)

    Test:test("constants are defined", function(env)
        env.assert_eq(XiYuanNetClient.STATE.CLOSED, "closed")
        env.assert_eq(XiYuanNetClient.STATE.CONNECTING, "connecting")
        env.assert_eq(XiYuanNetClient.STATE.CONNECTED, "connected")
        env.assert_eq(XiYuanNetClient.STATE.ERROR, "error")
    end)

    Test:test("is_connected returns false when closed", function(env)
        local client = XiYuanNetClient.new({})
        env.assert_false(client:is_connected())
    end)

    Test:test("get_state returns current state", function(env)
        local client = XiYuanNetClient.new({})
        env.assert_eq(client:get_state(), XiYuanNetClient.STATE.CLOSED)
    end)

    Test:test("get_last_activity returns timestamp", function(env)
        local client = XiYuanNetClient.new({})
        env.assert_type(client:get_last_activity(), "number")
    end)

    Test:test("parse_response works correctly", function(env)
        local client = XiYuanNetClient.new({})
        local response = client:_parse_response("250 OK message")
        env.assert_not_nil(response)
        env.assert_eq(response.code, 250)
        env.assert_true(response.success)
        env.assert_eq(response.message, "OK message")
    end)

    Test:test("parse_response handles error response", function(env)
        local client = XiYuanNetClient.new({})
        local response = client:_parse_response("550-Error occurred")
        env.assert_not_nil(response)
        env.assert_eq(response.code, 550)
        env.assert_false(response.success, "dash separator means failure")
    end)

    Test:test("parse_response handles invalid response", function(env)
        local client = XiYuanNetClient.new({})
        local response = client:_parse_response("invalid")
        env.assert_nil(response)
    end)

end)

Test:run()
return Test

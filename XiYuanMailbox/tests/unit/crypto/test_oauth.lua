--[[
test_oauth.lua - XiYuanOAuth 单元测试
]]
package.path = "./src/?.lua;./src/?/init.lua;" .. package.path

local Test = require("xiyan.test.XiYuanTest")
local OAuth = require("xiyan.crypto.XiYuanOAuth")

Test:suite("XiYuanOAuth", function()
    local oauth

    Test:before_each(function()
        oauth = OAuth.new({
            client_id = "test_client",
            client_secret = "test_secret",
            redirect_uri = "http://localhost:8080/callback",
        })
    end)

    -- 构造函数
    Test:test("new creates instance", function(env)
        env.assert_not_nil(oauth)
        env.assert_type(oauth, "table")
    end)

    Test:test("new stores client_id", function(env)
        env.assert_eq(oauth._client_id, "test_client")
    end)

    Test:test("new stores client_secret", function(env)
        env.assert_eq(oauth._client_secret, "test_secret")
    end)

    Test:test("new stores redirect_uri", function(env)
        env.assert_eq(oauth._redirect_uri, "http://localhost:8080/callback")
    end)

    -- TYPE 常量
    Test:test("TYPE constants", function(env)
        env.assert_eq(OAuth.TYPE.AUTHORIZATION_CODE, "authorization_code")
        env.assert_eq(OAuth.TYPE.REFRESH_TOKEN, "refresh_token")
        env.assert_eq(OAuth.TYPE.CLIENT_CREDENTIALS, "client_credentials")
    end)

    -- GRANT_TYPE 常量
    Test:test("GRANT_TYPE constants", function(env)
        env.assert_eq(OAuth.GRANT_TYPE.AUTHORIZATION_CODE, "authorization_code")
        env.assert_eq(OAuth.GRANT_TYPE.REFRESH_TOKEN, "refresh_token")
        env.assert_eq(OAuth.GRANT_TYPE.CLIENT_CREDENTIALS, "client_credentials")
        env.assert_eq(OAuth.GRANT_TYPE.PASSWORD, "password")
    end)

    -- PROVIDER 预置
    Test:test("GOOGLE provider exists", function(env)
        env.assert_not_nil(OAuth.PROVIDER.GOOGLE)
        env.assert_eq(OAuth.PROVIDER.GOOGLE.name, "Google")
    end)

    Test:test("GOOGLE provider has expected URLs", function(env)
        local g = OAuth.PROVIDER.GOOGLE
        env.assert_true(g.auth_url:find("accounts.google.com") ~= nil)
        env.assert_true(g.token_url:find("oauth2.googleapis.com") ~= nil)
    end)

    Test:test("MICROSOFT provider exists", function(env)
        env.assert_not_nil(OAuth.PROVIDER.MICROSOFT)
        env.assert_eq(OAuth.PROVIDER.MICROSOFT.name, "Microsoft")
    end)

    Test:test("MICROSOFT provider has expected URLs", function(env)
        local m = OAuth.PROVIDER.MICROSOFT
        env.assert_true(m.auth_url:find("login.microsoftonline.com") ~= nil)
    end)

    -- build_auth_url
    Test:test("build_auth_url returns string", function(env)
        local url = oauth:build_auth_url({
            provider = "google",
            state = "random_state",
        })
        env.assert_type(url, "string")
        env.assert_true(#url > 0)
    end)

    -- exchange_code
    Test:test("exchange_code without network returns error", function(env)
        local ok, result = oauth:exchange_code("test_code")
        env.assert_false(ok)
    end)

    -- refresh_token
    Test:test("refresh_token without network returns error", function(env)
        local ok, result = oauth:refresh_token("test_refresh")
        env.assert_false(ok)
    end)

end)

Test:run()
return Test

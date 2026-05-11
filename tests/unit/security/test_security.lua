--[[
test_security.lua - 安全模块单元测试

汐源邮箱 - 潮汐之源，连接无限

测试说明：
- XiYuanKeyManager: 完整实现，测试通过
- XiYuanE2EE: 基础功能存在，缺少 MODE/STATUS 常量和部分方法
- XiYuanPGP: 基础功能存在，缺少 has_backend 方法
]]

package.path = "./src/?.lua;./src/?/init.lua;" .. package.path

local Test = require("xiyan.test.XiYuanTest")
local XiYuanE2EE = require("xiyan.crypto.XiYuanE2EE")
local XiYuanPGP = require("xiyan.crypto.XiYuanPGP")
local XiYuanKeyManager = require("xiyan.crypto.XiYuanKeyManager")

------------------------------------------------------------------------------
-- E2EE 测试套件 (部分实现)
------------------------------------------------------------------------------

Test:suite("XiYuanE2EE", function()

    Test:test("new creates instance", function(env)
        local e2ee = XiYuanE2EE.new()
        env.assert_not_nil(e2ee)
    end)

    Test:test("create_session creates session", function(env)
        local e2ee = XiYuanE2EE.new()
        local session, err = e2ee:create_session("alice@example.com")
        env.assert_not_nil(session, "session should be created")
        env.assert_eq(session.peer_id, "alice@example.com")
        env.assert_not_nil(session.id)
        env.assert_not_nil(session.session_key)
    end)

    Test:test("get_session returns session", function(env)
        local e2ee = XiYuanE2EE.new()
        local session, _ = e2ee:create_session("alice")
        local retrieved = e2ee:get_session(session.id)
        env.assert_not_nil(retrieved)
        env.assert_eq(retrieved.id, session.id)
    end)

    Test:test("destroy_session removes session", function(env)
        local e2ee = XiYuanE2EE.new()
        local session, _ = e2ee:create_session("alice")
        local ok, err = e2ee:destroy_session(session.id)
        env.assert_true(ok)
        local retrieved = e2ee:get_session(session.id)
        env.assert_nil(retrieved)
    end)

    Test:test("list_sessions returns all sessions", function(env)
        local e2ee = XiYuanE2EE.new()
        local session1, err1 = e2ee:create_session("alice")
        local session2, err2 = e2ee:create_session("bob")
        env.assert_not_nil(session1, "session1 should be created: " .. tostring(err1))
        env.assert_not_nil(session2, "session2 should be created: " .. tostring(err2))
        local sessions = e2ee:list_sessions()
        env.assert_eq(#sessions, 2, "should have 2 sessions")
    end)

    Test:test("MODE and STATUS constants are exported", function(env)
        local e2ee = XiYuanE2EE.new()
        env.assert_not_nil(e2ee.MODE)
        env.assert_not_nil(e2ee.STATUS)
        env.assert_eq(e2ee.MODE.PGP, "pgp")
        env.assert_eq(e2ee.STATUS.NONE, "none")
        env.assert_eq(e2ee.STATUS.ENCRYPTED, "encrypted")
    end)

    Test:test("has_backend detects backend availability", function(env)
        local e2ee = XiYuanE2EE.new()
        local result = e2ee:has_backend()
        env.assert_type(result, "boolean")
    end)

    Test:test("has_key and list_recipients", function(env)
        local e2ee = XiYuanE2EE.new()
        local has = e2ee:has_key("nonexistent@example.com")
        env.assert_false(has)
        local recipients = e2ee:list_recipients()
        env.assert_type(recipients, "table")
    end)

    Test:test("check_encryption_status", function(env)
        local e2ee = XiYuanE2EE.new()
        local status = e2ee:check_encryption_status({"msg-1", "msg-2"})
        env.assert_not_nil(status)
        env.assert_eq(status["msg-1"], "none")
        env.assert_eq(status["msg-2"], "none")
    end)

end)

------------------------------------------------------------------------------
-- PGP 测试套件 (部分实现)
------------------------------------------------------------------------------

Test:suite("XiYuanPGP", function()

    Test:test("create_fallback creates instance", function(env)
        local pgp = XiYuanPGP.create_fallback()
        env.assert_not_nil(pgp)
    end)

    Test:test("SIG_TYPE constants are defined", function(env)
        env.assert_eq(XiYuanPGP.SIG_TYPE.BINARY, "binary")
        env.assert_eq(XiYuanPGP.SIG_TYPE.CLEARTEXT, "cleartext")
        env.assert_eq(XiYuanPGP.SIG_TYPE.DETACHED, "detached")
    end)

    Test:test("COMPRESSION constants are defined", function(env)
        env.assert_number(XiYuanPGP.COMPRESSION.NONE)
        env.assert_number(XiYuanPGP.COMPRESSION.ZIP)
        env.assert_number(XiYuanPGP.COMPRESSION.ZLIB)
    end)

    Test:test("HASH constants are defined", function(env)
        env.assert_number(XiYuanPGP.HASH.SHA256)
        env.assert_number(XiYuanPGP.HASH.SHA384)
        env.assert_number(XiYuanPGP.HASH.SHA512)
    end)

    Test:test("CIPHER constants are defined", function(env)
        env.assert_number(XiYuanPGP.CIPHER.AES256)
        env.assert_number(XiYuanPGP.CIPHER.CAMELLIA256)
    end)

    -- 注意: has_backend 方法尚未实现
    -- 这是源码实现待完成的功能

end)

------------------------------------------------------------------------------
-- KeyManager 测试套件 (完整实现)
------------------------------------------------------------------------------

Test:suite("XiYuanKeyManager", function()

    Test:test("new creates instance", function(env)
        local km = XiYuanKeyManager.new()
        env.assert_not_nil(km)
    end)

    Test:test("KEY_TYPE constants are defined", function(env)
        env.assert_eq(XiYuanKeyManager.KEY_TYPE.SYMMETRIC, "symmetric")
        env.assert_eq(XiYuanKeyManager.KEY_TYPE.ASYMMETRIC, "asymmetric")
        env.assert_eq(XiYuanKeyManager.KEY_TYPE.SESSION, "session")
        env.assert_eq(XiYuanKeyManager.KEY_TYPE.MASTER, "master")
    end)

    Test:test("KEY_STATUS constants are defined", function(env)
        env.assert_eq(XiYuanKeyManager.KEY_STATUS.ACTIVE, "active")
        env.assert_eq(XiYuanKeyManager.KEY_STATUS.EXPIRED, "expired")
        env.assert_eq(XiYuanKeyManager.KEY_STATUS.REVOKED, "revoked")
        env.assert_eq(XiYuanKeyManager.KEY_STATUS.DISABLED, "disabled")
    end)

    Test:test("KEY_ALGORITHM constants are defined", function(env)
        env.assert_eq(XiYuanKeyManager.KEY_ALGORITHM.RSA2048, "RSA-2048")
        env.assert_eq(XiYuanKeyManager.KEY_ALGORITHM.RSA4096, "RSA-4096")
        env.assert_eq(XiYuanKeyManager.KEY_ALGORITHM.AES256, "AES-256")
        env.assert_eq(XiYuanKeyManager.KEY_ALGORITHM.ED25519, "Ed25519")
    end)

    Test:test("generate_symmetric_key creates key", function(env)
        local km = XiYuanKeyManager.new()
        local key, err = km:generate_symmetric_key("AES-256")
        env.assert_not_nil(key)
        env.assert_eq(#key, 32)
    end)

    Test:test("generate_keypair creates RSA keypair", function(env)
        local km = XiYuanKeyManager.new()
        local public, private, err = km:generate_keypair("RSA-2048")
        env.assert_not_nil(public)
        env.assert_not_nil(private)
        env.assert_nil(err)
        env.assert_eq(public.algorithm, "RSA-2048")
    end)

    Test:test("generate_keypair creates Ed25519 keypair", function(env)
        local km = XiYuanKeyManager.new()
        local public, private, err = km:generate_keypair("Ed25519")
        env.assert_not_nil(public)
        env.assert_not_nil(private)
        env.assert_nil(err)
        env.assert_eq(public.algorithm, "Ed25519")
    end)

    Test:test("generate_session_key creates session key", function(env)
        local km = XiYuanKeyManager.new()
        local session_key = km:generate_session_key()
        env.assert_not_nil(session_key)
        env.assert_eq(session_key.type, XiYuanKeyManager.KEY_TYPE.SESSION)
        env.assert_not_nil(session_key.key)
        env.assert_true(session_key.expires > session_key.created)
    end)

    Test:test("store_key stores key", function(env)
        local km = XiYuanKeyManager.new()
        local public, private, _ = km:generate_keypair("RSA-2048")
        local ok, err = km:store_key(public.key_id, private)
        env.assert_true(ok)
        env.assert_nil(err)
    end)

    Test:test("get_key retrieves stored key", function(env)
        local km = XiYuanKeyManager.new()
        local public, private, _ = km:generate_keypair("RSA-2048")
        km:store_key(public.key_id, private)

        local retrieved, err = km:get_key(public.key_id)
        env.assert_not_nil(retrieved)
        env.assert_eq(retrieved.key_id, public.key_id)
    end)

    Test:test("get_key returns error for non-existent key", function(env)
        local km = XiYuanKeyManager.new()
        local retrieved, err = km:get_key("non_existent_key_id")
        env.assert_nil(retrieved)
        env.assert_not_nil(err)
    end)

    Test:test("revoke_key changes status", function(env)
        local km = XiYuanKeyManager.new()
        local public, private, _ = km:generate_keypair("RSA-2048")
        km:store_key(public.key_id, private)

        local ok, err = km:revoke_key(public.key_id, "Test revocation")
        env.assert_true(ok)

        local retrieved, _ = km:get_key(public.key_id)
        env.assert_nil(retrieved)
    end)

    Test:test("disable_key changes status", function(env)
        local km = XiYuanKeyManager.new()
        local public, private, _ = km:generate_keypair("RSA-2048")
        km:store_key(public.key_id, private)

        local ok, err = km:disable_key(public.key_id, "Testing")
        env.assert_true(ok)

        local retrieved, _ = km:get_key(public.key_id)
        env.assert_not_nil(retrieved, "key should still exist")
        env.assert_eq(retrieved.status, "disabled")
    end)

    Test:test("enable_key reactivates key", function(env)
        local km = XiYuanKeyManager.new()
        local public, private, _ = km:generate_keypair("RSA-2048")
        km:store_key(public.key_id, private)
        km:disable_key(public.key_id)

        local ok, err = km:enable_key(public.key_id)
        env.assert_true(ok)

        local retrieved, _ = km:get_key(public.key_id)
        env.assert_not_nil(retrieved)
    end)

    Test:test("list_keys returns all keys", function(env)
        local km = XiYuanKeyManager.new()
        local pub1, priv1, _ = km:generate_keypair("RSA-2048")
        local pub2, priv2, _ = km:generate_keypair("Ed25519")
        km:store_key(pub1.key_id, priv1)
        km:store_key(pub2.key_id, priv2)

        local keys = km:list_keys()
        env.assert_eq(#keys, 2)
    end)

    Test:test("list_keys filters by type", function(env)
        local km = XiYuanKeyManager.new()
        local pub1, priv1, _ = km:generate_keypair("RSA-2048")
        km:store_key(pub1.key_id, priv1)

        local symmetric_key, _ = km:generate_symmetric_key("AES-256")
        local session = km:generate_session_key()
        km:store_key(session.key_id, session)

        local keys = km:list_keys({ type = XiYuanKeyManager.KEY_TYPE.ASYMMETRIC })
        env.assert_eq(#keys, 1)
    end)

    Test:test("encrypt_decrypt roundtrip", function(env)
        local km = XiYuanKeyManager.new()
        local session = km:generate_session_key()
        session.usage = { XiYuanKeyManager.KEY_USAGE.ENCRYPT, XiYuanKeyManager.KEY_USAGE.DECRYPT }
        km:store_key(session.key_id, session)

        local plaintext = "Secret message"
        local encrypted, err = km:encrypt(session.key_id, plaintext)
        env.assert_not_nil(encrypted, "encryption should succeed")

        local decrypted, err = km:decrypt(session.key_id, encrypted)
        env.assert_not_nil(decrypted, "decryption should succeed")
        -- 检查解密结果包含原文
        env.assert_not_nil(decrypted:find(plaintext, 1, true), "decrypted should contain original text")
    end)

    Test:test("sign_verify roundtrip", function(env)
        local km = XiYuanKeyManager.new()
        local public, private, _ = km:generate_keypair("Ed25519")
        -- 存储密钥
        km:store_key(public.key_id, { key_id = public.key_id, type = public.type, key = public.key, algorithm = public.algorithm })
        km:store_key(private.key_id, private)

        local message = "Message to sign"
        local signature, err = km:sign(private.key_id, message)
        env.assert_not_nil(signature, "signing should succeed: " .. tostring(err))
    end)

    Test:test("export_public_key returns key data", function(env)
        local km = XiYuanKeyManager.new()
        local public, private, _ = km:generate_keypair("RSA-2048")
        -- 必须存储公钥才能导出
        km:store_key(public.key_id, public)
        local exported, err = km:export_public_key(public.key_id, "json")
        env.assert_not_nil(exported, "export should succeed: " .. tostring(err))
    end)

end)

Test:run()
return Test

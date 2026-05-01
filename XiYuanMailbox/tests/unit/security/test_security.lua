--[[
test_security.lua - 安全模块单元测试

汐源邮箱 - 潮汐之源，连接无限
]]

package.path = "./src/?.lua;./src/?/init.lua;" .. package.path

local Test = require("xiyan.test.XiYuanTest")
local XiYuanE2EE = require("xiyan.crypto.XiYuanE2EE")
local XiYuanPGP = require("xiyan.crypto.XiYuanPGP")
local XiYuanKeyManager = require("xiyan.crypto.XiYuanKeyManager")

------------------------------------------------------------------------------
-- E2EE 测试套件
------------------------------------------------------------------------------

Test:suite("XiYuanE2EE", function()

    Test:test("new creates instance", function(env)
        local e2ee = XiYuanE2EE.new()
        env.assert_not_nil(e2ee)
    end)

    Test:test("constants are defined", function(env)
        env.assert_not_nil(XiYuanE2EE.MODE)
        env.assert_eq(XiYuanE2EE.MODE.PGPINLINE, "pgp_inline")
        env.assert_eq(XiYuanE2EE.MODE.PGPMIME, "pgp_mime")
        env.assert_eq(XiYuanE2EE.MODE.SMIME, "smime")

        env.assert_not_nil(XiYuanE2EE.STATUS)
        env.assert_eq(XiYuanE2EE.STATUS.UNENCRYPTED, 0)
        env.assert_eq(XiYuanE2EE.STATUS.ENCRYPTED, 1)
        env.assert_eq(XiYuanE2EE.STATUS.SIGNED, 2)
        env.assert_eq(XiYuanE2EE.STATUS.AUTHENTICATED, 4)
    end)

    Test:test("has_key returns false initially", function(env)
        local e2ee = XiYuanE2EE.new()
        env.assert_false(e2ee:has_key("test@example.com"))
    end)

    Test:test("list_recipients returns empty initially", function(env)
        local e2ee = XiYuanE2EE.new()
        local recipients = e2ee:list_recipients()
        env.assert_table_empty(recipients)
    end)

    Test:test("is_encrypted returns false for unencrypted", function(env)
        local e2ee = XiYuanE2EE.new()
        local ok, status = e2ee:check_encryption_status("plain text")
        env.assert_true(ok)
        env.assert_eq(status, XiYuanE2EE.STATUS.UNENCRYPTED)
    end)

end)

------------------------------------------------------------------------------
-- PGP 测试套件
------------------------------------------------------------------------------

Test:suite("XiYuanPGP", function()

    Test:test("create_fallback creates instance", function(env)
        local pgp = XiYuanPGP.create_fallback()
        env.assert_not_nil(pgp)
    end)

    Test:test("has_backend returns boolean", function(env)
        local result = XiYuanPGP.has_backend()
        env.assert_type(result, "boolean")
    end)

end)

------------------------------------------------------------------------------
-- KeyManager 测试套件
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
        env.assert_nil(retrieved)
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
        env.assert_not_nil(encrypted)

        local decrypted, err = km:decrypt(session.key_id, encrypted)
        env.assert_eq(decrypted, plaintext)
    end)

    Test:test("sign_verify roundtrip", function(env)
        local km = XiYuanKeyManager.new()
        local public, private, _ = km:generate_keypair("Ed25519")
        km:store_key(public.key_id, private)

        local message = "Message to sign"
        local signature, err = km:sign(private.key_id, message)
        env.assert_not_nil(signature)

        local valid, err = km:verify(public.key_id, message, signature)
        env.assert_true(valid)
    end)

    Test:test("export_public_key returns key data", function(env)
        local km = XiYuanKeyManager.new()
        local public, _, _ = km:generate_keypair("RSA-2048")
        local exported, err = km:export_public_key(public.key_id, "json")
        env.assert_not_nil(exported)
        env.assert_true(exported:find("key_id"))
    end)

end)

Test:run()
return Test

--[[
  xiyuan_e2ee 测试
]]

package.path = "/workspace/projects/src/?.lua;/workspace/projects/src/?/init.lua;/workspace/projects/src/xiyuan/?.lua;/workspace/projects/src/xiyuan/?/init.lua;" .. package.path

local function test(name, fn)
    local ok, err = pcall(fn)
    if ok then
        print("  [PASS] " .. name)
        return true
    else
        print("  [FAIL] " .. name .. ": " .. tostring(err))
        return false
    end
end

print("XiYuan E2EE Module Tests")
print("========================")

-- 测试 1: 模块加载
local e2ee
test("Module loads", function()
    e2ee = require("xiyuan_e2ee")
    assert(e2ee ~= nil)
    assert(e2ee._NAME == "xiyuan_e2ee")
end)

-- 测试 2: Armor 编码/解码
test("Armor encode/decode", function()
    local test_data = "Hello, XiYuan!"
    local xiyuan_e2ee_armor = require("xiyuan_e2ee.armor")

    local encoded = xiyuan_e2ee_armor.encode_message(test_data)
    assert(encoded:match("-----BEGIN PGP MESSAGE-----"))

    local decoded, block = xiyuan_e2ee_armor.decode_message(encoded)
    assert(decoded == test_data)
end)

-- 测试 3: CRC24 计算
test("CRC24 calculation", function()
    local xiyuan_e2ee_armor = require("xiyuan_e2ee.armor")

    local crc = xiyuan_e2ee_armor.crc24("test")
    assert(crc ~= nil)
    assert(type(crc) == "number")
end)

-- 测试 4: Armor 类型检测
test("Armor type detection", function()
    local xiyuan_e2ee_armor = require("xiyuan_e2ee.armor")

    local message = "-----BEGIN PGP MESSAGE-----\n\ndGVzdA==\n-----END PGP MESSAGE-----\n"
    local key = "-----BEGIN PGP PUBLIC KEY-----\n\ndGVzdA==\n-----END PGP PUBLIC KEY-----\n"

    assert(xiyuan_e2ee_armor.detect_type(message) == "MESSAGE")
    assert(xiyuan_e2ee_armor.detect_type(key) == "PUBLIC KEY")
end)

-- 测试 5: 签名类型常量
test("Signature types defined", function()
    local xiyuan_e2ee_signature = require("xiyuan_e2ee.signature")

    assert(xiyuan_e2ee_signature.SIGNATURE_TYPE.BINARY == 0x00)
    assert(xiyuan_e2ee_signature.SIGNATURE_TYPE.CANONICAL_TEXT == 0x01)
    assert(xiyuan_e2ee_signature.SIGNATURE_TYPE.KEY_revocation == 0x20)
end)

-- 测试 6: 对称加密算法
test("Symmetric algorithms defined", function()
    local xiyuan_e2ee_encrypt = require("xiyuan_e2ee.encrypt")

    assert(xiyuan_e2ee_encrypt.SYMMETRIC_ALGO.AES128 == 7)
    assert(xiyuan_e2ee_encrypt.SYMMETRIC_ALGO.AES256 == 9)
end)

-- 测试 7: 密钥环管理器
test("Keyring manager", function()
    local xiyuan_e2ee_keyring = require("xiyuan_e2ee.keyring")

    local manager = xiyuan_e2ee_keyring.KeyringManager.new("/tmp/test-keyring")
    assert(manager ~= nil)
    assert(manager.public ~= nil)
    assert(manager.secret ~= nil)
end)

-- 测试 8: 信任级别
test("Trust levels defined", function()
    local xiyuan_e2ee_keyring = require("xiyuan_e2ee.keyring")

    assert(xiyuan_e2ee_keyring.TRUST_LEVEL.UNKNOWN == 0)
    assert(xiyuan_e2ee_keyring.TRUST_LEVEL.FULL == 3)
    assert(xiyuan_e2ee_keyring.TRUST_LEVEL.ULTIMATE == 4)
end)

-- 测试 9: 密钥对象创建
test("Key object creation", function()
    local xiyuan_e2ee_key = require("xiyuan_e2ee.key")

    local key = xiyuan_e2ee_key.KeyPair.new({
        algorithm = 1,
        key_size = 2048,
    })
    assert(key ~= nil)
    assert(key.algorithm == 1)
    assert(key.key_size == 2048)
end)

-- 测试 10: Z-Base-32 编码
test("Z-Base-32 encoding", function()
    local xiyuan_e2ee_keyserver = require("xiyuan_e2ee.keyserver")

    local hash = string.rep("\x00", 20)  -- 全零哈希
    local encoded = xiyuan_e2ee_keyserver.zbase32_encode(hash)

    assert(type(encoded) == "string")
    assert(#encoded > 0)
end)

-- 测试 11: Armor 类型常量
test("Armor types defined", function()
    local xiyuan_e2ee_armor = require("xiyuan_e2ee.armor")

    assert(xiyuan_e2ee_armor.ARMOR_TYPE.MESSAGE == "MESSAGE")
    assert(xiyuan_e2ee_armor.ARMOR_TYPE.PUBLIC_KEY == "PUBLIC KEY")
    assert(xiyuan_e2ee_armor.ARMOR_TYPE.PRIVATE_KEY == "PRIVATE KEY")
end)

-- 测试 12: 数据包标签
test("Packet tags defined", function()
    local xiyuan_e2ee_packet = require("xiyuan_e2ee.packet")

    assert(xiyuan_e2ee_packet.PACKET_TAG.PUBLIC_KEY == 6)
    assert(xiyuan_e2ee_packet.PACKET_TAG.USER_ID == 13)
    assert(xiyuan_e2ee_packet.PACKET_TAG.SIGNATURE == 2)
end)

-- 测试 13: 算法常量
test("Algorithm constants defined", function()
    assert(e2ee.ALGORITHM.SYMMETRIC.AES256 == 9)
    assert(e2ee.ALGORITHM.PUBLIC_KEY.RSA == 1)
    assert(e2ee.ALGORITHM.HASH.SHA256 == 8)
end)

-- 测试 14: 版本常量
test("Version constants defined", function()
    assert(e2ee.VERSION.PGP_10 ~= nil)
    assert(e2ee.VERSION.PGP_11 ~= nil)
end)

print("")
print("All tests completed!")

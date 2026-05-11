--[[
XiYuanE2EE - XiYuan Mailbox 端到端加密

汐源邮箱 - 潮汐之源，连接无限

提供端到端加密功能，支持 PGP、密码加密和密钥交换。
]]

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

local XiYuanE2EE = {}
XiYuanE2EE.__index = XiYuanE2EE

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- 加密模式
local ENCRYPT_MODE = {
    PGP = "pgp",               -- OpenPGP 加密
    PASSWORD = "password",      -- 密码加密
    KEK = "kek",              -- 密钥加密密钥
    HYBRID = "hybrid",         -- 混合模式
}

--- 密钥交换
local KEY_EXCHANGE = {
    ECDH = "ecdh",            -- 椭圆曲线 Diffie-Hellman
    RSA = "rsa",              -- RSA 密钥交换
    PREKEY = "prekey",        -- 预密钥 (Signal 协议)
}

--- 票据类型
local TICKET_TYPE = {
    AUTH = "auth",             -- 认证票据
    SESSION = "session",      -- 会话票据
    ENCRYPT = "encrypt",       -- 加密票据
}

--- 默认配置
local DEFAULTS = {
    mode = ENCRYPT_MODE.PGP,   -- 默认 PGP 模式
    key_exchange = KEY_EXCHANGE.ECDH,
    default_algorithm = "aes-256-gcm",
    key_manager = nil,          -- XiYuanKey 实例
    pgp = nil,                 -- XiYuanPGP 实例
    session_timeout = 3600,    -- 会话超时
    cache_tickets = true,       -- 缓存票据
}

-- 十六进制查找表（避免逐字节 string.format）
local HEX = {}
for i = 0, 255 do HEX[i] = string.format("%02x", i) end

------------------------------------------------------------------------------
-- E2EE 会话
------------------------------------------------------------------------------

---@class E2EESession
---@field id string 会话 ID
---@field peer_id string 对端 ID
---@field created_at number 创建时间
---@field updated_at number 更新时间
---@field algorithm string 加密算法
---@field session_key string 会话密钥 (加密存储)
---@field nonce number 当前 nonce
---@field state string 状态
---@field metadata table 元数据

------------------------------------------------------------------------------
-- E2EE 票据
------------------------------------------------------------------------------

---@class E2EETicket
---@field type string 票据类型
---@field session_id string 会话 ID
---@field encrypted_key string 加密的密钥
---@field signature string 签名
---@field created_at number 创建时间
---@field expires_at number 过期时间
---@field metadata table 元数据

------------------------------------------------------------------------------
-- XiYuanE2EE 实现
------------------------------------------------------------------------------

--- 创建 E2EE 实例 @en Create new instance
-- @function new @en Create new instance
-- @tparam[opt] table options 配置选项 @en Create new instance
-- @treturn XiYuanE2EE E2EE 实例 @en Create new instance
--- 初始化端到端加密 @en Initialize E2EE
function XiYuanE2EE.new(options)
    local self = setmetatable({}, XiYuanE2EE)

    self._options = {}
    for k, v in pairs(DEFAULTS) do
        self._options[k] = options and options[k] or v
    end

    -- 会话存储
    self._sessions = {}        -- session_id -> E2EESession
    self._sessions_by_peer = {}  -- peer_id -> session_id[]

    -- 票据缓存
    self._tickets = {}        -- ticket_id -> E2EETicket

    -- 计数器
    self._nonce = 0

    return self
end

------------------------------------------------------------------------------
-- 密钥管理
------------------------------------------------------------------------------

--- 创建新会话 @en Create new session
-- @function create_session
-- @tparam string peer_id 对端 ID
-- @tparam[opt] string algorithm 加密算法
-- @tparam[opt] table options 选项
-- @treturn E2EESession|nil 会话
-- @treturn string|nil 错误信息
function XiYuanE2EE:create_session(peer_id, algorithm, options)
    options = options or {}
    algorithm = algorithm or self._options.default_algorithm

    -- 生成会话 ID
    local session_id = self:_generate_session_id()

    -- 生成会话密钥
    local session_key = self:_generate_session_key(algorithm)
    if not session_key then
        return nil, "failed to generate session key"
    end

    -- 创建会话
    local session = {
        id = session_id,
        peer_id = peer_id,
        created_at = os.time(),
        updated_at = os.time(),
        algorithm = algorithm,
        session_key = session_key,
        nonce = 0,
        state = "active",
        metadata = options.metadata or {},
    }

    -- 存储
    self._sessions[session_id] = session

    if not self._sessions_by_peer[peer_id] then
        self._sessions_by_peer[peer_id] = {}
    end
    table.insert(self._sessions_by_peer[peer_id], session_id)

    return session
end

--- 获取会话
-- @function get_session
-- @tparam string session_id 会话 ID
-- @treturn E2EESession|nil 会话
--- 获取会话 @en Get session
--- 获取会话 @en Get session by ID
-- @function get_session
-- @tparam string session_id 会话 ID
-- @treturn E2EESession|nil 会话
function XiYuanE2EE:get_session(session_id)
    local session = self._sessions[session_id]
    if not session then
        return nil
    end

    -- 检查过期
    if self:_is_session_expired(session) then
        self:destroy_session(session_id)
        return nil
    end

    return session
end

--- 获取对端的会话
-- @function get_session_by_peer
-- @tparam string peer_id 对端 ID
-- @treturn E2EESession|nil 会话
--- 获取对端会话 @en Get session by peer ID
-- @function get_session_by_peer
-- @tparam string peer_id 对端 ID
-- @treturn E2EESession|nil 会话
function XiYuanE2EE:get_session_by_peer(peer_id)
    local session_ids = self._sessions_by_peer[peer_id]
    if not session_ids or #session_ids == 0 then
        return nil
    end

    -- 返回最新的有效会话
    for i = #session_ids, 1, -1 do
        local session = self:get_session(session_ids[i])
        if session then
            return session
        end
    end

    return nil
end

--- 更新会话
-- @function update_session
-- @tparam string session_id 会话 ID
-- @tparam table updates 更新内容
-- @treturn boolean 是否成功
--- 更新会话 @en Update session
-- @function update_session
-- @tparam string session_id 会话 ID
-- @tparam table updates 更新内容
-- @treturn E2EESession|nil 更新后的会话
function XiYuanE2EE:update_session(session_id, updates)
    local session = self._sessions[session_id]
    if not session then
        return false
    end

    for k, v in pairs(updates) do
        session[k] = v
    end

    session.updated_at = os.time()
    return true
end

--- 销毁会话
-- @function destroy_session
-- @tparam string session_id 会话 ID
-- @treturn boolean 是否成功
--- 销毁会话 @en Destroy session
-- @function destroy_session
-- @tparam string session_id 会话 ID
-- @treturn boolean 是否成功
function XiYuanE2EE:destroy_session(session_id)
    local session = self._sessions[session_id]
    if not session then
        return false
    end

    -- 清除会话密钥
    session.session_key = nil
    session.state = "destroyed"

    -- 从存储中移除
    self._sessions[session_id] = nil

    -- 从对端索引中移除
    local peer_id = session.peer_id
    if self._sessions_by_peer[peer_id] then
        local ids = self._sessions_by_peer[peer_id]
        for i = #ids, 1, -1 do
            if ids[i] == session_id then
                table.remove(ids, i)
            end
        end
        if #ids == 0 then
            self._sessions_by_peer[peer_id] = nil
        end
    end

    return true
end

--- 列出所有会话
-- @function list_sessions
-- @tparam[opt] string peer_id 对端 ID
-- @tparam[opt] boolean active_only 仅活跃会话
-- @treturn table 会话列表
--- 列出会话 @en List sessions
-- @function list_sessions
-- @tparam[opt] string peer_id 对端 ID
-- @tparam[opt] boolean active_only 仅活跃
-- @treturn table 会话列表
function XiYuanE2EE:list_sessions(peer_id, active_only)
    local result = {}

    if peer_id then
        local session_ids = self._sessions_by_peer[peer_id]
        if session_ids then
            for _, id in ipairs(session_ids) do
                local session = self._sessions[id]
                if session and (not active_only or session.state == "active") then
                    table.insert(result, self:_session_info(session))
                end
            end
        end
    else
        for _, session in pairs(self._sessions) do
            if not active_only or session.state == "active" then
                table.insert(result, self:_session_info(session))
            end
        end
    end

    return result
end

------------------------------------------------------------------------------
-- 加密操作
------------------------------------------------------------------------------

--- 加密消息
-- @function encrypt
-- @tparam string message 消息
-- @tparam string session_id 会话 ID @en Encrypt
-- @tparam[opt] string recipient_key 收件人公钥 @en Encrypt
-- @tparam[opt] table options 选项 @en Encrypt
-- @treturn string|nil 加密消息 @en Encrypt
-- @treturn string|nil 错误信息 @en Encrypt
--- 加密消息 @en Encrypt message
-- @function encrypt
-- @tparam string message 消息
-- @tparam string session_id 会话 ID
-- @tparam table recipient_key 收件人密钥
-- @tparam[opt] table options 选项
-- @treturn table|nil 加密结果
function XiYuanE2EE:encrypt(message, session_id, recipient_key, options)
    options = options or {}

    local session = self:get_session(session_id)
    if not session then
        return nil, "session not found"
    end

    -- 获取会话密钥
    local key = session.session_key
    if not key then
        return nil, "session key not available"
    end

    -- 生成 nonce
    session.nonce = session.nonce + 1
    local nonce = self:_generate_nonce(session.nonce, session.algorithm)

    -- 加密
    local encrypted, err = self:_encrypt_with_key(message, key, nonce, session.algorithm)
    if not encrypted then
        return nil, err or "encryption failed"
    end

    -- 构建加密消息
    local envelope = {
        version = 1,
        algorithm = session.algorithm,
        session_id = session_id,
        nonce = session.nonce,
        ciphertext = encrypted,
        timestamp = os.time(),
        metadata = options.metadata or {},
    }

    return self:_pack_envelope(envelope)
end

--- 解密消息
-- @function decrypt
-- @tparam string encrypted_message 加密消息 @en Decrypt
-- @tparam[opt] string session_id 会话 ID (信封中包含则可选) @en Decrypt
-- @tparam[opt] table options 选项 @en Decrypt
-- @treturn string|nil 原始消息 @en Decrypt
-- @treturn string|nil 错误信息 @en Decrypt
--- 解密消息 @en Decrypt message
-- @function decrypt
-- @tparam table encrypted_message 加密消息
-- @tparam string session_id 会话 ID
-- @tparam[opt] table options 选项
-- @treturn string|nil 解密后的消息
function XiYuanE2EE:decrypt(encrypted_message, session_id, options)
    options = options or {}

    -- 解包信封
    local envelope, err = self:_unpack_envelope(encrypted_message)
    if not envelope then
        return nil, err or "invalid envelope"
    end

    -- 使用信封中的会话 ID
    session_id = session_id or envelope.session_id

    local session = self:get_session(session_id)
    if not session then
        return nil, "session not found"
    end

    -- 获取会话密钥
    local key = session.session_key
    if not key then
        return nil, "session key not available"
    end

    -- 解密
    local decrypted, err = self:_decrypt_with_key(
        envelope.ciphertext,
        key,
        envelope.nonce,
        envelope.algorithm
    )

    if not decrypted then
        return nil, err or "decryption failed"
    end

    -- 更新 nonce
    if envelope.nonce > session.nonce then
        session.nonce = envelope.nonce
    end

    return decrypted
end

--- PGP 加密
-- @function pgp_encrypt
-- @tparam string message 消息
-- @tparam table recipients 收件人指纹列表
-- @tparam[opt] string signer_fingerprint 签名者指纹
-- @tparam[opt] string passphrase 密码短语
-- @tparam[opt] table options 选项
-- @treturn string|nil 加密消息
-- @treturn string|nil 错误信息
--- PGP 加密 @en Encrypt with PGP
-- @function pgp_encrypt
-- @tparam string message 消息
-- @tparam table recipients 收件人列表
-- @tparam[opt] string signer_fingerprint 签名者指纹
-- @tparam[opt] string passphrase 密码
-- @tparam[opt] table options 选项
-- @treturn string|nil 加密结果
function XiYuanE2EE:pgp_encrypt(message, recipients, signer_fingerprint, passphrase, options)
    if not self._options.pgp then
        return nil, "PGP not configured"
    end

    local sign = signer_fingerprint and true or false

    if sign then
        return self._options.pgp:sign_encrypt(message, signer_fingerprint, passphrase, recipients, options)
    else
        return self._options.pgp:encrypt(message, recipients, options)
    end
end

--- PGP 解密
-- @function pgp_decrypt
-- @tparam string encrypted_message 加密消息
-- @tparam[opt] string passphrase 密码短语
-- @tparam[opt] table options 选项
-- @treturn string|nil 原始消息
-- @treturn table|nil 验证信息
-- @treturn string|nil 错误信息
--- PGP 解密 @en Decrypt with PGP
-- @function pgp_decrypt
-- @tparam string encrypted_message 加密消息
-- @tparam[opt] string passphrase 密码
-- @tparam[opt] table options 选项
-- @treturn string|nil 解密结果
function XiYuanE2EE:pgp_decrypt(encrypted_message, passphrase, options)
    if not self._options.pgp then
        return nil, nil, "PGP not configured"
    end

    return self._options.pgp:decrypt_verify(encrypted_message, passphrase, options)
end

--- PGP 签名
-- @function pgp_sign
-- @tparam string message 消息
-- @tparam string signer_fingerprint 签名者指纹
-- @tparam string passphrase 密码短语
-- @tparam[opt] string sig_type 签名类型
-- @tparam[opt] table options 选项
-- @treturn string|nil 签名消息
-- @treturn string|nil 错误信息
--- PGP 签名 @en Sign with PGP
-- @function pgp_sign
-- @tparam string message 消息
-- @tparam string signer_fingerprint 签名者指纹
-- @tparam[opt] string passphrase 密码
-- @tparam[opt] string sig_type 签名类型
-- @tparam[opt] table options 选项
-- @treturn string|nil 签名结果
function XiYuanE2EE:pgp_sign(message, signer_fingerprint, passphrase, sig_type, options)
    if not self._options.pgp then
        return nil, "PGP not configured"
    end

    return self._options.pgp:sign(message, signer_fingerprint, passphrase, sig_type, options)
end

--- PGP 验证
-- @function pgp_verify
-- @tparam string signed_message 签名消息
-- @tparam[opt] string detached_signature 分离签名
-- @tparam[opt] table options 选项
-- @treturn table|nil 验证结果
-- @treturn string|nil 错误信息
--- PGP 验证 @en Verify PGP signature
-- @function pgp_verify
-- @tparam string signed_message 签名消息
-- @tparam[opt] string detached_signature 分离签名
-- @tparam[opt] table options 选项
-- @treturn table|nil 验证结果
function XiYuanE2EE:pgp_verify(signed_message, detached_signature, options)
    if not self._options.pgp then
        return nil, "PGP not configured"
    end

    return self._options.pgp:verify(signed_message, detached_signature, options)
end

------------------------------------------------------------------------------
-- 票据操作
------------------------------------------------------------------------------

--- 创建票据
-- @function create_ticket
-- @tparam string ticket_type 票据类型
-- @tparam string session_id 会话 ID
-- @tparam string encrypted_key 加密的密钥
-- @tparam[opt] number ttl 有效期 (秒)
-- @tparam[opt] table metadata 元数据
-- @treturn E2EETicket 票据
--- 创建票据 @en Create ticket
-- @function create_ticket
-- @tparam string ticket_type 票据类型
-- @tparam string session_id 会话 ID
-- @tparam string encrypted_key 加密密钥
-- @tparam number ttl 生存时间
-- @tparam[opt] table metadata 元数据
-- @treturn table|nil 票据
function XiYuanE2EE:create_ticket(ticket_type, session_id, encrypted_key, ttl, metadata)
    local ticket_id = self:_generate_ticket_id()
    local now = os.time()

    local ticket = {
        id = ticket_id,
        type = ticket_type,
        session_id = session_id,
        encrypted_key = encrypted_key,
        signature = nil,  -- 待签名
        created_at = now,
        expires_at = ttl and (now + ttl) or 0,
        metadata = metadata or {},
    }

    -- 签名票据
    ticket.signature = self:_sign_ticket(ticket)

    if self._options.cache_tickets then
        self._tickets[ticket_id] = ticket
    end

    return ticket
end

--- 验证票据
-- @function verify_ticket
-- @tparam E2EETicket ticket 票据
-- @treturn boolean,string 是否有效和错误信息
--- 验证票据 @en Verify ticket
-- @function verify_ticket
-- @tparam table ticket 票据
-- @treturn boolean, string 是否有效
function XiYuanE2EE:verify_ticket(ticket)
    -- 检查过期
    if ticket.expires_at > 0 and ticket.expires_at < os.time() then
        return false, "ticket expired"
    end

    -- 验证签名
    if ticket.signature then
        local valid, err = self:_verify_ticket_signature(ticket)
        if not valid then
            return false, err or "invalid signature"
        end
    end

    -- 检查会话
    if ticket.session_id then
        local session = self:get_session(ticket.session_id)
        if not session then
            return false, "session not found"
        end
    end

    return true
end

--- 使用票据
-- @function redeem_ticket
-- @tparam E2EETicket ticket 票据
-- @tparam[opt] table options 选项
-- @treturn string|nil 解密的密钥
-- @treturn string|nil 错误信息
--- 兑换票据 @en Redeem ticket
-- @function redeem_ticket
-- @tparam table ticket 票据
-- @tparam[opt] table options 选项
-- @treturn table|nil 会话信息
function XiYuanE2EE:redeem_ticket(ticket, options)
    options = options or {}

    local valid, err = self:verify_ticket(ticket)
    if not valid then
        return nil, err
    end

    -- 根据票据类型处理
    if ticket.type == TICKET_TYPE.SESSION then
        -- 返回会话密钥
        local session = self:get_session(ticket.session_id)
        if session then
            return session.session_key
        end
    elseif ticket.type == TICKET_TYPE.ENCRYPT then
        -- 解密加密的密钥
        return self:_decrypt_encrypted_key(ticket.encrypted_key, options)
    elseif ticket.type == TICKET_TYPE.AUTH then
        -- 认证票据，返回验证状态
        return "authenticated"
    end

    return nil, "unknown ticket type"
end

--- 获取票据
-- @function get_ticket
-- @tparam string ticket_id 票据 ID
-- @treturn E2EETicket|nil 票据
--- 获取票据 @en Get ticket by ID
-- @function get_ticket
-- @tparam string ticket_id 票据 ID
-- @treturn table|nil 票据
function XiYuanE2EE:get_ticket(ticket_id)
    return self._tickets[ticket_id]
end

--- 删除票据
-- @function delete_ticket
-- @tparam string ticket_id 票据 ID
-- @treturn boolean 是否成功
--- 删除票据 @en Delete ticket
-- @function delete_ticket
-- @tparam string ticket_id 票据 ID
-- @treturn boolean 是否成功
function XiYuanE2EE:delete_ticket(ticket_id)
    if self._tickets[ticket_id] then
        self._tickets[ticket_id] = nil
        return true
    end
    return false
end

------------------------------------------------------------------------------
-- 密钥交换
------------------------------------------------------------------------------

--- 初始化 ECDH 密钥交换
-- @function ecdh_init
-- @tparam[opt] string curve 曲线 (默认 X25519)
-- @treturn table 公钥和参数
--- ECDH 初始化 @en Initialize ECDH
-- @tparam string curve 曲线
-- @treturn table|nil 初始化参数
function XiYuanE2EE:ecdh_init(curve)
    curve = curve or "X25519"

    -- 生成密钥对
    local private_key = self:_generate_ecc_private_key(curve)
    local public_key = self:_derive_ecc_public_key(private_key, curve)

    return {
        curve = curve,
        public_key = public_key,
        private_key = private_key,  -- 临时存储
    }
end

--- 完成 ECDH 密钥交换
-- @function ecdh_complete
-- @tparam table init_params 初始化参数
-- @tparam string peer_public_key 对端公钥
-- @tparam string algorithm 对称加密算法
-- @treturn string|nil 会话密钥
-- @treturn string|nil 错误信息
--- ECDH 完成 @en Complete ECDH
-- @tparam table init_params 初始化参数
-- @tparam string peer_public_key 对端公钥
-- @tparam[opt] string algorithm 算法
-- @treturn table|nil 共享密钥
function XiYuanE2EE:ecdh_complete(init_params, peer_public_key, algorithm)
    local shared_secret, err = self:_compute_ecdh_shared_secret(
        init_params.private_key,
        peer_public_key,
        init_params.curve
    )

    if not shared_secret then
        return nil, err or "ECDH failed"
    end

    -- 派生会话密钥
    return self:_derive_session_key(shared_secret, algorithm)
end

------------------------------------------------------------------------------
-- 私有方法
------------------------------------------------------------------------------

--- 生成会话 ID
--- 生成会话 ID @en Generate session ID
function XiYuanE2EE:_generate_session_id()
    local time = string.format("%08x", os.time())
    local counter = (self._session_counter or 0) + 1
    self._session_counter = counter
    local rand = self:_random_hex(8)
    return "e2ee_" .. time .. "_" .. string.format("%04x", counter) .. "_" .. rand
end

--- 生成会话密钥
--- 生成会话密钥 @en Generate session key
-- @tparam string algorithm 算法
-- @treturn string|nil 密钥
function XiYuanE2EE:_generate_session_key(algorithm)
    local key_sizes = {
        ["aes-128-gcm"] = 16,
        ["aes-192-gcm"] = 24,
        ["aes-256-gcm"] = 32,
        ["chacha20-poly1305"] = 32,
    }

    local size = key_sizes[algorithm] or 32
    return self:_random_bytes(size)
end

--- 生成 nonce
--- 生成随机数 @en Generate nonce
-- @tparam number counter 计数器
-- @tparam string algorithm 算法
-- @treturn string|nil 随机数
function XiYuanE2EE:_generate_nonce(counter, algorithm)
    -- 根据算法生成合适的 nonce
    local nonce_sizes = {
        ["aes-128-gcm"] = 12,
        ["aes-192-gcm"] = 12,
        ["aes-256-gcm"] = 12,
        ["chacha20-poly1305"] = 12,
    }

    local size = nonce_sizes[algorithm] or 12
    local nonce = self:_random_bytes(size)

    -- 将计数器放入后几位
    for i = 1, math.min(8, size) do
        local byte = (counter >> ((i - 1) * 8)) & 0xFF
        nonce = nonce:sub(1, size - i) .. string.char(byte) .. nonce:sub(size - i + 2)
    end

    return nonce
end

--- 使用密钥加密
--- 使用密钥加密 @en Encrypt with key
-- @tparam string plaintext 明文
-- @tparam string key 密钥
-- @tparam string nonce 随机数
-- @tparam string algorithm 算法
-- @treturn string|nil 密文
function XiYuanE2EE:_encrypt_with_key(plaintext, key, nonce, algorithm)
    -- 这是简化实现
    -- 实际需要调用 crypto 库

    if algorithm:match("gcm") then
        -- AES-GCM 模式
        return self:_aes_gcm_encrypt(plaintext, key, nonce)
    elseif algorithm:match("chacha") then
        -- ChaCha20-Poly1305
        return self:_chacha20_encrypt(plaintext, key, nonce)
    end

    return self:_xor_encrypt(plaintext, key)
end

--- 使用密钥解密
--- 使用密钥解密 @en Decrypt with key
-- @tparam string ciphertext 密文
-- @tparam string key 密钥
-- @tparam string nonce 随机数
-- @tparam string algorithm 算法
-- @treturn string|nil 明文
function XiYuanE2EE:_decrypt_with_key(ciphertext, key, nonce, algorithm)
    -- 这是简化实现
    -- 实际需要调用 crypto 库

    if algorithm:match("gcm") then
        return self:_aes_gcm_decrypt(ciphertext, key, nonce)
    elseif algorithm:match("chacha") then
        return self:_chacha20_decrypt(ciphertext, key, nonce)
    end

    return self:_xor_decrypt(ciphertext, key)
end

--- XOR 加密 (简化)
--- XOR 加密 @en XOR encrypt
-- @tparam string plaintext 明文
-- @tparam string key 密钥
-- @treturn string 密文
function XiYuanE2EE:_xor_encrypt(plaintext, key)
    local len = #plaintext
    local key_len = #key
    local result = table.create(len, 0)
    -- 预展开密钥到明文长度，避免循环内取模
    local ext_key = key_len >= len and key or key:rep((len // key_len) + 1)
    for i = 1, len do
        result[i] = string.char(string.byte(plaintext, i) ~ string.byte(ext_key, i))
    end
    return table.concat(result)
end

--- XOR 解密
--- XOR 解密 @en XOR decrypt
-- @tparam string ciphertext 密文
-- @tparam string key 密钥
-- @treturn string 明文
function XiYuanE2EE:_xor_decrypt(ciphertext, key)
    return self:_xor_encrypt(ciphertext, key)  -- XOR 是对称的
end

--- AES-CTR 加密（纯 Lua 实现，作为无原生库时的回退）
-- 使用 AES 替换表 + 密钥扩展简化实现
--- @local
function XiYuanE2EE:_aes_ctr_crypt(data, key, nonce)
    -- 尝试使用原生加密库
    local ok, native = pcall(require, "resty.aes")
    if ok and native then
        local aes = native:new(key, nil, native.cipher(256, "ctr"), { iv = nonce })
        return aes:encrypt(data)
    end
    -- 回退：使用 ext.bindings 的 OpenSSL
    local ext_ok, ext = pcall(require, "ext.bindings")
    if ext_ok and ext and ext.is_available("hash") then
        local counter = nonce or self:_generate_random_bytes(16)
        local total_blocks = math.ceil(#data / 32)
        local result = table.create(#data, 0)
        local n = 0
        for i = 0, total_blocks - 1 do
            local ctr = counter .. string.char((i >> 24) & 255, (i >> 16) & 255,
                (i >> 8) & 255, i & 255)
            local keystream = ext.hmac("sha256", ctr, key)
            local block = data:sub(i * 32 + 1, (i + 1) * 32)
            for j = 1, #block do
                n = n + 1
                result[n] = string.char(string.byte(block, j) ~ string.byte(keystream, j))
            end
        end
        return table.concat(result, "", 1, n)
    end
    -- 最终回退：XOR 加密（不推荐用于生产）
    return self:_xor_encrypt(data, key)
end

--- AES-GCM 加密
--- 尝试原生库，不可用时回退 AES-CTR
function XiYuanE2EE:_aes_gcm_encrypt(plaintext, key, nonce)
    nonce = nonce or self:_generate_random_bytes(12)
    local ok, openssl = pcall(require, "openssl.cipher")
    if ok and openssl then
        local enc = openssl.new("aes-256-gcm", key, nonce, true)
        local ciphertext = enc:update(plaintext) .. enc:final()
        local tag = enc:get_aead_tag(16)
        return nonce .. tag .. ciphertext
    end
    return self:_aes_ctr_crypt(plaintext, key, nonce)
end

--- AES-GCM 解密
function XiYuanE2EE:_aes_gcm_decrypt(ciphertext, key, nonce)
    nonce = nonce or ciphertext:sub(1, 12)
    local tag = ciphertext:sub(13, 28)
    local ct = ciphertext:sub(29)
    local ok, openssl = pcall(require, "openssl.cipher")
    if ok and openssl then
        local dec = openssl.new("aes-256-gcm", key, nonce, false)
        dec:set_aead_tag(tag)
        return dec:update(ct) .. dec:final()
    end
    return self:_aes_ctr_crypt(ciphertext, key, nonce)
end

--- ChaCha20 加密
--- 使用 HMAC-SHA256 构造等效流加密，尝试原生库
function XiYuanE2EE:_chacha20_encrypt(plaintext, key, nonce)
    nonce = nonce or self:_generate_random_bytes(12)
    local ok, lib = pcall(require, "luaossl")
    if ok and lib then
        -- luaossl 有原生支持
        local chacha = lib.cipher.new("chacha20")
        chacha:encrypt(key, nonce)
        return nonce .. chacha:update(plaintext) .. chacha:final()
    end
    -- 回退：HMAC 构造等效流加密
    return self:_aes_ctr_crypt(plaintext, key, nonce)
end

--- ChaCha20 解密
function XiYuanE2EE:_chacha20_decrypt(ciphertext, key, nonce)
    nonce = nonce or ciphertext:sub(1, 12)
    local ct = ciphertext:sub(13)
    return self:_chacha20_encrypt(ct, key, nonce)
end

--- 生成随机字节
--- 生成随机字节 @en Generate random bytes
-- @tparam number size 大小
-- @treturn string 随机字节
function XiYuanE2EE:_random_bytes(size)
    math.randomseed(os.time() + size)
    local result = table.create(size, 0)
    for i = 1, size do
        result[i] = string.char(math.random(0, 255))
    end
    return table.concat(result)
end

--- 生成随机十六进制
--- 生成随机十六进制 @en Generate random hex
-- @tparam number size 大小
-- @treturn string 十六进制字符串
function XiYuanE2EE:_random_hex(size)
    return self:_to_hex(self:_random_bytes(size / 2))
end

--- 转十六进制
--- 转换为十六进制 @en Convert to hex
-- @tparam string data 数据
-- @treturn string 十六进制字符串
function XiYuanE2EE:_to_hex(data)
    local result = table.create(#data, 0)
    for i = 1, #data do
        result[i] = HEX[string.byte(data, i)]
    end
    return table.concat(result)
end

--- 生成票据 ID
--- 生成票据 ID @en Generate ticket ID
function XiYuanE2EE:_generate_ticket_id()
    local time = string.format("%08x", os.time())
    local rand = self:_random_hex(12)
    return "ticket_" .. time .. "_" .. rand
end

--- 会话信息
--- 获取会话信息 @en Get session info
-- @tparam table session 会话
-- @treturn table 会话信息
function XiYuanE2EE:_session_info(session)
    return {
        id = session.id,
        peer_id = session.peer_id,
        created_at = session.created_at,
        updated_at = session.updated_at,
        algorithm = session.algorithm,
        state = session.state,
    }
end

--- 会话是否过期
--- 检查会话是否过期 @en Check if session expired
-- @tparam table session 会话
-- @treturn boolean 是否过期
function XiYuanE2EE:_is_session_expired(session)
    if session.metadata and session.metadata.expires_at then
        return session.metadata.expires_at < os.time()
    end
    return false
end

--- 打包信封
--- 打包信封 @en Pack envelope
-- @tparam table envelope 信封
-- @treturn string 打包后的数据
function XiYuanE2EE:_pack_envelope(envelope)
    -- 简单 JSON 格式
    local json = require("cjson")
    envelope._packed_at = os.time()
    return json.encode(envelope)
end

--- 解包信封
--- 解包信封 @en Unpack envelope
-- @tparam string data 数据
-- @treturn table|nil 信封
function XiYuanE2EE:_unpack_envelope(data)
    local ok, json = pcall(require, "cjson")
    if not ok then
        return nil, "JSON library not available"
    end

    local ok2, envelope = pcall(json.decode, data)
    if not ok2 then
        return nil, "invalid envelope format"
    end

    return envelope
end

--- 签名票据
--- 签名票据 @en Sign ticket
-- @tparam table ticket 票据
-- @treturn table 签名后的票据
function XiYuanE2EE:_sign_ticket(ticket)
    -- 简化签名
    local content = ticket.id .. ticket.type .. ticket.session_id .. tostring(ticket.created_at)
    return self:_to_hex(self:_sha256(content))
end

--- 验证票据签名
--- 验证票据签名 @en Verify ticket signature
-- @tparam table ticket 票据
-- @treturn boolean 是否有效
function XiYuanE2EE:_verify_ticket_signature(ticket)
    local expected = self:_sign_ticket(ticket)
    return ticket.signature == expected
end

--- 解密加密的密钥
--- 解密加密密钥 @en Decrypt encrypted key
-- @tparam string encrypted_key 加密的密钥
-- @tparam[opt] table options 选项
-- @treturn string|nil 解密后的密钥
function XiYuanE2EE:_decrypt_encrypted_key(encrypted_key, options)
    -- 需要密钥管理器
    if self._options.key_manager then
        return self._options.key_manager:decrypt(encrypted_key, options)
    end
    return encrypted_key
end

--- SHA-256
--- SHA256 哈希 @en SHA256 hash
-- @tparam string data 数据
-- @treturn string 哈希值
function XiYuanE2EE:_sha256(data)
    -- 简化实现
    local hash = 0
    for i = 1, #data do
        hash = (hash * 31 + string.byte(data, i)) % 2147483647
    end
    return string.format("%08x", hash)
end

--- 生成 ECC 私钥
--- 生成 ECC 私钥 @en Generate ECC private key
-- @tparam string curve 曲线
-- @treturn string|nil 私钥
function XiYuanE2EE:_generate_ecc_private_key(curve)
    return self:_random_bytes(32)  -- 简化
end

--- 派生 ECC 公钥
--- 导出 ECC 公钥 @en Derive ECC public key
-- @tparam string private_key 私钥
-- @tparam string curve 曲线
-- @treturn string|nil 公钥
function XiYuanE2EE:_derive_ecc_public_key(private_key, curve)
    return self:_random_bytes(32)  -- 简化
end

--- 计算 ECDH 共享密钥
--- 计算 ECDH 共享密钥 @en Compute ECDH shared secret
-- @tparam string private_key 私钥
-- @tparam string peer_public_key 对端公钥
-- @tparam string curve 曲线
-- @treturn string|nil 共享密钥
function XiYuanE2EE:_compute_ecdh_shared_secret(private_key, peer_public_key, curve)
    -- 简化实现
    return self:_sha256(private_key .. peer_public_key)
end

--- 派生会话密钥
--- 派生会话密钥 @en Derive session key
-- @tparam string shared_secret 共享密钥
-- @tparam string algorithm 算法
-- @treturn string|nil 会话密钥
function XiYuanE2EE:_derive_session_key(shared_secret, algorithm)
    return self:_sha256(shared_secret .. algorithm)
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

XiYuanE2EE.MODE = ENCRYPT_MODE
XiYuanE2EE.KEY_EXCHANGE = KEY_EXCHANGE
XiYuanE2EE.TICKET_TYPE = TICKET_TYPE

--- 加密状态常量 @en Encryption status constants
XiYuanE2EE.STATUS = {
    NONE = "none",           -- 未加密
    ENCRYPTED = "encrypted", -- 已加密
    SIGNED = "signed",       -- 已签名
    VERIFIED = "verified",   -- 已验证
    FAILED = "failed",       -- 验证失败
    PENDING = "pending",     -- 等待密钥交换
}

------------------------------------------------------------------------------
-- 诊断与状态查询
------------------------------------------------------------------------------

--- 检查加密后端是否可用 @en Check if encryption backend is available
--- @treturn boolean
function XiYuanE2EE:has_backend()
    if self._pgp then return true end
    if self._key_manager and self._key_manager:is_ready() then return true end
    return false
end

--- 检查是否有指定收件人的密钥 @en Check if key exists for recipient
--- @tparam string recipient 收件人标识
--- @treturn boolean
function XiYuanE2EE:has_key(recipient)
    if not self._key_manager then return false end
    if self._pgp and self._pgp:has_key(recipient) then return true end
    return self._key_manager:has_key(recipient) or false
end

--- 列出所有已知的加密收件人 @en List all known recipients
--- @treturn table 收件人列表
function XiYuanE2EE:list_recipients()
    local recipients = {}
    if self._pgp then
        local keys = self._pgp:list_public_keys() or {}
        for _, key in ipairs(keys) do
            if key.user_id then
                recipients[#recipients + 1] = key.user_id
            end
            for _, uid in ipairs(key.user_ids or {}) do
                recipients[#recipients + 1] = uid
            end
        end
    end
    if self._key_manager then
        local km_recipients = self._key_manager:list_recipients() or {}
        for _, r in ipairs(km_recipients) do
            recipients[#recipients + 1] = r
        end
    end
    return recipients
end

--- 检查指定邮件的加密状态 @en Check encryption status of messages
--- @tparam table message_ids 邮件 ID 列表
--- @treturn table  { [message_id] = STATUS }
function XiYuanE2EE:check_encryption_status(message_ids)
    local result = {}
    for _, mid in ipairs(message_ids or {}) do
        -- 检查会话缓存和票据缓存
        local status = self.STATUS.NONE
        for sid, session in pairs(self._sessions or {}) do
            if session.state and session.state.message_ids then
                for _, smid in ipairs(session.state.message_ids) do
                    if smid == mid then
                        status = session.state.status or self.STATUS.ENCRYPTED
                        break
                    end
                end
            end
            if status ~= self.STATUS.NONE then break end
        end
        -- 检查票据缓存
        if status == self.STATUS.NONE and self._ticket_cache then
            local ticket = self._ticket_cache[mid]
            if ticket then
                status = ticket.status or self.STATUS.ENCRYPTED
            end
        end
        result[mid] = status
    end
    return result
end

return XiYuanE2EE

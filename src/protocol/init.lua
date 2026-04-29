---
--- 汐源邮箱协议服务层
--- Phase 2: 协议服务层入口
---

local xiyuan_protocol = {
    version = "2.0.0",
}

-- ============================================
-- 子模块
-- ============================================

--- IMAP 模块
function xiyuan_protocol.imap()
    return require("protocol.xiyuan_imap")
end

--- SMTP 模块
function xiyuan_protocol.smtp()
    return require("protocol.xiyuan_smtp")
end

--- POP3 模块
function xiyuan_protocol.pop3()
    return require("protocol.xiyuan_pop3")
end

--- OAuth 模块
function xiyuan_protocol.oauth()
    return require("protocol.xiyuan_oauth")
end

-- ============================================
-- 快捷访问
-- ============================================

xiyuan_protocol.IMAP = nil
xiyuan_protocol.SMTP = nil
xiyuan_protocol.POP3 = nil
xiyuan_protocol.OAuth = nil

--- 延迟加载
setmetatable(xiyuan_protocol, {
    __index = function(t, k)
        if k == "IMAP" then
            rawset(t, k, require("protocol.xiyuan_imap"))
            return rawget(t, k)
        elseif k == "SMTP" then
            rawset(t, k, require("protocol.xiyuan_smtp"))
            return rawget(t, k)
        elseif k == "POP3" then
            rawset(t, k, require("protocol.xiyuan_pop3"))
            return rawget(t, k)
        elseif k == "OAuth" then
            rawset(t, k, require("protocol.xiyuan_oauth"))
            return rawget(t, k)
        end
        return nil
    end
})

return xiyuan_protocol

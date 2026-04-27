--[[
    Mailer Interface - 邮件发送接口
    Author: Microbiosis
    Version: 1.0.0
]]
local _M = {}
_M.__index = IMailer
_M.send = function(_, _)
    error("IMailer:send must be implemented")
end
_M.send_async = function(_, _, _)
    error("IMailer:send_async must be implemented")
end
_M.validate_address = function(_, _)
    error("IMailer:validate_address must be implemented")
end
_M.connect = function(_, _)
    error("IMailer:connect must be implemented")
end
_M.disconnect = function(_)
    error("IMailer:disconnect must be implemented")
end
_M.is_connected = function(_)
    return false
end
_M.set_timeout = function(_, _) end
_M.get_status = function(_)
    return {
        connected = false,
        server = nil,
        timestamp = os.time(),
    }
end
return _M

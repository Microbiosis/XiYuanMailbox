-- HTTP module for LuaSocket
local socket = require("socket")

local _M = {}

_M.request = function(url, options)
    -- Parse URL
    local protocol, host, port, path = url:match("^(https?)://([^:/]+):?(%d*)(/?.*)")
    if not protocol then
        return nil, "Invalid URL"
    end
    
    if protocol == "https" then
        return nil, "HTTPS requires LuaSec"
    end
    
    port = tonumber(port) or 80
    path = path or "/"

    local tcp = socket.tcp()
    local ok, err = tcp:connect(host, port)
    if not ok then
        return nil, err
    end

    local req = ("GET %s HTTP/1.0\r\nHost: %s\r\nConnection: close\r\n\r\n"):format(path, host)
    tcp:send(req)

    local response = {}
    while true do
        local data, err = tcp:receive("*l")
        if not data then
            if err == "closed" then
                break
            end
            tcp:close()
            return nil, err
        end
        table.insert(response, data)
    end
    tcp:close()

    return table.concat(response, "\n")
end

return _M

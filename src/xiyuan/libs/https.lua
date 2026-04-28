-- HTTPS module for LuaSocket
local socket = require("socket")
local ssl = require("ssl")

local _M = {}

_M.request = function(url, options)
    -- Parse URL
    local _, host, port, path = url:match("^(https?)://([^:/]+):?(%d*)(/?.*)")
    if not host then
        return nil, "Invalid URL"
    end
    
    port = tonumber(port) or 443
    path = path or "/"

    local tcp = socket.tcp()
    local ok, err = tcp:connect(host, port)
    if not ok then
        return nil, err
    end

    -- Wrap with SSL
    local params = {
        mode = "client",
        protocol = "tlsv1_2",
        certificate = options and options.certificate,
        key = options and options.key,
        cafile = options and options.cafile,
        verify = options and options.verify or "none",
    }

    tcp = ssl.create(params, tcp)
    ok, err = tcp:dohandshake()
    if not ok then
        tcp:close()
        return nil, err
    end

    local req = ("GET %s HTTP/1.0\r\nHost: %s\r\nConnection: close\r\n\r\n"):format(path, host)
    ok, err = tcp:send(req)
    if not ok then
        tcp:close()
        return nil, err
    end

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

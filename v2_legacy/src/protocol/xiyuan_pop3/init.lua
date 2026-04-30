---
--- POP3 协议模块
--- 汐源邮箱协议服务层 - POP3 协议入口
---

local xiyuan_pop3_client = require("protocol.xiyuan_pop3.client")

local xiyuan_pop3 = {
    -- 版本
    version = "2.0.0",

    -- 客户端类
    Client = xiyuan_pop3_client,

    -- 状态常量
    STATE = xiyuan_pop3_client.STATE,
}

--- 创建 POP3 客户端
function xiyuan_pop3.create_client(config)
    return xiyuan_pop3_client.new(config)
end

--- 快捷连接并登录
function xiyuan_pop3.quick_connect(config)
    local client = xiyuan_pop3_client.new(config)

    -- 连接
    local ok, err = client:connect()
    if not ok then
        return nil, err
    end

    -- 认证
    ok, err = client:auth(config.username, config.password)
    if not ok then
        client:disconnect()
        return nil, err
    end

    return client
end

--- 快捷下载邮件
function xiyuan_pop3.quick_download(config)
    local client, err = xiyuan_pop3.quick_connect(config)
    if not client then
        return nil, err
    end

    local ok, messages = client:retrieve_all()
    client:quit()

    if not ok then
        return nil, messages
    end

    return messages
end

--- 快捷同步 (使用 UIDL)
function xiyuan_pop3.quick_sync(config, seen_uids)
    local client, err = xiyuan_pop3.quick_connect(config)
    if not client then
        return nil, err
    end

    local ok, new_messages = client:sync_download(seen_uids)
    client:quit()

    if not ok then
        return nil, new_messages
    end

    return new_messages
end

return xiyuan_pop3

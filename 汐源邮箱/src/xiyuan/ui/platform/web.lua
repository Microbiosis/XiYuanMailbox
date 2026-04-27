--[[
    GUI Web Platform Implementation
    GUI Web平台实现

    Web interface adapter, reserved interfaces
    Web界面适配器，预留接口
]]
local _M = {}
--[[
    Web平台状态
]]
_M.state = {
    connected = false,
    session_id = nil,
}
--[[
    初始化Web平台
    @param config table 配置
    @return boolean 是否成功
]]
function _M.init(config)
    _M.state.config = config or {}
    return true
end
--[[
    连接Web服务
    @param url string 服务URL
    @return boolean 是否成功
]]
function _M.connect(url)
    _M.state.connected = true
    _M.state.url = url
    return true
end
--[[
    断开连接
]]
function _M.disconnect()
    _M.state.connected = false
    _M.state.session_id = nil
end
--[[
    发送消息到Web前端
    @param message table 消息
    @return boolean 是否成功
]]
function _M.send_message(_)
    if not _M.state.connected then
        return false, "Not connected"
    end
    -- 预留实现
    return true
end
--[[
    接收Web前端消息
    @return table|nil 消息
]]
function _M.receive_message()
    if not _M.state.connected then
        return nil
    end
    -- 预留实现
    return nil
end
--[[
    生成HTML
    @param app table 应用对象
    @return string HTML字符串
]]
function _M.generate_html(_)
    local html = [[
<!DOCTYPE html>
<html lang="zh-CN">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>汐源Lua邮箱</title>
    <style>
        * {
            margin: 0;
            padding: 0;
            box-sizing: border-box;
        }
        body {
            font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif;
            background: #1a1a2e;
            color: #eee;
            min-height: 100vh;
        }
        .app-container {
            display: flex;
            height: 100vh;
        }
        .sidebar {
            width: 240px;
            background: #16213e;
            padding: 20px;
        }
        .sidebar h1 {
            font-size: 18px;
            margin-bottom: 20px;
            color: #00d4ff;
        }
        .nav-item {
            padding: 12px 16px;
            margin: 4px 0;
            border-radius: 8px;
            cursor: pointer;
            transition: background 0.2s;
        }
        .nav-item:hover {
            background: #1f4068;
        }
        .nav-item.active {
            background: #0f4c75;
            color: #00d4ff;
        }
        .main-content {
            flex: 1;
            padding: 20px;
            overflow-y: auto;
        }
        .mail-list {
            background: #16213e;
            border-radius: 12px;
            padding: 16px;
        }
        .mail-item {
            padding: 12px;
            border-radius: 8px;
            margin: 8px 0;
            background: #1a1a2e;
            cursor: pointer;
            transition: transform 0.2s;
        }
        .mail-item:hover {
            transform: translateX(4px);
        }
        .mail-item.unread {
            border-left: 3px solid #00d4ff;
        }
        .mail-sender {
            font-weight: bold;
            color: #00d4ff;
        }
        .mail-subject {
            margin-top: 4px;
        }
        .mail-preview {
            color: #888;
            font-size: 13px;
            margin-top: 4px;
        }
        .mail-time {
            float: right;
            color: #666;
            font-size: 12px;
        }
    </style>
</head>
<body>
    <div class="app-container">
        <div class="sidebar">
            <h1>📧 汐源邮箱</h1>
            <div class="nav-item active">📥 收件箱</div>
            <div class="nav-item">📤 已发送</div>
            <div class="nav-item">📝 草稿箱</div>
            <div class="nav-item">⭐ 收藏</div>
            <div class="nav-item">🗑️ 垃圾箱</div>
            <div class="nav-item">⚙️ 设置</div>
        </div>
        <div class="main-content">
            <div class="mail-list">
                <div class="mail-item unread">
                    <span class="mail-sender">系统通知</span>
                    <span class="mail-time">刚刚</span>
                    <div class="mail-subject">欢迎使用汐源Lua邮箱</div>
                    <div class="mail-preview">感谢您选择汐源Lua邮箱，这是一个轻量级的Lua邮件解决方案...</div>
                </div>
            </div>
        </div>
    </div>
    <script>
        // WebSocket连接预留
        const ws = null; // 预留WebSocket连接

        // API call implementation / API调用实现
        async function apiCall(method, endpoint, data) {
            const apiBase = window.location.origin + '/api';
            const options = {
                method: method,
                headers: {
                    'Content-Type': 'application/json',
                }
            };
            if (data && ['POST', 'PUT', 'PATCH'].includes(method)) {
                options.body = JSON.stringify(data);
            }
            try {
                const response = await fetch(apiBase + endpoint, options);
                if (!response.ok) {
                    throw new Error('API call failed: ' + response.status);
                }
                return await response.json();
            } catch (error) {
                console.error('API call error:', error);
                return { error: error.message };
            }
        }
    </script>
</body>
</html>
]]
    return html
end
--[[
    生成JSON状态
    @param app table 应用对象
    @return string JSON字符串
]]
function _M.generate_state(app)
    local state = {
        current_screen = app and app.current_screen or "inbox",
        accounts = {},
        selected_mail = nil,
        mails = {},
    }
    return state
end
--[[
    导出API接口列表
]]
_M.api = {
    get_state = "GET /api/state",
    get_mails = "GET /api/mails",
    send_mail = "POST /api/mail/send",
    delete_mail = "DELETE /api/mail/:id",
    get_account = "GET /api/account",
    update_account = "PUT /api/account",
}
return _M

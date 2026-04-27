--[[
    Dashboard Web UI & HTML Generator
    仪表盘Web界面与HTML生成器
    Part of dashboard.lua split
]]
-- ============================================================================
-- HTML Template Parts / HTML模板部件
-- ============================================================================
--[[
    CSS Styles Template / CSS样式模板
]]
local HTML_CSS = [[
    <style>
        /* Reset and base styles / 重置和基础样式 */
        * { margin: 0; padding: 0; box-sizing: border-box; }

        /* Main body / 主体样式 */
        body {
            font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif;
            background: #0f1419;
            color: #e7e9ea;
            min-height: 100vh;
        }

        /* Header section / 头部区域 */
        .header {
            background: #1a1f26;
            padding: 20px 40px;
            border-bottom: 1px solid #2f3336;
            display: flex;
            justify-content: space-between;
            align-items: center;
        }
        .header h1 { font-size: 24px; color: #fff; }
        .header .status { display: flex; align-items: center; gap: 8px; }

        /* Status indicators / 状态指示器 */
        .status-dot { width: 10px; height: 10px; border-radius: 50%; background: #00ba7c; }
        .status-dot.warning { background: #ffad1f; }
        .status-dot.error { background: #f4212e; }

        /* Main container / 主容器 */
        .container { max-width: 1400px; margin: 0 auto; padding: 20px 40px; }

        /* Statistics grid / 统计卡片网格 */
        .stats-grid {
            display: grid;
            grid-template-columns: repeat(auto-fit, minmax(200px, 1fr));
            gap: 16px;
            margin-bottom: 24px;
        }

        /* Individual stat card / 单个统计卡片 */
        .stat-card { background: #1a1f26; border-radius: 12px; padding: 20px; }
        .stat-card h3 { font-size: 12px; color: #71767b; text-transform: uppercase; margin-bottom: 8px; }
        .stat-card .value { font-size: 32px; font-weight: bold; color: #fff; }
        .stat-card .sub { font-size: 12px; color: #71767b; margin-top: 4px; }

        /* Section containers / 区块容器 */
        .section { background: #1a1f26; border-radius: 12px; margin-bottom: 20px; overflow: hidden; }
        .section-header {
            padding: 16px 20px;
            border-bottom: 1px solid #2f3336;
            display: flex;
            justify-content: space-between;
            align-items: center;
        }
        .section-header h2 { font-size: 16px; color: #fff; }
        .section-content { padding: 20px; }

        /* Module grid layout / 模块网格布局 */
        .module-grid {
            display: grid;
            grid-template-columns: repeat(auto-fill, minmax(300px, 1fr));
            gap: 16px;
        }

        /* Individual module card / 单个模块卡片 */
        .module-card {
            background: #252b33;
            border-radius: 8px;
            padding: 16px;
            border: 1px solid #2f3336;
        }
        .module-card h3 {
            font-size: 14px;
            color: #fff;
            margin-bottom: 8px;
            display: flex;
            align-items: center;
            gap: 8px;
        }

        /* Status badges / 状态徽章 */
        .module-card .badge {
            font-size: 10px;
            padding: 2px 6px;
            border-radius: 4px;
            background: #00ba7c;
            color: #fff;
        }
        .module-card .badge.warning { background: #ffad1f; }
        .module-card .badge.error { background: #f4212e; }
        .module-card .info { font-size: 12px; color: #71767b; }

        /* Refresh button / 刷新按钮 */
        .refresh-btn {
            background: #1d9bf0;
            color: #fff;
            border: none;
            padding: 8px 16px;
            border-radius: 20px;
            cursor: pointer;
            font-size: 12px;
        }
        .refresh-btn:hover { background: #1a8cd8; }

        /* API section / API区域 */
        .api-section { margin-top: 20px; }

        /* API endpoint item / API端点项 */
        .api-endpoint {
            background: #252b33;
            padding: 12px 16px;
            border-radius: 8px;
            margin-bottom: 8px;
            display: flex;
            align-items: center;
            gap: 12px;
        }

        /* HTTP method badges / HTTP方法徽章 */
        .method {
            font-size: 10px;
            font-weight: bold;
            padding: 4px 8px;
            border-radius: 4px;
            background: #00ba7c;
            color: #fff;
        }
        .method.post { background: #1d9bf0; }
        .method.put { background: #ffad1f; color: #000; }
        .method.delete { background: #f4212e; }

        /* Endpoint details / 端点详情 */
        .endpoint-path { font-family: monospace; color: #e7e9ea; font-size: 13px; }
        .endpoint-desc { color: #71767b; font-size: 12px; margin-left: auto; }

        /* Footer / 页脚 */
        .footer { text-align: center; padding: 20px; color: #71767b; font-size: 12px; }

        /* Loading animation / 加载动画 */
        @keyframes pulse { 0%, 100% { opacity: 1; } 50% { opacity: 0.5; } }
        .loading { animation: pulse 1.5s infinite; }
    </style>
]]
--[[
    Header HTML Template / 头部HTML模板
]]
local HTML_HEADER = [[
    <div class="header">
        <h1>Xiyuan Email Monitor</h1>
        <div class="status">
            <div class="status-dot" id="statusDot"></div>
            <span id="statusText">Loading...</span>
        </div>
    </div>
]]
--[[
    Stats Cards HTML Template / 统计卡片HTML模板
]]
local HTML_STATS_CARDS = [[
        <div class="stats-grid">
            <div class="stat-card">
                <h3>Total Requests</h3>
                <div class="value" id="totalRequests">-</div>
                <div class="sub">All time</div>
            </div>
            <div class="stat-card">
                <h3>Success Rate</h3>
                <div class="value" id="successRate">-</div>
                <div class="sub">Requests</div>
            </div>
            <div class="stat-card">
                <h3>Avg Response</h3>
                <div class="value" id="avgResponse">-</div>
                <div class="sub">Milliseconds</div>
            </div>
            <div class="stat-card">
                <h3>Uptime</h3>
                <div class="value" id="uptime">-</div>
                <div class="sub" id="uptimeSub">-</div>
            </div>
        </div>
]]
--[[
    Modules Section HTML Template / 模块区域HTML模板
]]
local HTML_MODULES_SECTION = [[
        <div class="section">
            <div class="section-header">
                <h2>Modules Status</h2>
                <button class="refresh-btn" onclick="refreshData()">Refresh</button>
            </div>
            <div class="section-content">
                <div class="module-grid" id="moduleGrid">
                    <div class="module-card loading">Loading modules...</div>
                </div>
            </div>
        </div>
]]
--[[
    API Endpoints Section HTML Template / API端点区域HTML模板
]]
local HTML_API_SECTION = [[
        <div class="section">
            <div class="section-header">
                <h2>API Endpoints</h2>
            </div>
            <div class="section-content api-section">
                <div class="api-endpoint">
                    <span class="method">GET</span>
                    <span class="endpoint-path">/health</span>
                    <span class="endpoint-desc">Health check</span>
                </div>
                <div class="api-endpoint">
                    <span class="method">GET</span>
                    <span class="endpoint-path">/api/v1/dashboard</span>
                    <span class="endpoint-desc">Full dashboard data</span>
                </div>
                <div class="api-endpoint">
                    <span class="method">GET</span>
                    <span class="endpoint-path">/api/v1/summary</span>
                    <span class="endpoint-desc">Summary statistics</span>
                </div>
                <div class="api-endpoint">
                    <span class="method">GET</span>
                    <span class="endpoint-path">/api/v1/modules</span>
                    <span class="endpoint-desc">List all modules</span>
                </div>
                <div class="api-endpoint">
                    <span class="method">GET</span>
                    <span class="endpoint-path">/api/v1/modules/:name</span>
                    <span class="endpoint-desc">Get module details</span>
                </div>
                <div class="api-endpoint">
                    <span class="method">GET</span>
                    <span class="endpoint-path">/api/v1/stats</span>
                    <span class="endpoint-desc">Request statistics</span>
                </div>
            </div>
        </div>
]]
--[[
    JavaScript Template / JavaScript模板
]]
local HTML_SCRIPT = [[
    <script>
        const API_BASE = '/api/v1';

        async function refreshData() {
            try {
                const [summaryRes, modulesRes, statsRes] = await Promise.all([
                    fetch(API_BASE + '/summary'),
                    fetch(API_BASE + '/dashboard'),
                    fetch(API_BASE + '/stats')
                ]);

                const summary = await summaryRes.json();
                const modules = await modulesRes.json();
                const stats = await statsRes.json();

                // Update stats
                document.getElementById('totalRequests').textContent = stats.total_requests || 0;
                const successRate = stats.total_requests > 0
                    ? ((stats.successful_requests / stats.total_requests) * 100).toFixed(1)
                    : 100;
                document.getElementById('successRate').textContent = successRate + '%';
                const avgResponseTime = stats.average_response_time || 0;
                document.getElementById('avgResponse').textContent = avgResponseTime.toFixed(2) + 'ms';

                // Format uptime
                const uptime = summary.uptime || 0;
                const hours = Math.floor(uptime / 3600);
                const minutes = Math.floor((uptime % 3600) / 60);
                document.getElementById('uptime').textContent = hours + 'h ' + minutes + 'm';
                const startTime = new Date(summary.timestamp * 1000 - uptime * 1000);
                document.getElementById('uptimeSub').textContent = 'Started ' + startTime.toLocaleString();

                // Update status
                const dot = document.getElementById('statusDot');
                const text = document.getElementById('statusText');
                if (summary.summary && summary.summary.error_modules > 0) {
                    dot.className = 'status-dot error';
                    text.textContent = 'Degraded';
                } else {
                    dot.className = 'status-dot';
                    text.textContent = 'Healthy';
                }

                // Update modules
                const grid = document.getElementById('moduleGrid');
                if (modules.modules && modules.modules.length > 0) {
                    grid.innerHTML = modules.modules.map(m => {
                        const badgeClass = m.status === 'ok' ? '' : (m.status === 'error' ? 'error' : 'warning');
                        return '<div class="module-card">' +
                            '<h3>' + m.name + ' <span class="badge ' + badgeClass + '">' + m.status + '</span></h3>' +
                            '<div class="info">Category: ' + (m.category || 'General') + '</div>' +
                            '</div>';
                    }).join('');
                } else {
                    grid.innerHTML = '<div class="module-card">No modules registered</div>';
                }
            } catch (err) {
                console.error('Failed to refresh:', err);
            }
        }

        // Auto refresh every 10 seconds
        refreshData();
        setInterval(refreshData, 10000);
    </script>
]]
-- ============================================================================
-- HTML Rendering Functions / HTML渲染函数
-- ============================================================================
--[[
    Render HTML Head Section
    渲染HTML头部区域
    @return string HTML string / HTML字符串
]]
local function render_html_head()
    return string.format([[
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Xiyuan Email - Monitoring Dashboard</title>
    %s
]], HTML_CSS)
end
--[[
    Render HTML Body Content
    渲染HTML主体内容
    @return string HTML string / HTML字符串
]]
local function render_html_body()
    return string.format([[
    <div class="container">
%s
%s
%s
%s
    </div>

    <div class="footer">
        Xiyuan Email System | Monitoring Dashboard
    </div>

%s
]], HTML_STATS_CARDS, HTML_MODULES_SECTION, HTML_API_SECTION, HTML_SCRIPT)
end
--[[
    Get dashboard HTML (Main entry point)
    获取仪表盘HTML（主入口）
    @return string HTML content / HTML内容
]]
local function get_html()
    return table.concat({
        "<!DOCTYPE html>",
        "<html lang=\"zh-CN\">",
        "<head>",
        render_html_head(),
        "</head>",
        "<body>",
        HTML_HEADER,
        render_html_body(),
        "</body>",
        "</html>"
    })
end
-- ============================================================================
-- JSON Rendering Function / JSON渲染函数
-- ============================================================================
--[[
    Render data as JSON
    将数据渲染为JSON
    @param data table Data to render / 要渲染的数据
    @return string JSON string / JSON字符串
]]
local function render_json(data)
    local function escape_json(str)
        if type(str) ~= "string" then
            if type(str) == "boolean" then
                return str and "true" or "false"
            elseif type(str) == "number" then
                return tostring(str)
            elseif str == nil then
                return "null"
            else
                return tostring(str)
            end
        end
        str = str:gsub("\\", "\\\\")
        str = str:gsub('"', '\\"')
        str = str:gsub("\n", "\\n")
        str = str:gsub("\r", "\\r")
        str = str:gsub("\t", "\\t")
        return '"' .. str .. '"'
    end

    local function json_encode(obj, indent)
        indent = indent or 0
        local indent_str = string.rep("  ", indent)
        local next_indent = string.rep("  ", indent + 1)

        if type(obj) ~= "table" then
            return escape_json(obj)
        end

        -- Check if it's an array / 检查是否是数组
        local is_array = #obj > 0
        if is_array then
            local parts = {}
            for _, v in ipairs(obj) do
                table.insert(parts, next_indent .. json_encode(v, indent + 1))
            end
            return "[\n" .. table.concat(parts, ",\n") .. "\n" .. indent_str .. "]"
        else
            local parts = {}
            for k, v in pairs(obj) do
                if type(k) == "string" then
                    table.insert(parts, next_indent .. '"' .. k .. '": ' .. json_encode(v, indent + 1))
                end
            end
            table.sort(parts)
            return "{\n" .. table.concat(parts, ",\n") .. "\n" .. indent_str .. "}"
        end
    end

    return json_encode(data)
end
-- ============================================================================
-- Export functions
-- 导出函数
-- ============================================================================
return {
    get_html = get_html,
    render_json = render_json,
    render_html_head = render_html_head,
    render_html_body = render_html_body
}

--========================================
-- web 命令
-- 启动汐源邮箱 Web 界面
--========================================

local _M = {}

-- 引入公共工具模块
local platform = require("utils.platform")

--========================================
-- 模块常量
--========================================

local DEFAULT_PORT = 8080
local DEFAULT_HOST = "127.0.0.1"
local MIN_PORT = 1
local MAX_PORT = 65535

--========================================
-- 私有函数
--========================================

--- 显示 Web 界面帮助信息
local function show_web_help()
    print("启动 Web 界面 / Start Web UI")
    print("")
    print("用法 / Usage:")
    print("  xiyuan web [options]")
    print("")
    print("选项 / Options:")
    print("  --port <n>     端口号 (默认: " .. DEFAULT_PORT .. ")")
    print("  --host <ip>    绑定地址 (默认: " .. DEFAULT_HOST .. ")")
    print("  --open         自动打开浏览器")
    print("")
    print("示例 / Examples:")
    print("  xiyuan web")
    print("  xiyuan web --port 3000 --open")
end

--- 验证端口号
--- @param port number 端口号
--- @return boolean 是否有效
local function validate_port(port)
    return port >= MIN_PORT and port <= MAX_PORT
end

--- 验证主机地址格式（简单的安全检查）
--- @param host string 主机地址
--- @return boolean 是否有效
local function validate_host(host)
    if not host or host == "" then return false end
    -- 允许 localhost 或 IP 地址
    if host == "localhost" or host:match("^%d+%.%d+%.%d+%.%d+$") then
        return true
    end
    -- 允许 IPv6
    if host:match("^%[[%d:a-fA-F]+%]$") then
        return true
    end
    return false
end

--- 尝试启动 HTTP 服务器
--- @param port number 端口号
--- @param host string 主机地址
--- @param root string 根目录
--- @return boolean 是否启动成功
local function try_start_http(port, host, root)
    -- 方法1: 尝试使用内置 HTTP 服务器模块
    local ok, _http = pcall(require, "xiyuan.lib._http")
    if ok and _http and _http.start then
        local start_ok = pcall(_http.start, {
            port = port,
            host = host,
            root = root .. "/web"
        })
        if start_ok then return true end
    end

    -- 方法2: 尝试使用 socket
    local socket_ok, socket = pcall(require, "socket")
    if socket_ok then
        local server = socket.bind(host, port)
        if server then
            server:close()
            return true
        end
    end

    return false
end

--- 解析命令行选项
--- @param args table 命令参数
--- @return table 选项表
local function parse_options(args)
    local opts = {
        port = DEFAULT_PORT,
        host = DEFAULT_HOST,
        open = false
    }

    local i = 1
    while i <= #args do
        local arg = args[i]
        if arg == "--help" or arg == "-h" then
            opts.help = true
        elseif arg == "--port" and args[i + 1] then
            opts.port = tonumber(args[i + 1]) or DEFAULT_PORT
            i = i + 1
        elseif arg == "--host" and args[i + 1] then
            opts.host = args[i + 1]
            i = i + 1
        elseif arg == "--open" then
            opts.open = true
        end
        i = i + 1
    end

    return opts
end

--========================================
-- 公共函数
--========================================

--- 运行 Web 界面命令
--- @param project_root string 项目根目录
--- @param args table 命令参数
function _M.run(project_root, args)
    local opts = parse_options(args)

    if opts.help then
        show_web_help()
        return
    end

    -- 验证端口
    if not validate_port(opts.port) then
        print("[!] 错误: 端口号无效 (" .. MIN_PORT .. "-" .. MAX_PORT .. ")")
        os.exit(1)
    end

    -- 验证主机地址
    if not validate_host(opts.host) then
        print("[!] 错误: 主机地址无效")
        os.exit(1)
    end

    local url = "_http://" .. opts.host .. ":" .. opts.port

    print("[*] 启动 Web 界面...")
    print("")
    print("    地址: " .. url)
    print("")
    print("    按 Ctrl+C 停止服务")
    print("")

    -- 尝试启动 HTTP 服务器
    local http_started = try_start_http(opts.port, opts.host, project_root)

    -- 自动打开浏览器
    if opts.open then
        print("")
        print("[*] 正在打开浏览器...")
        if platform.open_url(url) then
            print("[+] 浏览器已打开")
        else
            print("[!] 无法自动打开浏览器，请手动访问: " .. url)
        end
    end

    -- 功能状态提示
    if not http_started then
        print("")
        print("[*] Web 服务功能开发中...")
        print("    完整功能需要部署到 Web 服务器")
    else
        print("")
        print("[*] Web 服务运行中...")
        print("    访问 " .. url .. " 使用 Web 界面")
    end
end

return _M

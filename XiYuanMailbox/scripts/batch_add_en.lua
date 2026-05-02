#!/usr/bin/env lua
--[[
    batch_add_en.lua - 批量为所有函数添加 @en 翻译

    自动扫描所有函数，为缺少 @en 的函数添加英文翻译。
]]

-- 完整翻译模板
local TRANS = {
    -- 生命周期
    new = {"创建实例", "Create new instance"},
    initialize = {"初始化", "Initialize"},
    cleanup = {"清理", "Cleanup"},
    destroy = {"销毁", "Destroy"},
    reset = {"重置", "Reset"},
    configure = {"配置", "Configure"},
    setup = {"设置", "Setup"},
    init = {"初始化", "Initialize"},

    -- 文件/资源
    open = {"打开", "Open"},
    close = {"关闭", "Close"},
    read = {"读取", "Read"},
    write = {"写入", "Write"},
    create = {"创建", "Create"},
    delete = {"删除", "Delete"},
    remove = {"移除", "Remove"},
    exists = {"是否存在", "Check if exists"},
    get = {"获取", "Get"},
    set = {"设置", "Set"},
    add = {"添加", "Add"},
    update = {"更新", "Update"},
    save = {"保存", "Save"},
    load = {"加载", "Load"},

    -- 检查
    is = {"是否为", "Check if is"},
    has = {"是否包含", "Has"},
    check = {"检查", "Check"},
    validate = {"验证", "Validate"},
    verify = {"验证", "Verify"},

    -- 比较
    compare = {"比较", "Compare"},
    equals = {"判断相等", "Check equality"},
    match = {"匹配", "Match"},

    -- 编码
    encode = {"编码", "Encode"},
    decode = {"解码", "Decode"},
    encrypt = {"加密", "Encrypt"},
    decrypt = {"解密", "Decrypt"},
    serialize = {"序列化", "Serialize"},
    deserialize = {"反序列化", "Deserialize"},

    -- 路径操作
    join = {"连接路径", "Join path"},
    normalize = {"规范化路径", "Normalize path"},
    resolve = {"解析路径", "Resolve path"},
    expand = {"展开路径", "Expand path"},
    dirname = {"获取目录名", "Get directory name"},
    basename = {"获取基名", "Get basename"},
    extname = {"获取扩展名", "Get extension name"},

    -- 字符串
    trim = {"去除空白", "Trim whitespace"},
    split = {"分割", "Split"},
    join = {"连接", "Join"},
    format = {"格式化", "Format"},
    parse = {"解析", "Parse"},

    -- 通用操作
    execute = {"执行", "Execute"},
    run = {"运行", "Run"},
    call = {"调用", "Call"},
    apply = {"应用", "Apply"},

    -- 状态
    enable = {"启用", "Enable"},
    disable = {"禁用", "Disable"},
    start = {"启动", "Start"},
    stop = {"停止", "Stop"},
    pause = {"暂停", "Pause"},
    resume = {"恢复", "Resume"},
    cancel = {"取消", "Cancel"},

    -- 日志
    debug = {"调试日志", "Log debug"},
    info = {"信息日志", "Log info"},
    warn = {"警告日志", "Log warning"},
    error = {"错误日志", "Log error"},
    log = {"写入日志", "Log message"},

    -- 错误
    from = {"从错误创建", "Create from error"},
    with_context = {"添加上下文", "Add context"},
    add_trace = {"添加堆栈", "Add trace"},
    get_code = {"获取错误码", "Get error code"},
    get_type = {"获取错误类型", "Get error type"},
    get_description = {"获取描述", "Get description"},
    get_context = {"获取上下文", "Get context"},
    get_cause = {"获取原因", "Get cause"},
    to_string = {"转为字符串", "Convert to string"},
    safe_call = {"安全调用", "Safe call"},

    -- 事件
    on = {"注册监听", "Register listener"},
    off = {"移除监听", "Remove listener"},
    emit = {"触发事件", "Emit event"},
    on_any = {"监听所有", "Listen to any"},
    emit_async = {"异步触发", "Emit async"},
    process_queue = {"处理队列", "Process queue"},
    has_handler = {"是否有处理器", "Has handler"},
    count_handlers = {"统计处理器", "Count handlers"},

    -- 操作系统
    get_os = {"获取操作系统", "Get OS"},
    is_windows = {"是否为 Windows", "Is Windows"},
    is_macos = {"是否为 macOS", "Is macOS"},
    is_linux = {"是否为 Linux", "Is Linux"},
    is_unix = {"是否为 Unix", "Is Unix"},
    to_forward_slash = {"转为正斜杠", "Convert to forward slash"},
    to_back_slash = {"转为反斜杠", "Convert to back slash"},
    expand_user = {"展开用户目录", "Expand user directory"},
    expand_env = {"展开环境变量", "Expand environment variable"},
    depth = {"获取路径深度", "Get path depth"},
    root = {"获取根路径", "Get root path"},
    child = {"获取子路径", "Get child path"},
    is_dir = {"是否为目录", "Is directory"},
    files = {"遍历文件", "Iterate files"},
    dirs = {"遍历目录", "Iterate directories"},
    files_by_ext = {"按扩展名过滤", "Filter by extension"},
    home = {"获取主目录", "Get home directory"},
    config_dir = {"获取配置目录", "Get config directory"},
    data_dir = {"获取数据目录", "Get data directory"},
    cache_dir = {"获取缓存目录", "Get cache directory"},
    temp_dir = {"获取临时目录", "Get temp directory"},
    app_dir = {"获取应用目录", "Get app directory"},
    app_config_dir = {"获取应用配置目录", "Get app config directory"},
    app_cache_dir = {"获取应用缓存目录", "Get app cache directory"},
    temp_file = {"创建临时文件", "Create temp file"},
    make_temp_dir = {"创建临时目录", "Create temp directory"},
    cwd = {"获取当前目录", "Get current working directory"},
    chdir = {"切换目录", "Change directory"},
    same = {"是否相同路径", "Check if same path"},
    inside = {"是否在目录内", "Check if inside path"},

    -- 字符串操作
    is_not_empty = {"是否不为空", "Check if not empty"},
    is_blank = {"是否为空白", "Check if blank"},
    is_not_blank = {"是否不为空白", "Check if not blank"},
    ltrim = {"去除左侧空白", "Trim left"},
    rtrim = {"去除右侧空白", "Trim right"},
    remove_whitespace = {"移除所有空白", "Remove whitespace"},
    collapse_whitespace = {"合并空白", "Collapse whitespace"},
    camel_case = {"转为驼峰", "Convert to camelCase"},
    snake_case = {"转为蛇形", "Convert to snake_case"},
    kebab_case = {"转为短横线", "Convert to kebab-case"},
    repeat_str = {"重复字符串", "Repeat string"},
    reverse = {"反转字符串", "Reverse string"},
    substr = {"截取子串", "Get substring"},
    left = {"获取左侧子串", "Get left substring"},
    right = {"获取右侧子串", "Get right substring"},
    truncate = {"截断字符串", "Truncate string"},
    pad_left = {"左侧填充", "Pad left"},
    pad_right = {"右侧填充", "Pad right"},
    contains = {"是否包含", "Check if contains"},
    starts_with = {"是否开头", "Check if starts with"},
    ends_with = {"是否结尾", "Check if ends with"},
    index_of = {"查找索引", "Find index"},
    last_index_of = {"最后索引", "Find last index"},
    replace = {"替换", "Replace"},
    replace_all = {"全部替换", "Replace all"},
    template = {"模板替换", "Template replace"},
    interpolate = {"字符串插值", "Interpolate string"},
    char_count = {"字符数量", "Character count"},
    count = {"统计数量", "Count"},
    char_type = {"字符类型", "Character type"},
    escape_pattern = {"转义正则", "Escape pattern"},
    escape_lua = {"转义 Lua", "Escape Lua"},
    is_valid_email = {"验证邮箱", "Validate email"},
    random = {"随机字符串", "Random string"},

    -- 工具
    path_normalize = {"规范化路径", "Normalize path"},
    path_dirname = {"获取路径目录", "Get path directory"},
    path_basename = {"获取路径基名", "Get path basename"},
    path_extname = {"获取路径扩展名", "Get path extension"},
    path_join = {"连接路径", "Join path"},
    path_is_absolute = {"是否绝对路径", "Is absolute path"},
    path_expand = {"展开路径", "Expand path"},
    str_trim = {"去除空白", "Trim string"},
    str_split = {"分割字符串", "Split string"},
    str_starts_with = {"是否开头", "Starts with"},
    str_ends_with = {"是否结尾", "Ends with"},

    -- 通用
    _ensure_directories = {"确保目录存在", "Ensure directories exist"},
    _load_manifest = {"加载清单", "Load manifest"},
    _check_dependencies = {"检查依赖", "Check dependencies"},
    _check_version = {"检查版本", "Check version"},
    _get_allowed_modules = {"获取允许模块", "Get allowed modules"},
    _create_plugin_api = {"创建插件 API", "Create plugin API"},
    _create_sandbox_env = {"创建沙箱环境", "Create sandbox environment"},
    _create_config_api = {"创建配置 API", "Create config API"},
    _create_events_api = {"创建事件 API", "Create events API"},
    _create_http_api = {"创建 HTTP API", "Create HTTP API"},
    _http_request = {"HTTP 请求", "HTTP request"},
    _safe_require = {"安全加载", "Safe require"},
    _log = {"日志", "Log"},
    _generate_description = {"生成描述", "Generate description"},
    _format_message = {"格式化消息", "Format message"},
    _rotate_file = {"轮转文件", "Rotate file"},
    _get_short_timestamp = {"获取短时间戳", "Get short timestamp"},
    _get_timestamp = {"获取时间戳", "Get timestamp"},
}

local function add_en_to_file(filepath)
    local file = io.open(filepath)
    if not file then return 0 end
    local lines = {}
    for line in file:lines() do table.insert(lines, line) end
    file:close()
    
    local modified = 0
    
    for i, line in ipairs(lines) do
        -- 跳过已有 @en 的行
        if line:match('@en') then
            -- skip
        elseif line:match('^%s*---') then
            -- 函数描述行
            local cn = line:match('^%s*---%s*(.+)')
            if cn and not cn:match('@en') then
                -- 提取函数名（查找后续行的 function）
                local func_name = nil
                for j = i + 1, math.min(i + 5, #lines) do
                    func_name = lines[j]:match('function [%w_]+:([%w_]+)')
                    if not func_name then
                        func_name = lines[j]:match('function [%w_]+%.([%w_]+)')
                    end
                    if not func_name then
                        func_name = lines[j]:match('local function ([%w_]+)')
                    end
                    if func_name then break end
                end
                
                if func_name and TRANS[func_name] then
                    lines[i] = line .. ' @en ' .. TRANS[func_name][2]
                    modified = modified + 1
                end
            end
        end
    end
    
    if modified > 0 then
        local f = io.open(filepath, 'w')
        for _, l in ipairs(lines) do f:write(l, '\n') end
        f:close()
    end
    
    return modified
end

-- 处理所有目录
local dirs = {
    'src/xiyan/core', 'src/xiyan/protocol', 'src/xiyan/service',
    'src/xiyan/ui', 'src/xiyan/storage', 'src/xiyan/platform',
    'src/xiyan/i18n', 'src/xiyan/crypto', 'src/xiyan/tools',
    'src/xiyan/cache', 'src/xiyan/io', 'src/xiyan/market',
    'src/xiyan/offline', 'src/xiyan/optimize', 'src/xiyan/org',
    'src/xiyan/qa', 'src/xiyan/search', 'src/xiyan/spell',
    'src/xiyan/template', 'src/xiyan/test', 'src/xiyan/plugin'
}

local total = 0
local files = 0

for _, dir in ipairs(dirs) do
    local handle = io.popen('ls ' .. dir .. '/*.lua 2>/dev/null')
    if handle then
        for filepath in handle:lines() do
            local name = filepath:match('([^/]+)%.lua$')
            if name and name ~= 'index.lua' and not name:match('_test%.lua$') then
                local count = add_en_to_file(filepath)
                if count > 0 then
                    total = total + count
                    files = files + 1
                end
            end
        end
        handle:close()
    end
end

print(string.format('处理完成: %d 个文件, %d 个翻译', files, total))
LUAEOF
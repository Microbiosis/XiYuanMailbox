--[[
    common_translations.lua - 通用函数翻译模板

    包含常用函数的英中双语翻译，用于批量补全注释。
]]

return {
    -- ============================================
    -- 生命周期
    -- ============================================
    initialize = {"初始化", "Initialize"},
    cleanup = {"清理", "Cleanup"},
    destroy = {"销毁", "Destroy"},
    reset = {"重置", "Reset"},
    configure = {"配置", "Configure"},
    setup = {"设置", "Setup"},
    teardown = {"拆卸", "Teardown"},

    -- ============================================
    -- 文件/资源操作
    -- ============================================
    open = {"打开", "Open"},
    close = {"关闭", "Close"},
    read = {"读取", "Read"},
    write = {"写入", "Write"},
    seek = {"跳转", "Seek"},
    flush = {"刷新", "Flush"},
    lock = {"锁定", "Lock"},
    unlock = {"解锁", "Unlock"},

    -- ============================================
    -- 数据操作
    -- ============================================
    create = {"创建", "Create"},
    get = {"获取", "Get"},
    set = {"设置", "Set"},
    add = {"添加", "Add"},
    remove = {"移除", "Remove"},
    update = {"更新", "Update"},
    delete = {"删除", "Delete"},
    load = {"加载", "Load"},
    save = {"保存", "Save"},
    put = {"写入", "Put"},
    store = {"存储", "Store"},
    retrieve = {"检索", "Retrieve"},
    exists = {"检查是否存在", "Check if exists"},

    -- ============================================
    -- 查询
    -- ============================================
    query = {"查询", "Query"},
    find = {"查找", "Find"},
    find_all = {"查找全部", "Find all"},
    count_all = {"统计全部", "Count all"},
    list = {"列出", "List"},
    keys = {"获取所有键", "Get all keys"},
    values = {"获取所有值", "Get all values"},

    -- ============================================
    -- 业务流程
    -- ============================================
    execute = {"执行", "Execute"},
    run = {"运行", "Run"},
    start = {"启动", "Start"},
    stop = {"停止", "Stop"},
    pause = {"暂停", "Pause"},
    resume = {"恢复", "Resume"},
    cancel = {"取消", "Cancel"},
    abort = {"中止", "Abort"},
    commit = {"提交", "Commit"},
    rollback = {"回滚", "Rollback"},

    -- ============================================
    -- 编码/加密
    -- ============================================
    encode = {"编码", "Encode"},
    decode = {"解码", "Decode"},
    encrypt = {"加密", "Encrypt"},
    decrypt = {"解密", "Decrypt"},
    hash = {"哈希", "Hash"},
    sign = {"签名", "Sign"},
    verify = {"验证", "Verify"},

    -- ============================================
    -- 网络
    -- ============================================
    connect = {"连接", "Connect"},
    disconnect = {"断开连接", "Disconnect"},
    send = {"发送", "Send"},
    receive = {"接收", "Receive"},
    request = {"发送请求", "Send request"},
    response = {"响应", "Response"},
    upload = {"上传", "Upload"},
    download = {"下载", "Download"},
    fetch = {"获取", "Fetch"},
    push = {"推送", "Push"},
    pull = {"拉取", "Pull"},

    -- ============================================
    -- 状态检查
    -- ============================================
    is_empty = {"是否为空", "Check if empty"},
    is_valid = {"是否有效", "Check if valid"},
    is_enabled = {"是否启用", "Check if enabled"},
    is_disabled = {"是否禁用", "Check if disabled"},
    has = {"是否包含", "Check if has"},
    check = {"检查", "Check"},

    -- ============================================
    -- UI 交互
    -- ============================================
    show = {"显示", "Show"},
    hide = {"隐藏", "Hide"},
    display = {"展示", "Display"},
    dismiss = {"关闭", "Dismiss"},
    render = {"渲染", "Render"},
    refresh = {"刷新", "Refresh"},
    redraw = {"重绘", "Redraw"},
    focus = {"聚焦", "Focus"},
    blur = {"失焦", "Blur"},
    select = {"选择", "Select"},
    deselect = {"取消选择", "Deselect"},
    toggle = {"切换", "Toggle"},
    highlight = {"高亮", "Highlight"},
    dim = {"变暗", "Dim"},

    -- ============================================
    -- 输入
    -- ============================================
    input = {"输入", "Input"},
    output = {"输出", "Output"},
    prompt = {"提示", "Prompt"},
    confirm = {"确认", "Confirm"},
    alert = {"警告", "Alert"},
    notify = {"通知", "Notify"},
    prompt_input = {"提示输入", "Prompt for input"},
    read_line = {"读取行", "Read line"},
    read_key = {"读取键", "Read key"},

    -- ============================================
    -- 转换
    -- ============================================
    parse = {"解析", "Parse"},
    format = {"格式化", "Format"},
    convert = {"转换", "Convert"},
    transform = {"转换", "Transform"},
    serialize = {"序列化", "Serialize"},
    deserialize = {"反序列化", "Deserialize"},
    stringify = {"转为字符串", "Stringify"},
    parse_json = {"解析 JSON", "Parse JSON"},
    to_json = {"转为 JSON", "Convert to JSON"},

    -- ============================================
    -- 比较
    -- ============================================
    compare = {"比较", "Compare"},
    equals = {"判断相等", "Check equality"},
    match = {"匹配", "Match"},
    validate = {"验证", "Validate"},
    test = {"测试", "Test"},

    -- ============================================
    -- 迭代
    -- ============================================
    each = {"遍历", "Iterate each"},
    map = {"映射", "Map"},
    filter = {"过滤", "Filter"},
    reduce = {"聚合", "Reduce"},
    fold = {"折叠", "Fold"},
    find = {"查找", "Find"},
    some = {"是否存在满足条件", "Check if some match"},
    every = {"是否全部满足", "Check if every matches"},

    -- ============================================
    -- 安全
    -- ============================================
    authenticate = {"认证", "Authenticate"},
    authorize = {"授权", "Authorize"},
    login = {"登录", "Login"},
    logout = {"登出", "Logout"},
    register = {"注册", "Register"},
    unregister = {"注销", "Unregister"},
    grant = {"授予权限", "Grant permission"},
    revoke = {"撤销权限", "Revoke permission"},

    -- ============================================
    -- 时间
    -- ============================================
    now = {"获取当前时间", "Get current time"},
    sleep = {"休眠", "Sleep"},
    wait = {"等待", "Wait"},
    timeout = {"超时", "Timeout"},
    schedule = {"调度", "Schedule"},
    delay = {"延迟", "Delay"},
    after = {"之后", "After"},
    before = {"之前", "Before"},

    -- ============================================
    -- 日志
    -- ============================================
    debug = {"调试日志", "Log debug"},
    info = {"信息日志", "Log info"},
    warn = {"警告日志", "Log warning"},
    error = {"错误日志", "Log error"},
    fatal = {"致命日志", "Log fatal"},
    trace = {"追踪日志", "Log trace"},
    verbose = {"详细日志", "Log verbose"},

    -- ============================================
    -- 线程/并发
    -- ============================================
    spawn = {"派生线程", "Spawn thread"},
    join = {"等待线程", "Join thread"},
    yield = {"让出执行", "Yield execution"},
    mutex_lock = {"互斥锁", "Mutex lock"},
    mutex_unlock = {"互斥解锁", "Mutex unlock"},
    semaphore_wait = {"信号量等待", "Semaphore wait"},
    semaphore_signal = {"信号量信号", "Semaphore signal"},

    -- ============================================
    -- 邮件特定
    -- ============================================
    send_mail = {"发送邮件", "Send mail"},
    receive_mail = {"接收邮件", "Receive mail"},
    mark_read = {"标记已读", "Mark as read"},
    mark_unread = {"标记未读", "Mark as unread"},
    archive = {"归档", "Archive"},
    move_to_folder = {"移动到文件夹", "Move to folder"},
    copy_to_folder = {"复制到文件夹", "Copy to folder"},
    flag = {"标记旗帜", "Flag message"},
    unflag = {"移除旗帜", "Unflag message"},
    reply = {"回复", "Reply"},
    forward = {"转发", "Forward"},

    -- ============================================
    -- 账户
    -- ============================================
    add_account = {"添加账户", "Add account"},
    remove_account = {"移除账户", "Remove account"},
    list_accounts = {"列出账户", "List accounts"},
    sync_account = {"同步账户", "Sync account"},
    get_quota = {"获取配额", "Get quota"},
    get_profile = {"获取配置", "Get profile"},
}

--[[
zh_CN.lua - 简体中文语言包

汐源邮箱 - 潮汐之源，连接无限

简体中文翻译。
]]

return {
    --=========================================================================
    -- 应用信息
    --=========================================================================
    app_name = "汐源邮箱",
    app_version = "V3.5.0",
    app_description = "潮汐之源，连接无限",
    app_copyright = "Copyright (c) 2024 XiYuan Mailbox Team",

    --=========================================================================
    -- 菜单
    --=========================================================================
    menu = {
        file = "文件",
        edit = "编辑",
        view = "查看",
        compose = "撰写",
        folder = "邮件夹",
        tools = "工具",
        help = "帮助",
    },

    --=========================================================================
    -- 按钮
    --=========================================================================
    button = {
        ok = "确定",
        cancel = "取消",
        save = "保存",
        delete = "删除",
        edit = "编辑",
        send = "发送",
        reply = "回复",
        reply_all = "全部回复",
        forward = "转发",
        compose = "撰写",
        close = "关闭",
        refresh = "刷新",
        search = "搜索",
        settings = "设置",
        add = "添加",
        remove = "移除",
        move = "移动",
        copy = "复制",
        select_all = "全选",
        deselect_all = "取消全选",
        mark_read = "标记已读",
        mark_unread = "标记未读",
        archive = "归档",
        junk = "标记垃圾邮件",
        not_junk = "非垃圾邮件",
    },

    --=========================================================================
    -- 邮件夹
    --=========================================================================
    folder = {
        inbox = "收件箱",
        sent = "已发送",
        drafts = "草稿箱",
        trash = "垃圾箱",
        spam = "垃圾邮件",
        archive = "归档",
        outbox = "发件箱",
        starred = "星标邮件",
        important = "重要邮件",
    },

    --=========================================================================
    -- 邮件视图
    --=========================================================================
    mail = {
        from = "发件人",
        to = "收件人",
        cc = "抄送",
        bcc = "密送",
        subject = "主题",
        date = "日期",
        attachments = "附件",
        no_subject = "（无主题）",
        no_content = "（无内容）",
        forward_attached = "[转发附件]",
        reply_prefix = "回复:",
        reply_all_prefix = "回复全部:",
        forward_prefix = "转发:",
        original_message = "---------- 原始消息 ----------",
    },

    --=========================================================================
    -- 撰写
    --=========================================================================
    compose = {
        new_message = "新邮件",
        reply = "回复邮件",
        forward = "转发邮件",
        edit_draft = "编辑草稿",
        to = "收件人",
        cc = "抄送",
        bcc = "密送",
        subject = "主题",
        body = "正文",
        attach_file = "添加附件",
        attach_from_cloud = "从云端添加",
        insert_template = "插入模板",
        insert_signature = "插入签名",
        save_draft = "保存草稿",
        discard = "丢弃",
        send_now = "立即发送",
        schedule_send = "定时发送",
        request_read_receipt = "请求已读回执",
        request_delivery_receipt = "请求送达回执",
        priority = "优先级",
        priority_high = "高",
        priority_normal = "普通",
        priority_low = "低",
        formatting = "格式化",
        plain_text = "纯文本",
        rich_text = "富文本",
        html = "HTML",
    },

    --=========================================================================
    -- 状态
    --=========================================================================
    status = {
        sending = "发送中...",
        sent = "已发送",
        delivered = "已送达",
        read = "已读",
        failed = "发送失败",
        saved = "已保存",
        draft_saved = "草稿已保存",
        loading = "加载中...",
        composing = "撰写中",
        sending_scheduled = "定时发送已设置",
        queued = "已加入队列",
        retries = "重试中",
        offline = "离线",
        online = "在线",
        syncing = "同步中...",
        synced = "已同步",
    },

    --=========================================================================
    -- 错误
    --=========================================================================
    error = {
        network = "网络错误",
        network_desc = "无法连接到服务器，请检查您的网络连接。",
        timeout = "连接超时",
        timeout_desc = "服务器响应超时，请稍后重试。",
        auth = "认证失败",
        auth_desc = "用户名或密码错误，请检查您的凭据。",
        auth_expired = "会话已过期，请重新登录。",
        server = "服务器错误",
        server_desc = "服务器遇到错误，请稍后重试。",
        connection = "连接失败",
        connection_desc = "无法建立连接，请检查服务器地址和端口。",
        send_failed = "发送失败",
        send_failed_desc = "邮件发送失败，请检查收件人地址。",
        storage_full = "存储空间不足",
        storage_full_desc = "邮箱存储空间已满，请清理邮件或升级容量。",
        invalid_address = "无效地址",
        invalid_address_desc = "收件人地址格式不正确。",
        attachment_too_large = "附件过大",
        attachment_too_large_desc = "附件大小超过了限制。",
        unknown = "未知错误",
        unknown_desc = "发生未知错误，请联系技术支持。",
    },

    --=========================================================================
    -- 设置
    --=========================================================================
    settings = {
        title = "设置",
        general = "常规",
        account = "账户",
        appearance = "外观",
        compose_settings = "撰写设置",
        signature = "签名",
        filters = "过滤器",
        rules = "规则",
        security = "安全",
        privacy = "隐私",
        shortcuts = "快捷键",
        about = "关于",

        -- 常规设置
        language = "语言",
        language_desc = "选择界面显示语言",
        theme = "主题",
        theme_light = "浅色",
        theme_dark = "深色",
        theme_auto = "自动",
        theme_system = "跟随系统",
        font_size = "字体大小",
        font_family = "字体",
        start_minimized = "启动时最小化",
        start_with_system = "开机自启动",
        close_to_tray = "关闭时最小化到托盘",
        check_interval = "检查间隔",
        check_interval_desc = "自动检查新邮件的时间间隔",

        -- 账户设置
        account_name = "账户名称",
        email_address = "邮箱地址",
        display_name = "显示名称",
        reply_to = "回复地址",
        imap_server = "IMAP 服务器",
        imap_port = "IMAP 端口",
        smtp_server = "SMTP 服务器",
        smtp_port = "SMTP 端口",
        use_ssl = "使用 SSL",
        use_tls = "使用 TLS",
        authentication = "认证方式",
        auth_password = "密码",
        auth_oauth = "OAuth 2.0",
        save_password = "保存密码",
        password_hint = "密码提示",

        -- 外观设置
        compact_view = "紧凑视图",
        show_preview = "显示邮件预览",
        preview_lines = "预览行数",
        show_icons = "显示图标",
        show_avatars = "显示头像",
        animate = "动画效果",
        back_to_top = "返回顶部按钮",

        -- 安全设置
        encryption = "加密",
        encryption_none = "无加密",
        encryption_smime = "S/MIME",
        encryption_pgp = "PGP",
        auto_encrypt = "自动加密外发邮件",
        sign_messages = "签名邮件",
        verify_signatures = "验证签名",
    },

    --=========================================================================
    -- 时间
    --=========================================================================
    time = {
        just_now = "刚刚",
        minutes_ago = "{n} 分钟前",
        hours_ago = "{n} 小时前",
        days_ago = "{n} 天前",
        weeks_ago = "{n} 周前",
        months_ago = "{n} 个月前",
        years_ago = "{n} 年前",
        today = "今天",
        yesterday = "昨天",
        this_week = "本周",
        last_week = "上周",
        this_month = "本月",
        last_month = "上月",
    },

    --=========================================================================
    -- 复数形式
    --=========================================================================
    mail_count = "{n} 封邮件",
    unread_count = "{n} 封未读",
    attachment_count = "{n} 个附件",
    selected_count = "已选择 {n} 项",
    total_count = "共 {n} 项",

    --=========================================================================
    -- 对话框
    --=========================================================================
    dialog = {
        confirm_delete = "确认删除",
        confirm_delete_desc = "确定要删除这些项目吗？此操作无法撤销。",
        confirm_discard = "确认丢弃",
        confirm_discard_desc = "确定要丢弃这封邮件吗？",
        confirm_logout = "确认退出",
        confirm_logout_desc = "确定要退出登录吗？",
        confirm_empty_trash = "确认清空",
        confirm_empty_trash_desc = "确定要清空垃圾箱吗？所有邮件将被永久删除。",
        confirm_mark_spam = "标记为垃圾邮件",
        confirm_mark_spam_desc = "确定要将这些邮件标记为垃圾邮件吗？",
        operation_success = "操作成功",
        operation_failed = "操作失败",
        unsaved_changes = "未保存的更改",
        unsaved_changes_desc = "您有未保存的更改，是否保存？",
    },

    --=========================================================================
    -- 搜索
    --=========================================================================
    search = {
        placeholder = "搜索邮件、联系人或文件夹...",
        advanced = "高级搜索",
        from = "发件人",
        to = "收件人",
        subject = "主题",
        body = "正文",
        attachments = "附件",
        date_range = "日期范围",
        date_from = "开始日期",
        date_to = "结束日期",
        size = "大小",
        size_large = "大于 5 MB",
        size_small = "小于 100 KB",
        folder = "文件夹",
        has_attachments = "有附件",
        is_read = "已读",
        is_unread = "未读",
        is_starred = "星标",
        is_flagged = "已标记",
        no_results = "未找到结果",
        search_tips = "搜索提示",
        tips = {
            "使用双引号搜索精确短语",
            "使用 AND、OR、NOT 进行组合搜索",
            "使用 from: 发件人 搜索特定发件人",
            "使用 subject: 主题 搜索特定主题",
            "使用 has:attachment 搜索带附件的邮件",
        },
    },

    --=========================================================================
    -- 联系人
    --=========================================================================
    contact = {
        name = "姓名",
        email = "邮箱",
        phone = "电话",
        address = "地址",
        organization = "组织",
        title = "职位",
        notes = "备注",
        groups = "群组",
        add_to_contacts = "添加到通讯录",
        create_contact = "新建联系人",
        edit_contact = "编辑联系人",
        delete_contact = "删除联系人",
        import_contacts = "导入联系人",
        export_contacts = "导出联系人",
        no_contacts = "暂无联系人",
        frequent_contacts = "常联系人",
    },

    --=========================================================================
    -- 插件
    --=========================================================================
    plugin = {
        marketplace = "插件市场",
        installed = "已安装",
        available = "可用插件",
        updates = "可用更新",
        install = "安装",
        uninstall = "卸载",
        update = "更新",
        enable = "启用",
        disable = "禁用",
        settings = "插件设置",
        author = "作者",
        version = "版本",
        description = "描述",
        rating = "评分",
        downloads = "下载次数",
        reviews = "用户评价",
        install_confirm = "确认安装",
        install_confirm_desc = "确定要安装此插件吗？",
        uninstall_confirm = "确认卸载",
        uninstall_confirm_desc = "确定要卸载此插件吗？",
    },

    --=========================================================================
    -- 关于
    --=========================================================================
    about = {
        title = "关于汐源邮箱",
        version = "版本",
        build = "构建",
        release_date = "发布日期",
        homepage = "官方网站",
        support = "技术支持",
        feedback = "反馈问题",
        changelog = "更新日志",
        license = "许可证",
        third_party = "第三方组件",
        developer = "开发者",
        maintainer = "维护者",
    },

    --=========================================================================
    -- 快捷键
    --=========================================================================
    shortcut = {
        compose = "撰写新邮件 (Ctrl/Cmd + N)",
        reply = "回复 (Ctrl/Cmd + R)",
        reply_all = "全部回复 (Ctrl/Cmd + Shift + R)",
        forward = "转发 (Ctrl/Cmd + Shift + F)",
        delete = "删除 (Delete)",
        archive = "归档 (E)",
        mark_read = "标记已读 (Shift + I)",
        mark_unread = "标记未读 (Shift + U)",
        search = "搜索 (Ctrl/Cmd + K)",
        settings = "设置 (Ctrl/Cmd + ,)",
        refresh = "刷新 (F5)",
        next = "下一封 (J 或 ↓)",
        previous = "上一封 (K 或 ↑)",
        open = "打开 (Enter)",
        close = "关闭 (Esc)",
        save = "保存 (Ctrl/Cmd + S)",
        send = "发送 (Ctrl/Cmd + Enter)",
    },
}

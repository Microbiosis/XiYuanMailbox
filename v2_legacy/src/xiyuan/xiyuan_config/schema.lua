---
--- 汐源邮箱配置 Schema 定义
--- 定义所有配置项的默认值和验证规则
---

local xiyuan_config_schema = {}

-- ============================================
-- 基础类型定义
-- ============================================

local TYPES = {
    STRING = "string",
    NUMBER = "number",
    INTEGER = "integer",
    BOOLEAN = "boolean",
    TABLE = "table",
    ARRAY = "array",
    FUNCTION = "function",
    ANY = "any",
}

xiyuan_config_schema.TYPES = TYPES

-- ============================================
-- 应用配置 Schema
-- ============================================

xiyuan_config_schema.app = {
    type = TYPES.TABLE,
    properties = {
        name = {
            type = TYPES.STRING,
            default = "xiyuan",
            description = "应用名称",
        },
        version = {
            type = TYPES.STRING,
            default = "2.0.0",
            description = "版本号",
        },
        debug = {
            type = TYPES.BOOLEAN,
            default = false,
            description = "调试模式",
        },
        data_dir = {
            type = TYPES.STRING,
            default = "~/.local/share/xiyuan",
            description = "数据目录",
        },
        cache_dir = {
            type = TYPES.STRING,
            default = "~/.cache/xiyuan",
            description = "缓存目录",
        },
        config_dir = {
            type = TYPES.STRING,
            default = "~/.config/xiyuan",
            description = "配置目录",
        },
    },
}

-- ============================================
-- 日志配置 Schema
-- ============================================

xiyuan_config_schema.log = {
    type = TYPES.TABLE,
    properties = {
        level = {
            type = TYPES.STRING,
            default = "INFO",
            enum = {"TRACE", "DEBUG", "INFO", "WARN", "ERROR", "FATAL"},
            description = "日志级别",
        },
        file = {
            type = TYPES.STRING,
            default = "~/.local/share/xiyuan/logs/xiyuan.log",
            description = "日志文件路径",
        },
        max_size = {
            type = TYPES.STRING,
            default = "10MB",
            description = "单文件最大大小",
        },
        max_age = {
            type = TYPES.INTEGER,
            default = 7,
            description = "保留天数",
        },
        max_files = {
            type = TYPES.INTEGER,
            default = 10,
            description = "最大文件数",
        },
        rotation = {
            type = TYPES.STRING,
            default = "daily",
            enum = {"daily", "size", "none"},
            description = "轮转方式",
        },
        console = {
            type = TYPES.BOOLEAN,
            default = true,
            description = "是否输出到控制台",
        },
        format = {
            type = TYPES.STRING,
            default = "[{time}][{level}][{module}] {message}",
            description = "日志格式",
        },
        timestamp_format = {
            type = TYPES.STRING,
            default = "%Y-%m-%d %H:%M:%S",
            description = "时间戳格式",
        },
        colors = {
            type = TYPES.BOOLEAN,
            default = true,
            description = "终端颜色",
        },
    },
}

-- ============================================
-- UI 配置 Schema
-- ============================================

xiyuan_config_schema.ui = {
    type = TYPES.TABLE,
    properties = {
        type = {
            type = TYPES.STRING,
            default = "desktop",
            enum = {"desktop", "tui", "cli"},
            description = "界面类型",
        },
        theme = {
            type = TYPES.STRING,
            default = "proton",
            description = "主题名称",
        },
        font = {
            type = TYPES.STRING,
            default = "JetBrains Mono",
            description = "字体",
        },
        font_size = {
            type = TYPES.INTEGER,
            default = 14,
            description = "字体大小",
        },
        language = {
            type = TYPES.STRING,
            default = "zh_CN",
            description = "语言",
        },
        sidebar_width = {
            type = TYPES.INTEGER,
            default = 200,
            description = "侧边栏宽度",
        },
        list_pane_width = {
            type = TYPES.INTEGER,
            default = 300,
            description = "邮件列表宽度",
        },
        window_width = {
            type = TYPES.INTEGER,
            default = 1200,
            description = "窗口宽度",
        },
        window_height = {
            type = TYPES.INTEGER,
            default = 800,
            description = "窗口高度",
        },
    },
}

-- ============================================
-- 账户配置 Schema
-- ============================================

xiyuan_config_schema.account = {
    type = TYPES.TABLE,
    properties = {
        id = {
            type = TYPES.STRING,
            required = true,
            description = "账户 ID",
        },
        name = {
            type = TYPES.STRING,
            description = "账户显示名称",
        },
        email = {
            type = TYPES.STRING,
            required = true,
            description = "邮箱地址",
        },
        provider = {
            type = TYPES.STRING,
            default = "custom",
            description = "邮件服务商",
        },
        imap_host = {
            type = TYPES.STRING,
            description = "IMAP 服务器",
        },
        imap_port = {
            type = TYPES.INTEGER,
            default = 993,
            description = "IMAP 端口",
        },
        imap_ssl = {
            type = TYPES.BOOLEAN,
            default = true,
            description = "IMAP SSL",
        },
        smtp_host = {
            type = TYPES.STRING,
            description = "SMTP 服务器",
        },
        smtp_port = {
            type = TYPES.INTEGER,
            default = 465,
            description = "SMTP 端口",
        },
        smtp_ssl = {
            type = TYPES.BOOLEAN,
            default = true,
            description = "SMTP SSL",
        },
        username = {
            type = TYPES.STRING,
            description = "用户名",
        },
        password = {
            type = TYPES.STRING,
            description = "密码（加密存储）",
        },
        auth_type = {
            type = TYPES.STRING,
            default = "password",
            enum = {"password", "oauth2", "apop"},
            description = "认证方式",
        },
        oauth_provider = {
            type = TYPES.STRING,
            description = "OAuth 提供商",
        },
        oauth_client_id = {
            type = TYPES.STRING,
            description = "OAuth 客户端 ID",
        },
        oauth_client_secret = {
            type = TYPES.STRING,
            description = "OAuth 客户端密钥",
        },
        signature = {
            type = TYPES.STRING,
            description = "邮件签名",
        },
        sync_interval = {
            type = TYPES.INTEGER,
            default = 300,
            description = "同步间隔（秒）",
        },
        default_mailbox = {
            type = TYPES.STRING,
            default = "INBOX",
            description = "默认邮箱",
        },
        enabled = {
            type = TYPES.BOOLEAN,
            default = true,
            description = "是否启用",
        },
    },
}

-- ============================================
-- 同步配置 Schema
-- ============================================

xiyuan_config_schema.sync = {
    type = TYPES.TABLE,
    properties = {
        enabled = {
            type = TYPES.BOOLEAN,
            default = true,
            description = "是否启用同步",
        },
        interval = {
            type = TYPES.INTEGER,
            default = 300,
            description = "同步间隔（秒）",
        },
        idle_enabled = {
            type = TYPES.BOOLEAN,
            default = true,
            description = "是否启用 IDLE",
        },
        full_sync_on_start = {
            type = TYPES.BOOLEAN,
            default = false,
            description = "启动时完整同步",
        },
        sync_flags = {
            type = TYPES.BOOLEAN,
            default = true,
            description = "同步标志",
        },
        sync_labels = {
            type = TYPES.BOOLEAN,
            default = true,
            description = "同步标签",
        },
        download_attachments = {
            type = TYPES.STRING,
            default = "wifi_only",
            enum = {"always", "wifi_only", "never"},
            description = "附件下载策略",
        },
        download_size_limit = {
            type = TYPES.STRING,
            default = "10MB",
            description = "附件大小限制",
        },
    },
}

-- ============================================
-- 安全配置 Schema
-- ============================================

xiyuan_config_schema.security = {
    type = TYPES.TABLE,
    properties = {
        verify_ssl = {
            type = TYPES.BOOLEAN,
            default = true,
            description = "验证 SSL 证书",
        },
        allow_insecure = {
            type = TYPES.BOOLEAN,
            default = false,
            description = "允许不安全连接",
        },
        encrypt_passwords = {
            type = TYPES.BOOLEAN,
            default = true,
            description = "加密存储密码",
        },
        master_password = {
            type = TYPES.STRING,
            description = "主密码（用于加密）",
        },
        auto_lock = {
            type = TYPES.BOOLEAN,
            default = false,
            description = "自动锁定",
        },
        auto_lock_timeout = {
            type = TYPES.INTEGER,
            default = 300,
            description = "自动锁定超时（秒）",
        },
        spam_filter = {
            type = TYPES.BOOLEAN,
            default = true,
            description = "垃圾邮件过滤",
        },
        phishing_protection = {
            type = TYPES.BOOLEAN,
            default = true,
            description = "钓鱼防护",
        },
    },
}

-- ============================================
-- 存储配置 Schema
-- ============================================

xiyuan_config_schema.storage = {
    type = TYPES.TABLE,
    properties = {
        type = {
            type = TYPES.STRING,
            default = "maildir",
            enum = {"maildir", "mbox", "database"},
            description = "存储类型",
        },
        compress = {
            type = TYPES.BOOLEAN,
            default = false,
            description = "压缩存储",
        },
        cache_enabled = {
            type = TYPES.BOOLEAN,
            default = true,
            description = "启用缓存",
        },
        cache_size = {
            type = TYPES.STRING,
            default = "100MB",
            description = "缓存大小",
        },
        cache_ttl = {
            type = TYPES.INTEGER,
            default = 3600,
            description = "缓存 TTL（秒）",
        },
        index_enabled = {
            type = TYPES.BOOLEAN,
            default = true,
            description = "启用索引",
        },
        index_path = {
            type = TYPES.STRING,
            description = "索引路径",
        },
    },
}

-- ============================================
-- 网络配置 Schema
-- ============================================

xiyuan_config_schema.network = {
    type = TYPES.TABLE,
    properties = {
        timeout = {
            type = TYPES.INTEGER,
            default = 30,
            description = "连接超时（秒）",
        },
        read_timeout = {
            type = TYPES.INTEGER,
            default = 60,
            description = "读取超时（秒）",
        },
        write_timeout = {
            type = TYPES.INTEGER,
            default = 60,
            description = "写入超时（秒）",
        },
        max_connections = {
            type = TYPES.INTEGER,
            default = 5,
            description = "最大连接数",
        },
        keepalive = {
            type = TYPES.BOOLEAN,
            default = true,
            description = "保持连接",
        },
        proxy_enabled = {
            type = TYPES.BOOLEAN,
            default = false,
            description = "启用代理",
        },
        proxy_host = {
            type = TYPES.STRING,
            description = "代理主机",
        },
        proxy_port = {
            type = TYPES.INTEGER,
            description = "代理端口",
        },
        proxy_type = {
            type = TYPES.STRING,
            default = "http",
            enum = {"http", "socks5"},
            description = "代理类型",
        },
    },
}

-- ============================================
-- 完整配置 Schema
-- ============================================

xiyuan_config_schema.full = {
    type = TYPES.TABLE,
    properties = {
        app = xiyuan_config_schema.app,
        log = xiyuan_config_schema.log,
        ui = xiyuan_config_schema.ui,
        sync = xiyuan_config_schema.sync,
        security = xiyuan_config_schema.security,
        storage = xiyuan_config_schema.storage,
        network = xiyuan_config_schema.network,
        accounts = {
            type = TYPES.ARRAY,
            items = xiyuan_config_schema.account,
            description = "账户列表",
        },
    },
}

-- ============================================
-- 默认配置
-- ============================================

xiyuan_config_schema.defaults = {
    app = {
        name = "xiyuan",
        version = "2.0.0",
        debug = false,
        data_dir = "~/.local/share/xiyuan",
        cache_dir = "~/.cache/xiyuan",
        config_dir = "~/.config/xiyuan",
    },
    log = {
        level = "INFO",
        file = nil,
        max_size = "10MB",
        max_age = 7,
        max_files = 10,
        rotation = "daily",
        console = true,
        format = "[{time}][{level}][{module}] {message}",
        timestamp_format = "%Y-%m-%d %H:%M:%S",
        colors = true,
    },
    ui = {
        type = "desktop",
        theme = "proton",
        font = "JetBrains Mono",
        font_size = 14,
        language = "zh_CN",
        sidebar_width = 200,
        list_pane_width = 300,
        window_width = 1200,
        window_height = 800,
    },
    sync = {
        enabled = true,
        interval = 300,
        idle_enabled = true,
        full_sync_on_start = false,
        sync_flags = true,
        sync_labels = true,
        download_attachments = "wifi_only",
        download_size_limit = "10MB",
    },
    security = {
        verify_ssl = true,
        allow_insecure = false,
        encrypt_passwords = true,
        auto_lock = false,
        auto_lock_timeout = 300,
        spam_filter = true,
        phishing_protection = true,
    },
    storage = {
        type = "maildir",
        compress = false,
        cache_enabled = true,
        cache_size = "100MB",
        cache_ttl = 3600,
        index_enabled = true,
        index_path = nil,
    },
    network = {
        timeout = 30,
        read_timeout = 60,
        write_timeout = 60,
        max_connections = 5,
        keepalive = true,
        proxy_enabled = false,
    },
}

-- ============================================
-- Schema 合并工具
-- ============================================

--- 获取指定部分的 Schema
function xiyuan_config_schema.get(name)
    return xiyuan_config_schema[name]
end

--- 获取默认配置
function xiyuan_config_schema.get_defaults()
    return xiyuan_config_schema.defaults
end

--- 获取默认配置的副本
function xiyuan_config_schema.get_defaults_copy()
    local defaults = {}
    for section, values in pairs(xiyuan_config_schema.defaults) do
        defaults[section] = {}
        for k, v in pairs(values) do
            defaults[section][k] = v
        end
    end
    return defaults
end

--- 获取指定部分的默认值
function xiyuan_config_schema.get_section_defaults(section)
    local schema = xiyuan_config_schema[section]
    if not schema then
        return nil
    end
    local defaults = {}
    for name, prop in pairs(schema.properties or {}) do
        defaults[name] = prop.default
    end
    return defaults
end

return xiyuan_config_schema

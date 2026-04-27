--[[
    XiYuan Mail - Email Preset Definition Module
    汐源Lua邮箱 - 邮箱预设定义模块
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流

    This module provides preset configurations for major email service providers,
    including IMAP/POP3/SMTP server addresses and port information.
    本模块提供主流邮箱服务商的预设配置，
    包含 IMAP/POP3/SMTP 服务器地址和端口信息。
]]
local _M = {}
-- Error codes module / 错误码模块
--[[
    协议默认端口映射
]]
_M.PORT = {
    -- POP3 协议端口
    POP3 = {
        plain = 110,  -- 非加密
        ssl = 995     -- SSL加密
    },
    -- IMAP 协议端口
    IMAP = {
        plain = 143,  -- 非加密
        ssl = 993     -- SSL加密
    },
    -- SMTP 协议端口
    SMTP = {
        plain = 25,   -- 非加密
        ssl = 465,    -- SSL加密
        tls = 587     -- STARTTLS
    }
}
--[[
    邮件删除模式枚举
]]
_M.DELETE_MODE = {
    NEVER = "never",           -- 永不删除
    AFTER_DOWNLOAD = "mark",   -- 下载后标记
    IMMEDIATELY = "delete"     -- 立即删除
}
--[[
    主流邮箱预设配置
    包含 QQ、163、Gmail、Outlook 等常用邮箱服务
]]
_M.PRESET = {
    -- QQ邮箱
    ["qq.com"] = {
        name = "QQ邮箱",
        default_proto = "IMAP",
        receive_server = "imap.qq.com",
        receive_port = 993,
        send_server = "smtp.qq.com",
        send_port = 465,
        ssl = true,
        pop3 = {
            server = "pop.qq.com",
            port = 995,
            ssl = true
        },
        imap = {
            server = "imap.qq.com",
            port = 993,
            ssl = true
        },
        smtp = {
            server = "smtp.qq.com",
            port = 465,
            ssl = true,
            auth = true
        }
    },

    -- 163邮箱
    ["163.com"] = {
        name = "163邮箱",
        default_proto = "IMAP",
        receive_server = "imap.163.com",
        receive_port = 993,
        send_server = "smtp.163.com",
        send_port = 465,
        ssl = true,
        pop3 = {
            server = "pop.163.com",
            port = 995,
            ssl = true
        },
        imap = {
            server = "imap.163.com",
            port = 993,
            ssl = true
        },
        smtp = {
            server = "smtp.163.com",
            port = 465,
            ssl = true,
            auth = true
        }
    },

    -- 126邮箱
    ["126.com"] = {
        name = "126邮箱",
        default_proto = "IMAP",
        receive_server = "imap.126.com",
        receive_port = 993,
        send_server = "smtp.126.com",
        send_port = 465,
        ssl = true,
        pop3 = {
            server = "pop.126.com",
            port = 995,
            ssl = true
        },
        imap = {
            server = "imap.126.com",
            port = 993,
            ssl = true
        },
        smtp = {
            server = "smtp.126.com",
            port = 465,
            ssl = true,
            auth = true
        }
    },

    -- 新浪邮箱
    ["sina.com"] = {
        name = "新浪邮箱",
        default_proto = "IMAP",
        receive_server = "imap.sina.com",
        receive_port = 993,
        send_server = "smtp.sina.com",
        send_port = 465,
        ssl = true,
        pop3 = {
            server = "pop.sina.com",
            port = 995,
            ssl = true
        },
        imap = {
            server = "imap.sina.com",
            port = 993,
            ssl = true
        },
        smtp = {
            server = "smtp.sina.com",
            port = 465,
            ssl = true,
            auth = true
        }
    },

    -- 新浪邮箱(cn)
    ["sina.cn"] = {
        name = "新浪邮箱(cn)",
        default_proto = "IMAP",
        receive_server = "imap.sina.cn",
        receive_port = 993,
        send_server = "smtp.sina.cn",
        send_port = 465,
        ssl = true,
        pop3 = {
            server = "pop.sina.cn",
            port = 995,
            ssl = true
        },
        imap = {
            server = "imap.sina.cn",
            port = 993,
            ssl = true
        },
        smtp = {
            server = "smtp.sina.cn",
            port = 465,
            ssl = true,
            auth = true
        }
    },

    -- Gmail
    ["gmail.com"] = {
        name = "Gmail",
        default_proto = "IMAP",
        receive_server = "imap.gmail.com",
        receive_port = 993,
        send_server = "smtp.gmail.com",
        send_port = 465,
        ssl = true,
        pop3 = {
            server = "pop.gmail.com",
            port = 995,
            ssl = true
        },
        imap = {
            server = "imap.gmail.com",
            port = 993,
            ssl = true
        },
        smtp = {
            server = "smtp.gmail.com",
            port = 465,
            ssl = true,
            auth = true
        }
    },

    -- Outlook
    ["outlook.com"] = {
        name = "Outlook",
        default_proto = "IMAP",
        receive_server = "outlook.office365.com",
        receive_port = 993,
        send_server = "smtp.office365.com",
        send_port = 587,
        ssl = true,
        pop3 = {
            server = "pop-mail.outlook.com",
            port = 995,
            ssl = true
        },
        imap = {
            server = "imap-mail.outlook.com",
            port = 993,
            ssl = true
        },
        smtp = {
            server = "smtp.office365.com",
            port = 587,
            ssl = false,
            auth = true
        }
    },

    -- Hotmail
    ["hotmail.com"] = {
        name = "Hotmail",
        default_proto = "IMAP",
        receive_server = "outlook.office365.com",
        receive_port = 993,
        send_server = "smtp.office365.com",
        send_port = 587,
        ssl = true,
        pop3 = {
            server = "pop-mail.outlook.com",
            port = 995,
            ssl = true
        },
        imap = {
            server = "imap-mail.outlook.com",
            port = 993,
            ssl = true
        },
        smtp = {
            server = "smtp.office365.com",
            port = 587,
            ssl = false,
            auth = true
        }
    },

    -- Foxmail
    ["foxmail.com"] = {
        name = "Foxmail",
        default_proto = "IMAP",
        receive_server = "imap.qq.com",
        receive_port = 993,
        send_server = "smtp.qq.com",
        send_port = 465,
        ssl = true,
        pop3 = {
            server = "pop.qq.com",
            port = 995,
            ssl = true
        },
        imap = {
            server = "imap.qq.com",
            port = 993,
            ssl = true
        },
        smtp = {
            server = "smtp.qq.com",
            port = 465,
            ssl = true,
            auth = true
        }
    },

    -- QQ企业邮箱
    ["exmail.qq.com"] = {
        name = "QQ企业邮箱",
        default_proto = "IMAP",
        receive_server = "imap.exmail.qq.com",
        receive_port = 993,
        send_server = "smtp.exmail.qq.com",
        send_port = 465,
        ssl = true,
        pop3 = {
            server = "pop.exmail.qq.com",
            port = 995,
            ssl = true
        },
        imap = {
            server = "imap.exmail.qq.com",
            port = 993,
            ssl = true
        },
        smtp = {
            server = "smtp.exmail.qq.com",
            port = 465,
            ssl = true,
            auth = true
        }
    },

    -- 阿里云邮箱
    ["aliyun.com"] = {
        name = "阿里云邮箱",
        default_proto = "IMAP",
        receive_server = "imap.aliyun.com",
        receive_port = 993,
        send_server = "smtp.aliyun.com",
        send_port = 465,
        ssl = true,
        pop3 = {
            server = "pop.aliyun.com",
            port = 995,
            ssl = true
        },
        imap = {
            server = "imap.aliyun.com",
            port = 993,
            ssl = true
        },
        smtp = {
            server = "smtp.aliyun.com",
            port = 465,
            ssl = true,
            auth = true
        }
    }
}
--[[
    根据域名获取邮箱预设配置

    @param domain string 邮箱域名 (如 "qq.com")
    @return table|nil 预设配置，如果未找到返回nil
]]
function _M.getPreset(domain)
    if not domain then
        return nil
    end
    return _M.PRESET[domain:lower()]
end
--[[
    根据邮箱地址获取预设配置

    @param email string 完整邮箱地址 (如 "user@qq.com")
    @return table|nil 预设配置，如果未找到返回nil
]]
function _M.getPresetByEmail(email)
    if not email then
        return nil
    end
    local domain = email:match("@(.+)")
    if domain then
        return _M.getPreset(domain)
    end
    return nil
end
--[[
    获取所有支持的域名列表

    @return table 域名列表，按名称排序
]]
function _M.getSupportedDomains()
    local list = {}
    for domain, preset in pairs(_M.PRESET) do
        table.insert(list, {
            domain = domain,
            name = preset.name
        })
    end
    table.sort(list, function(a, b)
        return a.name < b.name
    end)
    return list
end
--[[
    检查是否支持指定域名

    @param domain string 邮箱域名
    @return boolean 是否支持
]]
function _M.isSupported(domain)
    if not domain then
        return false
    end
    return _M.PRESET[domain:lower()] ~= nil
end
return _M

---
--- 汐源邮箱邮箱服务模块入口
---

local _M = {
    _VERSION = "2.0.0",
    _NAME = "XiYuan Mailbox Service",
}

-- ============================================
-- 子模块
-- ============================================

_M.mailbox = require("service.xiyuan_mailbox.mailbox")
_M.message = require("service.xiyuan_mailbox.message")
_M.folder = require("service.xiyuan_mailbox.folder")
_M.draft = require("service.xiyuan_mailbox.draft")

-- ============================================
-- 常量
-- ============================================

_M.MAILBOX_STATUS = _M.mailbox.MAILBOX_STATUS
_M.MESSAGE_STATUS = _M.message.MESSAGE_STATUS
_M.SPECIAL_FOLDERS = _M.folder.SPECIAL_FOLDERS

-- ============================================
-- 工厂函数
-- ============================================

--- 创建邮箱客户端
function _M.create_client(account_id)
    local client = _M.mailbox.create_client(account_id)
    client:initialize()
    return client
end

--- 创建消息解析器
function _M.create_parser()
    return _M.message.create_parser()
end

--- 创建消息构建器
function _M.create_builder()
    return _M.message.create_builder()
end

--- 创建文件夹服务
function _M.create_folder_service(account_id)
    return _M.folder.create_service(account_id)
end

--- 创建草稿管理器
function _M.create_draft_manager(account_id)
    return _M.draft.create_manager(account_id)
end

-- ============================================
-- 便捷函数
-- ============================================

--- 解析原始邮件
function _M.parse_message(raw_message, options)
    local parser = _M.create_parser()
    return parser:parse(raw_message, options)
end

--- 构建邮件
function _M.build_message(params)
    local builder = _M.create_builder()
    return builder:build(params)
end

--- 构建 MIME
function _M.build_mime(message)
    local builder = _M.create_builder()
    return builder:to_mime(message)
end

--- 从文件创建附件
function _M.create_attachment(file_path)
    return _M.message.create_attachment_from_file(file_path)
end

--- 检测内容类型
function _M.detect_content_type(filename)
    return _M.message.detect_content_type(filename)
end

--- 生成回复前缀
function _M.generate_reply_subject(subject)
    return _M.message.generate_reply_subject(subject)
end

--- 生成转发前缀
function _M.generate_forward_subject(subject)
    return _M.message.generate_forward_subject(subject)
end

--- 获取会话 ID
function _M.get_thread_id(message)
    return _M.message.get_thread_id(message)
end

return _M

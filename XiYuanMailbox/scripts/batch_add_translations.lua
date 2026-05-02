--[[
    batch_add_translations.lua - 批量添加 @en 翻译

    为 io/, tools/, offline/, spell/ 模块添加英文翻译。
]]

local lfs = require("lfs")

-- 翻译模板（io/tools 相关）
local translations = {
    -- 导出器函数
    ["新建导出器实例"] = "Create new exporter instance",
    ["导出邮件数据"] = "Export mail data to specified format",
    ["导出单个邮件"] = "Export single mail to file",
    ["导出多个邮件"] = "Export multiple mails to separate files",
    ["获取格式化器"] = "Get formatter for specified format",
    ["获取文件扩展名"] = "Get file extension for format",
    ["生成文件名"] = "Generate filename from mail data",
    ["格式化 EML"] = "Format mail as EML",
    ["格式化 MBOX"] = "Format mail as MBOX",
    ["格式化 CSV"] = "Format mail as CSV",
    ["转义 CSV"] = "Escape CSV value",
    ["格式化 JSON"] = "Format mail as JSON",
    ["JSON 编码"] = "Encode value as JSON",
    ["格式化 VCF"] = "Format mail as VCF",
    ["创建 vCard"] = "Create vCard from mail sender",
    ["转义 vCard"] = "Escape vCard value",
    ["格式化 ICS"] = "Format mail as ICS",
    ["创建 VEVENT"] = "Create VEVENT from mail",
    ["转义 ICS"] = "Escape ICS value",
    ["格式化 HTML"] = "Format mail as HTML",
    ["HTML 头部"] = "Generate HTML header",
    ["HTML 邮件"] = "Generate HTML email content",
    ["HTML 页脚"] = "Generate HTML footer",
    ["导出进度"] = "Report export progress",
    ["导出项目"] = "Notify item exported",
    ["导出错误"] = "Notify export error",
    ["导出完成"] = "Notify export complete",
    ["回调"] = "Set callback",
    ["发送通知"] = "Send notification",
    ["获取状态"] = "Get current status",
    ["获取进度"] = "Get current progress",
    ["获取结果"] = "Get export result",

    -- 导入器函数
    ["新建导入器实例"] = "Create new importer instance",
    ["导入邮件数据"] = "Import mail data from source",
    ["解析数据"] = "Parse data from source",
    ["检测格式"] = "Detect data format",
    ["解析 EML"] = "Parse EML format",
    ["解析 EML 内容"] = "Parse EML content",
    ["解析 MBOX"] = "Parse MBOX format",
    ["解析 CSV"] = "Parse CSV format",
    ["解析 CSV 行"] = "Parse CSV line",
    ["解析 JSON"] = "Parse JSON format",
    ["规范化 JSON 项"] = "Normalize JSON item",
    ["解析 VCF"] = "Parse VCF format",
    ["解析 vCard"] = "Parse vCard",
    ["解析 ICS"] = "Parse ICS format",
    ["解析 ICS 日期"] = "Parse ICS date",
    ["导入项"] = "Import item",
    ["JSON 解码"] = "Decode JSON string",
    ["跳过空白"] = "Skip whitespace",
    ["解析字符串"] = "Parse string value",
    ["解析值"] = "Parse JSON value",

    -- 工具函数
    ["清理缓存"] = "Clean up cache files",
    ["清理过期"] = "Clean expired items",
    ["清理大小限制"] = "Clean by size limit",
    ["清理孤立文件"] = "Clean orphaned files",
    ["清理临时文件"] = "Clean temporary files",
    ["获取缓存大小"] = "Get total cache size",
    ["获取缓存路径"] = "Get cache directory path",
    ["获取缓存文件"] = "Get list of cache files",
    ["设置缓存路径"] = "Set cache directory path",
    ["检查缓存过期"] = "Check if cache expired",
    ["获取过期时间"] = "Get expiration time",

    -- 离线函数
    ["同步离线数据"] = "Sync offline data",
    ["准备离线同步"] = "Prepare offline sync",
    ["下载离线数据"] = "Download data for offline use",
    ["上传离线变更"] = "Upload offline changes",
    ["处理冲突"] = "Handle sync conflicts",
    ["解决冲突"] = "Resolve conflict",
    ["获取服务器版本"] = "Get server version",
    ["获取本地版本"] = "Get local version",
    ["下载邮件"] = "Download mail",
    ["下载附件"] = "Download attachment",
    ["缓存附件"] = "Cache attachment offline",
    ["检查离线附件"] = "Check if attachment cached offline",
    ["删除离线邮件"] = "Delete offline mail",
    ["删除离线附件"] = "Delete offline attachment",
    ["获取离线状态"] = "Get offline status",
    ["获取离线大小"] = "Get offline storage size",
    ["清空离线存储"] = "Clear all offline storage",

    -- 拼写检查函数
    ["检查拼写"] = "Check spelling",
    ["获取建议"] = "Get spelling suggestions",
    ["添加单词"] = "Add word to dictionary",
    ["移除单词"] = "Remove word from dictionary",
    ["加载词典"] = "Load dictionary",
    ["保存词典"] = "Save dictionary",
    ["检查语言"] = "Check language",
    ["设置语言"] = "Set language",
    ["获取语言"] = "Get current language",
    ["检查自动纠正"] = "Check auto correct enabled",
    ["设置自动纠正"] = "Set auto correct",
    ["获取忽略列表"] = "Get ignore list",
    ["添加到忽略列表"] = "Add to ignore list",
    ["获取建议列表"] = "Get suggestion list",
    ["计算编辑距离"] = "Calculate edit distance",
    ["生成建议"] = "Generate suggestions",

    -- 通用
    ["初始化"] = "Initialize",
    ["销毁"] = "Destroy",
    ["重置"] = "Reset",
    ["创建"] = "Create",
    ["获取"] = "Get",
    ["设置"] = "Set",
    ["添加"] = "Add",
    ["移除"] = "Remove",
    ["更新"] = "Update",
    ["删除"] = "Delete",
    ["加载"] = "Load",
    ["保存"] = "Save",
    ["解析"] = "Parse",
    ["格式化"] = "Format",
    ["验证"] = "Validate",
    ["检查"] = "Check",
    ["处理"] = "Handle",
    ["执行"] = "Execute",
    ["完成"] = "Complete",
    ["错误"] = "Error",
    ["成功"] = "Success",
    ["失败"] = "Failed",
}

-- 处理文件
local function process_file(filepath)
    local f = io.open(filepath, "r")
    if not f then
        print("Cannot open: " .. filepath)
        return 0
    end
    local content = f:read("*all")
    f:close()

    local count = 0
    local new_content = content

    -- 匹配中文注释并添加 @en
    for cn, en in pairs(translations) do
        local pattern = "(--%s*" .. cn .. ")%s*(@en[^\n]*)?"
        if new_content:match(pattern) then
            new_content = new_content:gsub(pattern, "%1 @en " .. en, 1)
            count = count + 1
        end
    end

    if count > 0 then
        local f = io.open(filepath, "w")
        if f then
            f:write(new_content)
            f:close()
            print("Updated: " .. filepath .. " (" .. count .. " translations)")
        end
    end

    return count
end

-- 主流程
print("=== Batch Add Translations (io/, tools/, offline/, spell/) ===")

local modules = {
    "src/xiyan/io",
    "src/xiyan/tools",
    "src/xiyan/offline",
    "src/xiyan/spell",
}

local total = 0

for _, module in ipairs(modules) do
    local attr = lfs.attributes(module)
    if attr and attr.mode == "directory" then
        for file in lfs.dir(module) do
            if file:match("%.lua$") and file ~= "index.lua" then
                local count = process_file(module .. "/" .. file)
                total = total + count
            end
        end
    end
end

print("\nTotal translations added: " .. total)

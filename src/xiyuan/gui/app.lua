--[[
    xiyuan.gui.app
    主应用窗口 - ProtonMail 风格邮件客户端

    Author: 汐源邮箱团队
    Version: 1.0.0
]]
local _M = {}
local theme = require("xiyuan.gui.themes")
local sidebar = require("xiyuan.gui.widgets.sidebar")
local maillist = require("xiyuan.gui.widgets.maillist")
local mailview = require("xiyuan.gui.widgets.mailview")

local state = {
    initialized = false,
    account = nil,
    listeners = {
        folder_changed = {},
        email_selected = {},
        action = {}
    }
}

function _M.init(options)
    options = options or {}
    if options.account then _M.set_account(options.account) end
    if options.theme then theme.set(options.theme) end
    _M.setup_event_listeners()
    state.initialized = true
    return true
end

function _M.set_account(account)
    state.account = account
    sidebar.set_account(account)
end

function _M.set_folder_counts(counts)
    sidebar.update_folder_counts(counts or {})
end

function _M.setup_event_listeners()
    sidebar.on_folder_selected(function(folder_id)
        for _, callback in ipairs(state.listeners.folder_changed) do
            callback(folder_id)
        end
    end)

    sidebar.on_action(function(action)
        if action == "settings" then _M.show_settings()
        elseif action == "theme" then _M.toggle_theme()
        elseif action == "logout" then
            for _, callback in ipairs(state.listeners.action) do
                callback("logout")
            end
        end
    end)

    maillist.on_email_selected(function(email)
        if email then mailview.set_email(email) end
        for _, callback in ipairs(state.listeners.email_selected) do
            callback(email)
        end
    end)

    maillist.on_email_action(function(action, ...)
        for _, callback in ipairs(state.listeners.action) do
            callback(action, ...)
        end
    end)

    mailview.on_action(function(action, ...)
        for _, callback in ipairs(state.listeners.action) do
            callback(action, ...)
        end
    end)
end

function _M.on_folder_changed(callback)
    table.insert(state.listeners.folder_changed, callback)
end

function _M.on_email_selected(callback)
    table.insert(state.listeners.email_selected, callback)
end

function _M.on_action(callback)
    table.insert(state.listeners.action, callback)
end

function _M.toggle_theme()
    local current = theme.get_name()
    if current == "light" then theme.set("dark")
    else theme.set("light") end
end

function _M.set_theme(name) return theme.set(name) end
function _M.get_theme() return theme.get_name() end

function _M.load_emails(folder_id, emails)
    sidebar.set_current_folder(folder_id)
    maillist.set_emails(emails or {})
    mailview.clear()
end

function _M.get_current_folder()
    return sidebar.get_current_folder()
end

function _M.get_selected_email()
    return maillist.get_current_email()
end

function _M.render()
    local t = theme.get_current()
    local html = {}
    local function css(key) return t[key] or "#000000" end

    table.insert(html, [[<!DOCTYPE html>
<html>
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>汐源邮箱</title>
    <style>
        * { margin: 0; padding: 0; box-sizing: border-box; }
        html, body { height: 100%; overflow: hidden; }
        body {
            font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
            background: ]])
    table.insert(html, css("bg_primary"))
    table.insert(html, [[;
            color: ]])
    table.insert(html, css("text_primary"))
    table.insert(html, [[;
        }
        .app-container { display: flex; height: 100vh; }
        .main-content { flex: 1; display: flex; overflow: hidden; }
        .mail-list-container { width: 400px; min-width: 300px; max-width: 600px; border-right: 1px solid ]])
    table.insert(html, css("border"))
    table.insert(html, [[; }
        .mail-view-container { flex: 1; overflow: hidden; }
    </style>
</head>
<body>
    <div class="app-container">
        <div class="sidebar-container">
            ]])
    table.insert(html, sidebar.render())
    table.insert(html, [[
        </div>
        <div class="main-content">
            <div class="mail-list-container">
                ]])
    table.insert(html, maillist.render())
    table.insert(html, [[
            </div>
            <div class="mail-view-container">
                ]])
    table.insert(html, mailview.render())
    table.insert(html, [[
            </div>
        </div>
    </div>
    <script>
        document.addEventListener('DOMContentLoaded', function() {
            // Folder clicks
            document.querySelectorAll('.folder-item').forEach(function(item) {
                item.addEventListener('click', function() {
                    var folderId = this.getAttribute('data-folder');
                    if (window.luaCallback && folderId) {
                        window.luaCallback('folder_selected', folderId);
                    }
                });
            });

            // Email clicks
            document.querySelectorAll('.mail-item').forEach(function(item) {
                item.addEventListener('click', function(e) {
                    if (e.target.classList.contains('mail-checkbox') ||
                        e.target.classList.contains('star-btn')) return;
                    var emailId = this.getAttribute('data-email-id');
                    if (window.luaCallback && emailId) {
                        window.luaCallback('email_selected', emailId);
                    }
                });
            });

            // Checkbox
            document.querySelectorAll('.mail-checkbox').forEach(function(cb) {
                cb.addEventListener('change', function() {
                    var id = this.closest('.mail-item').getAttribute('data-email-id');
                    if (window.luaCallback) {
                        window.luaCallback('email_toggle', id, this.checked);
                    }
                });
            });

            // Star button
            document.querySelectorAll('.star-btn').forEach(function(btn) {
                btn.addEventListener('click', function(e) {
                    e.stopPropagation();
                    var id = this.getAttribute('data-email-id');
                    if (window.luaCallback) {
                        window.luaCallback('email_star', id);
                    }
                });
            });

            // Footer buttons
            document.querySelectorAll('.footer-btn').forEach(function(btn) {
                btn.addEventListener('click', function() {
                    var action = this.getAttribute('data-action');
                    if (window.luaCallback && action) {
                        window.luaCallback('footer_action', action);
                    }
                });
            });

            // Decrypt button
            var decryptBtn = document.getElementById('decrypt-btn');
            if (decryptBtn) {
                decryptBtn.addEventListener('click', function() {
                    var key = document.getElementById('decrypt-key').value;
                    if (window.luaCallback && key) {
                        window.luaCallback('decrypt', key);
                    }
                });
            }
        });
    </script>
</body>
</html>]])

    return table.concat(html, "")
end

return _M

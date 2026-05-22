// dict.rs — 词典存储与加载
// 全局状态通过 super::get_state() 访问

use mlua::{Lua, Result as LuaResult, Value};
use std::fs;

/// ext.spell.init(dict_dir, language) → bool
pub fn init(_lua: &Lua, (dict_dir, language): (String, String)) -> LuaResult<Value> {
    let state = super::get_state();
    let mut s = state.write().unwrap();
    s.dict_dir = dict_dir.clone();
    s.language = language.clone();
    s.dictionary.clear();
    s.user_words.clear();

    // 1. 加载内置基础词表
    let basic = get_builtin_words(&language);
    s.dictionary.extend(basic);

    // 2. 尝试加载 .dic 文件
    let dict_path = format!("{}/{}.dic", dict_dir, language);
    if let Ok(contents) = fs::read_to_string(&dict_path) {
        for line in contents.lines() {
            let word = line.trim();
            if !word.is_empty() && !word.starts_with('#') {
                s.dictionary.insert(word.to_lowercase());
            }
        }
    }

    // 3. 加载用户词典
    let user_path = format!("{}/user.dic", dict_dir);
    if let Ok(contents) = fs::read_to_string(&user_path) {
        for line in contents.lines() {
            let word = line.trim();
            if !word.is_empty() && !word.starts_with('#') {
                let w = word.to_lowercase();
                s.user_words.insert(w.clone());
                s.dictionary.insert(w);
            }
        }
    }

    Ok(Value::Boolean(true))
}

fn get_builtin_words(language: &str) -> Vec<String> {
    let common: Vec<&str> = vec![
        "hello", "world", "the", "be", "to", "of", "and", "a", "in", "that", "have", "i",
        "it", "for", "not", "on", "with", "he", "as", "you", "do", "at",
        "this", "but", "his", "by", "from", "they", "we", "say", "her", "she",
        "or", "an", "will", "my", "one", "all", "would", "there", "their", "what",
        "so", "up", "out", "if", "about", "who", "get", "which", "go", "me",
        "when", "make", "can", "like", "time", "no", "just", "him", "know", "take",
        "people", "into", "year", "your", "good", "some", "could", "them", "see", "other",
        "than", "then", "now", "look", "only", "come", "its", "over", "think", "also",
        "back", "after", "use", "two", "how", "our", "work", "first", "well", "way",
        "even", "new", "want", "because", "any", "these", "give", "day", "most", "us",
        "is", "are", "was", "were", "been", "being", "has", "had", "having", "does", "did",
        "done", "doing", "should", "could", "would", "may", "might", "must", "shall", "can",
        "please", "thank", "thanks", "sorry", "help", "need", "needs", "yes", "no", "ok",
        "okay", "great", "nice", "best", "better", "worse", "worst", "very", "really",
        "true", "false", "right", "wrong", "correct", "incorrect", "left", "down",
        "here", "there", "where", "when", "why", "how", "who", "whom", "whose", "which", "what",
        "email", "mail", "message", "send", "receive", "inbox", "sent", "draft", "trash",
        "attachment", "forward", "reply", "subject", "body", "cc", "bcc", "from",
        "account", "contact", "address", "folder", "label", "filter", "signature",
        "compose", "attach", "schedule", "reminder", "archive", "spam", "important",
        "read", "unread", "starred", "unstarred", "flagged", "unflagged", "priority",
        "recipient", "sender", "header", "thread", "conversation", "drafts", "junk",
        "outbox", "urgent", "normal", "low", "high",
        "http", "https", "ftp", "smtp", "imap", "pop3", "tcp", "ip", "dns", "url",
        "server", "client", "database", "query", "search", "filter", "sort", "page",
        "api", "json", "xml", "html", "css", "javascript", "lua", "python", "java",
        "config", "setting", "option", "preference", "profile", "sync",
        "encrypt", "decrypt", "signature", "certificate", "password", "authenticate",
        "cpu", "gpu", "ram", "rom", "ssd", "hdd", "usb", "hdmi",
        "wifi", "bluetooth", "ethernet", "lan", "wan", "vpn", "proxy", "cache", "cookie",
        "click", "open", "close", "save", "delete", "edit", "create", "update", "remove",
        "login", "logout", "register", "subscribe", "unsubscribe", "upload", "download",
        "refresh", "reload", "navigate", "select", "choose", "submit", "cancel", "confirm",
        "check", "uncheck", "enable", "disable", "show", "hide", "start", "stop", "pause",
        "reset", "retry", "skip", "copy", "cut", "paste", "undo", "redo", "share", "print",
        "file", "folder", "document", "image", "video", "audio", "text", "content",
        "data", "information", "report", "list", "table", "chart", "graph", "view",
        "menu", "button", "link", "icon", "window", "dialog", "panel", "sidebar",
        "toolbar", "header", "footer", "section", "column", "row", "cell", "form",
        "name", "date", "time", "size", "type", "path", "status", "code", "key", "value",
        "test", "testing", "tested", "tests",
        "user", "users", "admin", "administrator", "guest", "owner",
        "system", "network", "internet", "web", "browser", "desktop", "mobile",
        "word", "words", "page", "pages", "line", "lines", "char", "chars",
        "letter", "letters", "number", "numbers", "digit", "digits",
        "well-known", "wellknown",
    ];

    let lang_prefix = language.split('_').next().unwrap_or("en");
    if lang_prefix == "zh" {
        return vec![
            "的", "了", "在", "是", "我", "有", "和", "就", "不", "人",
            "邮件", "收件箱", "发件箱", "草稿箱", "垃圾箱", "附件", "主题",
            "正文", "发送", "接收", "回复", "转发", "删除", "标记", "搜索",
        ]
        .into_iter()
        .map(|s| s.to_string())
        .collect();
    }

    common.into_iter().map(|s| s.to_string()).collect()
}

/// ext.spell.has_word(word) → bool
pub fn has_word(_lua: &Lua, word: String) -> LuaResult<Value> {
    let state = super::get_state();
    let s = state.read().unwrap();
    Ok(Value::Boolean(s.dictionary.contains(&word.to_lowercase())))
}

/// ext.spell.add_word(word)
pub fn add_word(_lua: &Lua, word: String) -> LuaResult<Value> {
    let state = super::get_state();
    let mut s = state.write().unwrap();
    let w = word.to_lowercase();
    s.user_words.insert(w.clone());
    s.dictionary.insert(w);
    Ok(Value::Boolean(true))
}

/// ext.spell.remove_word(word)
pub fn remove_word(_lua: &Lua, word: String) -> LuaResult<Value> {
    let state = super::get_state();
    let mut s = state.write().unwrap();
    let w = word.to_lowercase();
    s.user_words.remove(&w);
    s.dictionary.remove(&w);
    Ok(Value::Boolean(true))
}

/// ext.spell.set_language(lang)
pub fn set_language(_lua: &Lua, lang: String) -> LuaResult<Value> {
    let state = super::get_state();
    let mut s = state.write().unwrap();
    s.language = lang;
    Ok(Value::Boolean(true))
}

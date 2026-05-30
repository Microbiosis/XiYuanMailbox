// template/mod.rs — 轻量级 Mustache-like 模板引擎
//
// 语法:
//   {{var}}            — 变量替换（支持 dot-path: user.name）
//   {{#if var}}...{{/if}} — 条件块（falsy: false/0/""/null/空数组）
//   {{#if var}}...{{else}}...{{/if}} — 条件 + 否则分支
//   {{#each arr}}...{{/each}} — 迭代数组，块内 {{.}} 代表当前元素
//   {{#each arr}}{{@index}} {{@key}} {{/each}} — 索引/键元变量
//   {{>partial}}       — 局部模板包含（从注册表查找）
//   {{{var}}}          — 原始 HTML（不转义）
//   {{!-- comment --}} — 注释（不输出）

use serde_json::Value;
use std::collections::HashMap;

/// 模板上下文 — 变量名到 JSON 值的映射
pub type Context = HashMap<String, Value>;

/// 局部模板注册表
pub type Partials = HashMap<String, String>;

/// 渲染模板，返回结果字符串
pub fn render(template: &str, ctx: &Context) -> Result<String, String> {
    render_with_partials(template, ctx, &Partials::new())
}

/// 带局部模板的渲染
pub fn render_with_partials(
    template: &str,
    ctx: &Context,
    partials: &Partials,
) -> Result<String, String> {
    let chars: Vec<char> = template.chars().collect();
    let mut pos = 0;
    let mut output = String::new();
    render_block(&chars, &mut pos, ctx, partials, &mut output)?;
    Ok(output)
}

// ═══════════════════════════════════════
// 核心渲染
// ═══════════════════════════════════════

/// 递归渲染块
fn render_block(
    chars: &[char],
    pos: &mut usize,
    ctx: &Context,
    partials: &Partials,
    output: &mut String,
) -> Result<(), String> {
    while *pos < chars.len() {
        if !at_open(chars, *pos) {
            output.push(chars[*pos]);
            *pos += 1;
            continue;
        }
        *pos += 2; // 跳过 {{

        // 注释 {{!-- ... --}}
        if starts_with(chars, *pos, &['!', '-', '-']) {
            skip_comment_end(chars, pos);
            continue;
        }

        // 原始 HTML {{{var}}}
        if *pos < chars.len() && chars[*pos] == '{' {
            *pos += 1;
            let name = read_ident(chars, pos);
            // 跳过 }}}（三个 }：原始块关闭符）
            consume_close(chars, pos);
            // 消费第三个 }
            if *pos < chars.len() && chars[*pos] == '}' {
                *pos += 1;
            }
            if let Some(val) = resolve_path(&name, ctx) {
                output.push_str(&value_to_string(val));
            }
            continue;
        }

        // 读取标签内容直到 }}
        let tag = read_until_close(chars, pos);
        // pos 现在停在 }} 之前，consumed_close 会跳过 }}
        consume_close(chars, pos);

        let trimmed = tag.trim();

        // {{#if var}} ... {{else}} ... {{/if}}
        if let Some(rest) = trimmed.strip_prefix("#if ") {
            let var_name = rest.trim();
            let truthy = is_truthy(resolve_path(var_name, ctx));
            let (if_body, else_body) = extract_block_with_else(chars, pos, "if")?;
            if truthy {
                render_str(&if_body, ctx, partials, output)?;
            } else if let Some(else_body) = else_body {
                render_str(&else_body, ctx, partials, output)?;
            }
            continue;
        }

        // {{#each arr}} ... {{else}} ... {{/each}}
        if let Some(rest) = trimmed.strip_prefix("#each ") {
            let var_name = rest.trim();
            let (each_body, else_body) = extract_block_with_else(chars, pos, "each")?;

            match resolve_path(var_name, ctx) {
                Some(Value::Array(arr)) => {
                    if arr.is_empty() {
                        if let Some(ref eb) = else_body {
                            render_str(eb, ctx, partials, output)?;
                        }
                    } else {
                        for (i, item) in arr.iter().enumerate() {
                            let mut item_ctx = ctx.clone();
                            // {{.}} → resolve_path(".") → split('.') → ["",""] → ctx[""]
                            item_ctx.insert(String::new(), item.clone());
                            item_ctx.insert("@index".to_string(), Value::Number(i.into()));
                            if let Value::Object(map) = item {
                                for (k, v) in map {
                                    item_ctx.insert(k.clone(), v.clone());
                                }
                            }
                            render_str(&each_body, &item_ctx, partials, output)?;
                        }
                    }
                }
                Some(Value::Object(map)) => {
                    for (k, v) in map {
                        let mut item_ctx = ctx.clone();
                        item_ctx.insert(String::new(), v.clone());
                        item_ctx.insert("@key".to_string(), Value::String(k.clone()));
                        render_str(&each_body, &item_ctx, partials, output)?;
                    }
                }
                _ => {
                    if let Some(ref eb) = else_body {
                        render_str(eb, ctx, partials, output)?;
                    }
                }
            }
            continue;
        }

        // {{>partial_name}}
        if let Some(name) = trimmed.strip_prefix('>') {
            let partial_name = name.trim();
            if let Some(partial_tmpl) = partials.get(partial_name) {
                render_str(partial_tmpl, ctx, partials, output)?;
            } else {
                output.push_str(&format!("{{{{>{} 未注册}}}}", partial_name));
            }
            continue;
        }

        // 普通变量 {{var}}
        if let Some(val) = resolve_path(trimmed, ctx) {
            output.push_str(&html_escape(&value_to_string(val)));
        }
    }
    Ok(())
}

/// 对字符串模板执行完整渲染（辅助入口）
fn render_str(
    template: &str,
    ctx: &Context,
    partials: &Partials,
    output: &mut String,
) -> Result<(), String> {
    let chars: Vec<char> = template.chars().collect();
    let mut pos = 0;
    render_block(&chars, &mut pos, ctx, partials, output)
}

// ═══════════════════════════════════════
// 块提取：扫描 pos.. 找到匹配的 {{/tag}}，在 {{else}} 处分割
// ═══════════════════════════════════════

/// 扫描从 pos 开始的字符，提取 {{#tag}}...{{else}}...{{/tag}} 的 if-body 和 else-body。
/// 返回 (if_body, else_body)。pos 移动到 {{/tag}} 之后。
fn extract_block_with_else(
    chars: &[char],
    pos: &mut usize,
    tag: &str,
) -> Result<(String, Option<String>), String> {
    let mut depth = 1u32;
    let mut content = String::new();
    let mut p = *pos;
    let mut else_split: Option<usize> = None; // else 在 content 中的字节偏移

    while p < chars.len() {
        if at_open(chars, p) {
            p += 2;
            let inner = read_until_close(chars, &mut p);
            consume_close(chars, &mut p);
            let trimmed = inner.trim();

            if trimmed == format!("#{tag}") {
                // 嵌套同名开标签
                depth += 1;
                content.push_str("{{");
                content.push_str(&inner);
                content.push_str("}}");
            } else if trimmed == format!("/{tag}") {
                depth -= 1;
                if depth == 0 {
                    *pos = p;
                    // 拆分 if-body / else-body
                    if let Some(split_byte) = else_split {
                        let if_body = &content[..split_byte];
                        let else_body = &content[split_byte + "{{else}}".len()..];
                        return Ok((if_body.to_string(), Some(else_body.to_string())));
                    }
                    return Ok((content, None));
                }
                content.push_str("{{");
                content.push_str(&inner);
                content.push_str("}}");
            } else if trimmed == "else" && depth == 1 && else_split.is_none() {
                // 根层级的 {{else}}，记录位置但不 push 到 content
                else_split = Some(content.len());
                // 推入占位符以保持 content 长度一致（稍后被切分）
                content.push_str("{{else}}");
            } else {
                content.push_str("{{");
                content.push_str(&inner);
                content.push_str("}}");
            }
        } else {
            content.push(chars[p]);
            p += 1;
        }
    }
    Err(format!("未闭合的块: {{{{#{tag}}}}}"))
}

// ═══════════════════════════════════════
// 词法工具函数
// ═══════════════════════════════════════

/// 检查 chars[pos..] 是否以 {{ 开头
fn at_open(chars: &[char], pos: usize) -> bool {
    pos + 1 < chars.len() && chars[pos] == '{' && chars[pos + 1] == '{'
}

/// 检查 chars[pos..] 是否以指定前缀开头
fn starts_with(chars: &[char], pos: usize, prefix: &[char]) -> bool {
    if pos + prefix.len() > chars.len() {
        return false;
    }
    for (i, &c) in prefix.iter().enumerate() {
        if chars[pos + i] != c {
            return false;
        }
    }
    true
}

/// 从 pos 开始读取标识符（字母/数字/下划线/点/@）
fn read_ident(chars: &[char], pos: &mut usize) -> String {
    let mut s = String::new();
    while *pos < chars.len() {
        let c = chars[*pos];
        if c.is_alphanumeric() || c == '_' || c == '.' || c == '@' {
            s.push(c);
            *pos += 1;
        } else {
            break;
        }
    }
    s
}

/// 从 pos 读取内容直到遇到 }}，返回内容（不包含 }}），pos 停在 }} 之前
fn read_until_close(chars: &[char], pos: &mut usize) -> String {
    let mut s = String::new();
    while *pos < chars.len() {
        // 检查是否到达 }}
        if *pos + 1 <= chars.len() && chars[*pos] == '}' {
            // 检查下一个字符是否也是 }
            if *pos + 1 < chars.len() && chars[*pos + 1] == '}' {
                return s;
            }
            // 只有一个 }，不是关闭标签
        }
        s.push(chars[*pos]);
        *pos += 1;
    }
    s
}

/// 消费 }} 分隔符（pos 停在 }} 之前时，跳过这两个字符）
fn consume_close(chars: &[char], pos: &mut usize) {
    if *pos + 1 < chars.len() && chars[*pos] == '}' && chars[*pos + 1] == '}' {
        *pos += 2;
    }
}

/// 跳过注释 {{!-- ... --}}，pos 在 {{!-- 之后
fn skip_comment_end(chars: &[char], pos: &mut usize) {
    while *pos + 3 < chars.len() {
        if chars[*pos] == '-' && chars[*pos + 1] == '-' && chars[*pos + 2] == '}' {
            *pos += 3;
            // --}} 中还有一个 } 需要消费（总共 --}}）
            // 实际上 --}} 是 4 个字符：- - } }
            // 我们已经跳过了前 3 个（- - }），现在消费最后一个 }
            if *pos < chars.len() && chars[*pos] == '}' {
                *pos += 1;
            }
            return;
        }
        *pos += 1;
    }
}

// ═══════════════════════════════════════
// 值解析
// ═══════════════════════════════════════

/// 解析 dot-path 变量（支持 user.name, items.0, @index, . 等）
fn resolve_path<'a>(path: &str, ctx: &'a Context) -> Option<&'a Value> {
    // "." 代表当前迭代元素，映射到 ctx[""]
    if path == "." {
        return ctx.get("");
    }
    let parts: Vec<&str> = path.split('.').collect();
    let mut current = ctx.get(parts[0])?;

    for part in &parts[1..] {
        current = match current {
            Value::Object(map) => map.get(*part)?,
            Value::Array(arr) => {
                if let Ok(idx) = part.parse::<usize>() {
                    arr.get(idx)?
                } else {
                    return None;
                }
            }
            _ => return None,
        };
    }
    Some(current)
}

/// 判断值是否为 truthy
fn is_truthy(val: Option<&Value>) -> bool {
    match val {
        None => false,
        Some(Value::Null) => false,
        Some(Value::Bool(b)) => *b,
        Some(Value::Number(n)) => n.as_f64().unwrap_or(0.0) != 0.0,
        Some(Value::String(s)) => !s.is_empty(),
        Some(Value::Array(a)) => !a.is_empty(),
        Some(Value::Object(_)) => true,
    }
}

/// 值转字符串（原始内容）
fn value_to_string(val: &Value) -> String {
    match val {
        Value::String(s) => s.clone(),
        Value::Number(n) => n.to_string(),
        Value::Bool(b) => b.to_string(),
        Value::Null => String::new(),
        Value::Array(_) | Value::Object(_) => serde_json::to_string(val).unwrap_or_default(),
    }
}

/// HTML 转义
fn html_escape(s: &str) -> String {
    s.replace('&', "&amp;")
        .replace('<', "&lt;")
        .replace('>', "&gt;")
        .replace('"', "&quot;")
        .replace('\'', "&#x27;")
}

// ═══════════════════════════════════════
// 向后兼容：保留旧辅助函数
// ═══════════════════════════════════════

pub fn read_identifier(chars: &[char], pos: &mut usize) -> String {
    read_ident(chars, pos)
}

pub fn extract_block(
    _template: &str,
    chars: &[char],
    pos: &mut usize,
    key: &str,
) -> Result<String, String> {
    let (body, _) = extract_block_with_else(chars, pos, key)?;
    Ok(body)
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    #[test]
    fn test_simple_variable() {
        let mut ctx = Context::new();
        ctx.insert("name".to_string(), json!("汐源"));
        assert_eq!(render("你好 {{name}}", &ctx).unwrap(), "你好 汐源");
    }

    #[test]
    fn test_dot_path() {
        let mut ctx = Context::new();
        ctx.insert("user".to_string(), json!({"name": "Alice"}));
        assert_eq!(render("{{user.name}}", &ctx).unwrap(), "Alice");
    }

    #[test]
    fn test_html_escape() {
        let mut ctx = Context::new();
        ctx.insert("msg".to_string(), json!("<script>alert(1)</script>"));
        assert_eq!(
            render("{{msg}}", &ctx).unwrap(),
            "&lt;script&gt;alert(1)&lt;/script&gt;"
        );
    }

    #[test]
    fn test_raw_html() {
        let mut ctx = Context::new();
        ctx.insert("html".to_string(), json!("<b>bold</b>"));
        assert_eq!(render("{{{html}}}", &ctx).unwrap(), "<b>bold</b>");
    }

    #[test]
    fn test_if_true() {
        let mut ctx = Context::new();
        ctx.insert("show".to_string(), json!(true));
        assert_eq!(
            render("{{#if show}}可见{{/if}}", &ctx).unwrap(),
            "可见"
        );
    }

    #[test]
    fn test_if_false() {
        let mut ctx = Context::new();
        ctx.insert("show".to_string(), json!(false));
        assert_eq!(
            render("{{#if show}}可见{{/if}}隐藏", &ctx).unwrap(),
            "隐藏"
        );
    }

    #[test]
    fn test_if_else() {
        let mut ctx = Context::new();
        ctx.insert("vip".to_string(), json!(false));
        assert_eq!(
            render("{{#if vip}}VIP{{else}}普通{{/if}}", &ctx).unwrap(),
            "普通"
        );
    }

    #[test]
    fn test_if_else_true_branch() {
        let mut ctx = Context::new();
        ctx.insert("vip".to_string(), json!(true));
        assert_eq!(
            render("{{#if vip}}VIP{{else}}普通{{/if}}", &ctx).unwrap(),
            "VIP"
        );
    }

    #[test]
    fn test_each_array() {
        let mut ctx = Context::new();
        ctx.insert("items".to_string(), json!(["A", "B", "C"]));
        assert_eq!(
            render("{{#each items}}{{.}} {{/each}}", &ctx).unwrap(),
            "A B C "
        );
    }

    #[test]
    fn test_each_with_index() {
        let mut ctx = Context::new();
        ctx.insert("items".to_string(), json!(["X", "Y"]));
        assert_eq!(
            render("{{#each items}}{{@index}}:{{.}} {{/each}}", &ctx).unwrap(),
            "0:X 1:Y "
        );
    }

    #[test]
    fn test_each_object() {
        let mut ctx = Context::new();
        ctx.insert(
            "config".to_string(),
            json!({"host": "smtp.example.com", "port": "587"}),
        );
        let result = render("{{#each config}}{{@key}}={{.}} {{/each}}", &ctx).unwrap();
        assert!(result.contains("host=smtp.example.com"));
        assert!(result.contains("port=587"));
    }

    #[test]
    fn test_each_empty() {
        let mut ctx = Context::new();
        ctx.insert("items".to_string(), json!([]));
        assert_eq!(
            render("{{#each items}}{{.}}{{else}}空{{/each}}", &ctx).unwrap(),
            "空"
        );
    }

    #[test]
    fn test_partials() {
        let mut ctx = Context::new();
        ctx.insert("name".to_string(), json!("test"));
        let mut partials = Partials::new();
        partials.insert("header".to_string(), "Hi {{name}}!".to_string());
        assert_eq!(
            render_with_partials("{{>header}}", &ctx, &partials).unwrap(),
            "Hi test!"
        );
    }

    #[test]
    fn test_missing_variable() {
        let ctx = Context::new();
        assert_eq!(render("{{missing}}", &ctx).unwrap(), "");
    }

    #[test]
    fn test_comment() {
        let ctx = Context::new();
        assert_eq!(
            render("before{{!-- this is comment --}}after", &ctx).unwrap(),
            "beforeafter"
        );
    }

    #[test]
    fn test_complex_template() {
        let mut ctx = Context::new();
        ctx.insert("title".to_string(), json!("收件箱"));
        ctx.insert(
            "mails".to_string(),
            json!([
                {"from": "Alice", "subject": "Hi"},
                {"from": "Bob", "subject": "Re: Hi"}
            ]),
        );
        let result = render(
            "<h1>{{title}}</h1><ul>{{#each mails}}<li>{{from}}: {{subject}}</li>{{/each}}</ul>",
            &ctx,
        )
        .unwrap();
        assert!(result.contains("<h1>收件箱</h1>"));
        assert!(result.contains("<li>Alice: Hi</li>"));
        assert!(result.contains("<li>Bob: Re: Hi</li>"));
    }
}

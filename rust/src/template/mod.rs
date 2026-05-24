// template/mod.rs — 轻量级模板引擎 (Lua ext.template.*)
// V3.5.2: 替代 Lua XiYuanTemplateEngine + 4子模块 (~1600行)
// 支持 {{var}} {{#block}} {{/block}} {{>partial}} 语法

use mlua::{Lua, Result as LuaResult, Table, Value};
use std::collections::HashMap;

/// 渲染模板
fn render(lua: &Lua, (template, data, options): (String, Table, Option<Table>)) -> LuaResult<Value> {
    let auto_escape = options.as_ref()
        .and_then(|o| o.get::<bool>("auto_escape").ok())
        .unwrap_or(true);
    let partials: HashMap<String, String> = options.as_ref()
        .and_then(|o| o.get::<Table>("partials").ok())
        .map(|p| {
            let mut map = HashMap::new();
            for pair in p.pairs::<String, String>() {
                if let Ok((k, v)) = pair { map.insert(k, v); }
            }
            map
        })
        .unwrap_or_default();

    let result = render_template(&template, &data, auto_escape, &partials, lua)
        .map_err(|e| mlua::Error::external(e))?;
    Ok(Value::String(lua.create_string(&result)?))
}

fn render_template(
    template: &str,
    data: &Table,
    auto_escape: bool,
    partials: &HashMap<String, String>,
    lua: &Lua,
) -> Result<String, String> {
    let mut output = String::with_capacity(template.len());
    let mut pos = 0usize;
    let chars: Vec<char> = template.chars().collect();
    let len = chars.len();

    while pos < len {
        // 查找 {{
        if pos + 1 < len && chars[pos] == '{' && chars[pos + 1] == '{' {
            let start = pos + 2;
            pos = start;
            // 检查是否是块标记 {{#...}} 或 {{/...}} 或 {{>...}}
            if pos < len && chars[pos] == '#' {
                // 块开始 {{#key}}...{{/key}}
                pos += 1;
                let key = read_identifier(&chars, &mut pos);
                skip_close(&chars, &mut pos);
                let block_content = extract_block(template, &chars, &mut pos, &key)?;
                let sub_data: Option<Table> = data.get(key.as_str()).ok().flatten();
                if let Some(sub) = sub_data {
                    if is_list(&sub) {
                        for i in 1i64.. {
                            let item: Option<Table> = sub.get(i).map_err(|e| e.to_string())?;
                            match item {
                                Some(t) => {
                                    let rendered = render_template(&block_content, &t, auto_escape, partials, lua)?;
                                    output.push_str(&rendered);
                                }
                                None => break,
                            }
                        }
                    } else {
                        let rendered = render_template(&block_content, &sub, auto_escape, partials, lua)?;
                        output.push_str(&rendered);
                    }
                }
            } else if pos < len && chars[pos] == '>' {
                // 部分模板 {{>name}}
                pos += 1;
                let name = read_identifier(&chars, &mut pos);
                skip_close(&chars, &mut pos);
                if let Some(partial) = partials.get(&name) {
                    let rendered = render_template(partial, data, auto_escape, partials, lua)?;
                    output.push_str(&rendered);
                }
            } else if pos < len && chars[pos] == '/' {
                // 块结束（由 extract_block 处理，这里跳过到 }}
                while pos < len && !(chars[pos] == '}' && pos + 1 < len && chars[pos + 1] == '}') {
                    pos += 1;
                }
                if pos + 1 < len { pos += 2; }
            } else {
                // 普通变量 {{var}} 或 {{}} (空变量 = 当前项)
                let key = read_identifier(&chars, &mut pos);
                skip_close(&chars, &mut pos);
                let val: Value = if key.is_empty() {
                    data.get::<Value>(1).unwrap_or(Value::Nil)
                } else {
                    data.get(key.as_str()).unwrap_or(Value::Nil)
                };
                let s = value_to_string(&val, auto_escape);
                output.push_str(&s);
            }
        } else {
            output.push(chars[pos]);
            pos += 1;
        }
    }
    Ok(output)
}

fn read_identifier(chars: &[char], pos: &mut usize) -> String {
    let mut s = String::new();
    while *pos < chars.len() {
        let c = chars[*pos];
        if c.is_alphanumeric() || c == '_' || c == '.' {
            s.push(c);
            *pos += 1;
        } else {
            break;
        }
    }
    s.trim().to_string()
}

fn skip_close(chars: &[char], pos: &mut usize) {
    while *pos < chars.len() {
        if chars[*pos] == '}' && *pos + 1 < chars.len() && chars[*pos + 1] == '}' {
            *pos += 2;
            break;
        }
        *pos += 1;
    }
}

fn extract_block(
    _template: &str,
    chars: &[char],
    pos: &mut usize,
    key: &str,
) -> Result<String, String> {
    let mut content = String::new();
    let close_tag = format!("{{{{/{}}}}}", key);
    let mut _depth = 1u32;
    while *pos < chars.len() {
        if *pos + close_tag.len() <= chars.len() {
            let slice: String = chars[*pos..].iter().take(close_tag.len()).collect();
            if slice == close_tag {
                *pos += close_tag.len();
                return Ok(content);
            }
            // 检测嵌套块（同名）
            let open_tag = format!("{{{{#{}}}}}", key);
            if slice == open_tag {
                _depth += 1;
            }
        }
        content.push(chars[*pos]);
        *pos += 1;
    }
    Err(format!("未闭合的模板块: {{#{key}}}"))
}

fn is_list(tbl: &Table) -> bool {
    tbl.len().unwrap_or(0) > 0
}

fn value_to_string(v: &Value, auto_escape: bool) -> String {
    match v {
        Value::Nil => String::new(),
        Value::Boolean(b) => b.to_string(),
        Value::Integer(n) => n.to_string(),
        Value::Number(n) => n.to_string(),
        Value::String(s) => {
            let s = s.to_str().map(|bs| bs.to_string()).unwrap_or_default();
            if auto_escape {
                s.replace('&', "&amp;")
                    .replace('<', "&lt;")
                    .replace('>', "&gt;")
            } else {
                s.to_string()
            }
        }
        _ => String::new(),
    }
}

/// 简单字符串模板（仅变量替换，无块支持）
fn render_simple(lua: &Lua, (template, data): (String, Table)) -> LuaResult<Value> {
    let result = template
        .replace("{{", "\x00")
        .replace("}}", "\x01");
    let mut output = String::new();
    let mut in_var = false;
    let mut var_name = String::new();
    for ch in result.chars() {
        match ch {
            '\x00' => { in_var = true; var_name.clear(); }
            '\x01' => {
                if in_var {
                    let key = var_name.trim();
                    let val: Value = data.get(key).unwrap_or(Value::Nil);
                    output.push_str(&value_to_string(&val, false));
                    in_var = false;
                }
            }
            _ if in_var => var_name.push(ch),
            _ => output.push(ch),
        }
    }
    Ok(Value::String(lua.create_string(&output)?))
}

// ═══════════════════════════════════════
// 模块注册
// ═══════════════════════════════════════

pub fn create_module(lua: &Lua) -> LuaResult<Table> {
    let m = lua.create_table()?;
    m.set("render", lua.create_function(render)?)?;
    m.set("render_simple", lua.create_function(render_simple)?)?;
    Ok(m)
}

#[cfg(test)]
mod tests {
    use super::*;
    use mlua::Lua;

    #[test]
    fn render_simple_variable() {
        let lua = Lua::new();
        let m = create_module(&lua).unwrap();
        lua.globals().set("tpl", m).unwrap();
        lua.load(r#"
            local data = {name="World", count=42}
            local result = tpl.render_simple("Hello {{name}}! Count: {{count}}", data)
            assert(result == "Hello World! Count: 42", "got: " .. result)
        "#).exec().unwrap();
    }

    #[test]
    fn render_block_list() {
        let lua = Lua::new();
        let m = create_module(&lua).unwrap();
        lua.globals().set("tpl", m).unwrap();
        lua.load(r#"
            local ctx = {items={{"A"},{"B"},{"C"}}}
            local result = tpl.render("{{#items}}[{{}}]{{/items}}", ctx)
            assert(result == "[A][B][C]", "got: " .. result)
        "#).exec().unwrap();
    }

    #[test]
    fn render_with_auto_escape() {
        let lua = Lua::new();
        let m = create_module(&lua).unwrap();
        lua.globals().set("tpl", m).unwrap();
        lua.load(r#"
            local data = {html="<script>alert('xss')</script>"}
            local result = tpl.render("<div>{{html}}</div>", data)
            assert(string.find(result, "&lt;script&gt;") ~= nil, "got: " .. result)
        "#).exec().unwrap();
    }
}

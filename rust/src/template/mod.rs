// template/mod.rs — 轻量级模板引擎
// 纯 Rust 辅助函数。
// 支持 {{var}} {{#block}} {{/block}} {{>partial}} 语法

// ═══════════════════════════════════════
// 纯 Rust 辅助函数
// ═══════════════════════════════════════

pub fn read_identifier(chars: &[char], pos: &mut usize) -> String {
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

pub fn skip_close(chars: &[char], pos: &mut usize) {
    while *pos < chars.len() {
        if chars[*pos] == '}' && *pos + 1 < chars.len() && chars[*pos + 1] == '}' {
            *pos += 2;
            break;
        }
        *pos += 1;
    }
}

pub fn extract_block(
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

// matcher.rs — 条件评估

use super::Condition;
use mlua::Table;

pub fn evaluate_condition(cond: &Condition, mail: &Table) -> bool {
    let value = get_field_value(mail, &cond.field, cond.header.as_deref());
    match cond.operator.as_str() {
        "contains" => value.to_lowercase().contains(&cond.value.to_lowercase()),
        "not_contains" => !value.to_lowercase().contains(&cond.value.to_lowercase()),
        "equals" => value.eq_ignore_ascii_case(&cond.value),
        "not_equals" => !value.eq_ignore_ascii_case(&cond.value),
        "starts_with" => value.starts_with(&cond.value),
        "ends_with" => value.ends_with(&cond.value),
        "matches_regex" => wildcard_match(&value, &cond.value),
        "not_matches_regex" => !wildcard_match(&value, &cond.value),
        "gt" => compare_num(&value, &cond.value) == std::cmp::Ordering::Greater,
        "lt" => compare_num(&value, &cond.value) == std::cmp::Ordering::Less,
        "gte" => compare_num(&value, &cond.value).is_ge(),
        "lte" => compare_num(&value, &cond.value).is_le(),
        "between" => eval_between(&value, &cond.value),
        "in_list" => cond
            .value
            .split(',')
            .any(|v| v.trim().eq_ignore_ascii_case(&value)),
        "not_in_list" => !cond
            .value
            .split(',')
            .any(|v| v.trim().eq_ignore_ascii_case(&value)),
        "is_true" => value == "true" || value == "1",
        "is_false" => value == "false" || value == "0" || value.is_empty(),
        "exists" => !value.is_empty(),
        "not_exists" => value.is_empty(),
        _ => false,
    }
}

fn get_field_value(mail: &Table, field: &str, header: Option<&str>) -> String {
    match field {
        "from" | "to" | "cc" | "bcc" | "subject" | "body" | "body_plain" | "body_html"
        | "folder" | "priority" | "label" => mail.get::<String>(field).unwrap_or_default(),
        "size" | "attachment_count" => mail
            .get::<i64>(field)
            .map(|n| n.to_string())
            .unwrap_or_default(),
        "has_attachment" => {
            let b: bool = mail.get(field).unwrap_or(false);
            b.to_string()
        }
        "flags" | "attachment_names" => {
            if let Ok(tbl) = mail.get::<Table>(field) {
                let mut parts = Vec::new();
                for i in 1i64.. {
                    if let Ok(v) = tbl.get::<String>(i) {
                        parts.push(v);
                    } else {
                        break;
                    }
                }
                parts.join(",")
            } else {
                String::new()
            }
        }
        "header" => header
            .map(|h| mail.get::<String>(h).unwrap_or_default())
            .unwrap_or_default(),
        "date" | "date_received" => mail
            .get::<i64>(field)
            .map(|n| n.to_string())
            .unwrap_or_default(),
        _ => mail.get::<String>(field).unwrap_or_default(),
    }
}

pub fn compare_num(a: &str, b: &str) -> std::cmp::Ordering {
    let na: f64 = a.parse().unwrap_or(0.0);
    let nb: f64 = b.parse().unwrap_or(0.0);
    na.partial_cmp(&nb).unwrap_or(std::cmp::Ordering::Equal)
}

pub fn eval_between(value: &str, range: &str) -> bool {
    let parts: Vec<&str> = range.split(',').collect();
    if parts.len() != 2 {
        return false;
    }
    let nv: f64 = value.parse().unwrap_or(0.0);
    let lo: f64 = parts[0].trim().parse().unwrap_or(f64::MIN);
    let hi: f64 = parts[1].trim().parse().unwrap_or(f64::MAX);
    nv >= lo && nv <= hi
}

pub fn wildcard_match(text: &str, pattern: &str) -> bool {
    let text = text.to_lowercase();
    let pattern = pattern.to_lowercase();
    let tb = text.as_bytes();
    let pb = pattern.as_bytes();
    let mut ti = 0usize;
    let mut pi = 0usize;
    let mut star: Option<usize> = None;
    let mut match_pos = 0usize;
    while ti < tb.len() {
        if pi < pb.len() && pb[pi] == b'*' {
            star = Some(pi);
            match_pos = ti;
            pi += 1;
        } else if pi < pb.len() && (tb[ti] == pb[pi]) {
            ti += 1;
            pi += 1;
        } else if let Some(s) = star {
            pi = s + 1;
            match_pos += 1;
            ti = match_pos;
        } else {
            return false;
        }
    }
    while pi < pb.len() && pb[pi] == b'*' {
        pi += 1;
    }
    pi == pb.len()
}

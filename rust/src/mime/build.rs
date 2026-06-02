// mime/build.rs — MIME 消息组装
// 纯 Rust MIME 消息组装。

use std::time::{SystemTime, UNIX_EPOCH};

// ═══════════════════════════════════════
// 纯 Rust API
// ═══════════════════════════════════════

pub fn is_leap(y: i64) -> bool {
    (y % 4 == 0 && y % 100 != 0) || (y % 400 == 0)
}

/// RFC 2822 日期格式化
pub fn mime_format_date(timestamp: Option<i64>) -> String {
    let ts = timestamp.unwrap_or_else(|| {
        SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .unwrap_or_default()
            .as_secs() as i64
    });
    let days = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];
    let months = [
        "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec",
    ];

    let secs_day = ts % 86400;
    let days_since_epoch = ts / 86400;
    let day_of_week = ((days_since_epoch + 4) % 7) as usize;
    let hour = (secs_day / 3600) as u32;
    let min = ((secs_day % 3600) / 60) as u32;
    let sec = (secs_day % 60) as u32;

    let mut y = 1970i64;
    let mut remaining = days_since_epoch;
    loop {
        let days_in_year = if is_leap(y) { 366 } else { 365 };
        if remaining < days_in_year {
            break;
        }
        remaining -= days_in_year;
        y += 1;
    }
    let month_lengths = if is_leap(y) {
        [31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
    } else {
        [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
    };
    let mut m = 0usize;
    while m < 12 && remaining >= month_lengths[m] as i64 {
        remaining -= month_lengths[m] as i64;
        m += 1;
    }
    let d = remaining + 1;

    format!(
        "{}, {} {} {} {:02}:{:02}:{:02} +0000",
        days[day_of_week], d, months[m], y, hour, min, sec
    )
}

/// MIME 写入单个 part（纯 Rust）
pub fn mime_write_part(
    lines: &mut Vec<String>,
    boundary: &str,
    content_type: &str,
    charset: &str,
    content: &str,
    filename: Option<&str>,
) {
    lines.push(format!("--{boundary}"));
    lines.push(format!("Content-Type: {content_type}; charset={charset}"));
    if let Some(fn_) = filename {
        lines.push(format!(
            "Content-Disposition: attachment; filename=\"{fn_}\""
        ));
    }
    let encoding = if content.as_bytes().iter().any(|&b| !(32..=127).contains(&b)) {
        "base64"
    } else {
        "7bit"
    };
    lines.push(format!("Content-Transfer-Encoding: {encoding}"));
    lines.push(String::new());
    if encoding == "base64" {
        lines.push(crate::encoding::base64_encode(content.as_bytes()));
    } else {
        lines.push(content.to_string());
    }
    lines.push(String::new());
}

/// 格式化 content-type 字符串
pub fn mime_format_content_type(
    mime_type: &str,
    subtype: &str,
    params: &[(String, String)],
) -> String {
    let mut result = format!("{mime_type}/{subtype}");
    for (k, v) in params {
        if v.contains(|c: char| !c.is_ascii_alphanumeric() && c != '-' && c != '_' && c != '.') {
            result.push_str(&format!("; {k}=\"{}\"", v.replace('"', "\\\"")));
        } else {
            result.push_str(&format!("; {k}={v}"));
        }
    }
    result
}

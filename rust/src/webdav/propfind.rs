// PROPFIND 响应解析

#[derive(Debug, Clone)]
pub struct WebDavEntry {
    pub name: String,
    pub is_directory: bool,
    pub size: u64,
    pub modified: Option<String>,
}

pub(crate) fn parse_propfind(xml: &[u8]) -> Result<Vec<WebDavEntry>, String> {
    let text = String::from_utf8_lossy(xml);
    let mut entries = Vec::new();

    let mut pos = 0usize;
    while let Some(start) = text[pos..].find("<d:response>") {
        let s = pos + start;
        let e = text[s..]
            .find("</d:response>")
            .map(|i| s + i + "</d:response>".len())
            .unwrap_or(text.len());

        let fragment = &text[s..e];
        let name = extract_xml(fragment, "d:href").unwrap_or_default();
        let is_dir = fragment.contains("<d:collection/>") || fragment.contains("<d:collection />");
        let size: u64 = extract_xml(fragment, "d:getcontentlength")
            .and_then(|s| s.parse().ok())
            .unwrap_or(0);
        let modified = extract_xml(fragment, "d:getlastmodified");

        if !name.is_empty() {
            entries.push(WebDavEntry {
                name: name.trim_matches('/').to_string(),
                is_directory: is_dir,
                size,
                modified,
            });
        }

        pos = e;
    }

    Ok(entries)
}

fn extract_xml(xml: &str, tag: &str) -> Option<String> {
    let open = format!("<{tag}>");
    let close = format!("</{tag}>");
    let start = xml.find(&open)? + open.len();
    let end = xml[start..].find(&close)? + start;
    Some(xml[start..end].to_string())
}

// ═══════════════════════════════════════════════════════════
// 测试
// ═══════════════════════════════════════════════════════════

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_parse_propfind() {
        let xml = br#"<?xml version="1.0"?>
<d:multistatus xmlns:d="DAV:">
  <d:response>
    <d:href>/remote.php/webdav/plugins/</d:href>
    <d:propstat>
      <d:prop>
        <d:resourcetype><d:collection/></d:resourcetype>
      </d:prop>
    </d:propstat>
  </d:response>
  <d:response>
    <d:href>/remote.php/webdav/plugins/test.lua</d:href>
    <d:propstat>
      <d:prop>
        <d:getcontentlength>1024</d:getcontentlength>
        <d:getlastmodified>Mon, 09 May 2026 12:00:00 GMT</d:getlastmodified>
      </d:prop>
    </d:propstat>
  </d:response>
</d:multistatus>"#;

        let entries = parse_propfind(xml).unwrap();
        assert_eq!(entries.len(), 2);
        assert_eq!(entries[0].name, "remote.php/webdav/plugins");
        assert!(entries[0].is_directory);
        assert_eq!(entries[1].name, "remote.php/webdav/plugins/test.lua");
        assert!(!entries[1].is_directory);
        assert_eq!(entries[1].size, 1024);
    }
}

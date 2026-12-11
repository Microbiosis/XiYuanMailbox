// api/template.rs — 模板引擎 API

/// 渲染模板
///
/// template: 模板字符串，支持 {{var}} {{#if}} {{#each}} {{>partial}} 语法
/// context_json: 变量上下文 JSON 字符串（如 {"name":"Alice","items":["A","B"]}）
/// partials_json: 局部模板注册表 JSON（如 {"header":"<h1>{{title}}</h1>"}）
pub fn api_template_render(
    template: String,
    context_json: String,
    partials_json: Option<String>,
) -> anyhow::Result<String> {
    let ctx: crate::template::Context = serde_json::from_str(&context_json)
        .map_err(|e| anyhow::anyhow!("context JSON 解析失败: {e}"))?;
    let partials: crate::template::Partials = match partials_json {
        Some(s) => {
            serde_json::from_str(&s).map_err(|e| anyhow::anyhow!("partials JSON 解析失败: {e}"))?
        }
        None => crate::template::Partials::new(),
    };
    crate::template::render_with_partials(&template, &ctx, &partials)
        .map_err(|e| anyhow::anyhow!("模板渲染失败: {e}"))
}

/// 验证模板语法（不执行渲染）
pub fn api_template_validate(template: String) -> anyhow::Result<bool> {
    let ctx = crate::template::Context::new();
    crate::template::render(&template, &ctx).map_err(|e| anyhow::anyhow!("模板语法错误: {e}"))?;
    Ok(true)
}

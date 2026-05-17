// api/canvas.rs — 像素画布 API

pub fn api_canvas_create(name: String, width: u32, height: u32) -> anyhow::Result<u64> {
    crate::canvas::global_canvas()
        .create(&name, width, height)
        .map_err(|e| anyhow::anyhow!("{e}"))
}

pub fn api_canvas_destroy(name: String) -> anyhow::Result<()> {
    let mgr = crate::canvas::global_canvas();
    if mgr.get(&name).is_none() {
        return Err(anyhow::anyhow!("画板不存在: {name}"));
    }
    mgr.destroy(&name);
    Ok(())
}

pub fn api_canvas_flush(name: String) -> anyhow::Result<()> {
    let buf = crate::canvas::global_canvas()
        .get(&name)
        .ok_or_else(|| anyhow::anyhow!("画板不存在: {name}"))?;
    let mut guard = buf.lock().map_err(|e| anyhow::anyhow!("画板锁: {e}"))?;
    guard.flush();
    Ok(())
}

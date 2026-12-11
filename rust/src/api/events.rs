// api/events.rs — 事件总线 API

/// 事件推送流 — frb 将此 StreamSink 映射为 Dart `Stream<Uint8List>`。
///
/// Flutter 端通过 `apiEventStream().listen(...)` 消费事件，
/// 无需定时轮询。线程通过 blocking_recv 阻塞等待新事件，
/// Sink 关闭（Flutter 取消订阅）时自动退出。
pub fn api_event_stream(s: crate::frb_generated::StreamSink<Vec<u8>>) {
    let mut rx = crate::event_bus::subscribe();
    std::thread::spawn(move || {
        loop {
            match rx.blocking_recv() {
                Ok(event) => {
                    let json = serde_json::to_vec(&event).unwrap_or_default();
                    if s.add(json).is_err() {
                        break; // Sink 已关闭
                    }
                }
                Err(tokio::sync::broadcast::error::RecvError::Closed) => break,
                Err(tokio::sync::broadcast::error::RecvError::Lagged(n)) => {
                    let resync = crate::event_bus::Event::FullResync {
                        lost_count: n,
                        reason: format!("broadcast lagged {} events", n),
                    };
                    let json = serde_json::to_vec(&resync).unwrap_or_default();
                    if s.add(json).is_err() {
                        break;
                    }
                }
            }
        }
    });
}

/// 发布事件 — event_type 白名单校验 + payload 合法性校验
pub fn api_event_publish(event_type: String, payload_json: String) -> anyhow::Result<bool> {
    if !crate::event_bus::Event::is_valid_event_type(&event_type) {
        return Err(anyhow::anyhow!("未知事件类型: {}", event_type));
    }
    // 校验 payload 为合法 JSON（防止结构注入）
    let payload: serde_json::Value = serde_json::from_str(&payload_json)
        .map_err(|e| anyhow::anyhow!("payload_json 不是有效 JSON: {e}"))?;

    let full_json = serde_json::json!({
        "type": event_type,
        "data": payload,
    });
    let event: crate::event_bus::Event = serde_json::from_value(full_json)?;
    crate::event_bus::publish(event);
    Ok(true)
}

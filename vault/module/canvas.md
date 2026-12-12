# canvas

> 最后核对：2026-12-12（依据：`rust/src/canvas.rs`、`rust/src/api/canvas.rs`）

> 双缓冲像素画板 + 零拷贝 FFI

## 文件

- `rust/src/canvas.rs` (416 行) — 双缓冲 PixelBuffer + CanvasManager + FFI 导出

## 核心结构

```rust
pub struct Pixel { r: u8, g: u8, b: u8, a: u8 }

pub struct PixelBuffer {
    width: u32, height: u32,
    front: Vec<u8>,              // 前端缓冲（Flutter 读取）
    back: Vec<u8>,               // 后端缓冲（Rust 写入）
    dirty: AtomicBool,           // 后端有未同步写入
    locked_for_read: AtomicBool, // Flutter 读取期间跳过 flush
}

pub struct CanvasManager {
    canvases: RwLock<HashMap<String, Arc<Mutex<PixelBuffer>>>>,
    next_texture_id: AtomicU64,
}
```

## 双缓冲机制

- **后端缓冲**：Rust API 写入
- **前端缓冲**：Flutter Texture 读取（GPU 纹理，零拷贝）
- **flush()**：原子交换前后缓冲区，消除撕裂

## Rust API (纯 Rust)

通过 flutter_rust_bridge 暴露给 Flutter（`rust/src/api/canvas.rs`：`api_canvas_create` / `api_canvas_destroy` / `api_canvas_flush`）。原先的 `canvas_lua.rs` 已移除。

## FFI 导出（dart:ffi 零拷贝）

```rust
xiyuan_canvas_lock(name_ptr, out_width, out_height, out_len) → *const u8
xiyuan_canvas_unlock(name_ptr) → bool
xiyuan_canvas_size(name_ptr, out_width, out_height) → bool
```

Flutter 通过 TextureRegistry 映射前端缓冲区指针为 GPU 纹理，完全消除 CPU 侧拷贝。

## 全局状态

`LazyLock<CanvasManager>` — 全局画板管理器单例（`static CANVAS_MGR`）

## 关联

- [[PixelCanvas]] — Flutter 侧组件

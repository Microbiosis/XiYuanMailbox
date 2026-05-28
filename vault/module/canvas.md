# canvas

> 双缓冲像素画板 + 零拷贝 FFI

## 文件

- `canvas.rs` (399 行) — 双缓冲 PixelBuffer + CanvasManager + FFI 导出

## 核心结构

```rust
pub struct Pixel { r: u8, g: u8, b: u8, a: u8 }
pub struct PixelBuffer { width, height, front: Vec<u8>, back: Vec<u8>, dirty: AtomicBool }
pub struct CanvasManager { canvases: RwLock<HashMap<String, Arc<Mutex<PixelBuffer>>>> }
```

## 双缓冲机制

- **后端缓冲**：Rust API 写入
- **前端缓冲**：Flutter Texture 读取（GPU 纹理，零拷贝）
- **flush()**：原子交换前后缓冲区，消除撕裂

## Rust API (纯 Rust)

通过 flutter_rust_bridge 暴露给 Flutter，原先的 `canvas_lua.rs` 已移除。

## FFI 导出（dart:ffi 零拷贝）

```rust
xiyuan_canvas_lock(name, out_w, out_h, out_len) → *const u8
xiyuan_canvas_unlock(name) → bool
xiyuan_canvas_size(name, out_w, out_h) → bool
```

Flutter 通过 TextureRegistry 映射前端缓冲区指针为 GPU 纹理，完全消除 CPU 侧拷贝。

## 全局状态

`OnceLock<CanvasManager>` — 全局画板管理器单例

## 关联

- [[PixelCanvas]] — Flutter 侧组件

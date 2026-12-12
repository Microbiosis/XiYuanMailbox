# PixelCanvas

> 像素画板 Widget (双缓冲渲染)

> 最后核对：2026-12-12（依据：flutter/lib/widgets/pixel_canvas.dart、rust/src/canvas.rs、rust/src/api/canvas.rs）

## 文件

`flutter/lib/widgets/pixel_canvas.dart`

## 架构

```
Rust: PixelBuffer::fill_rect(x, y, w, h, pixel) / set_pixel_rgb(x, y, r, g, b)
Rust: PixelBuffer::flush() — 原子交换前后缓冲
Dart: CanvasFactory.flush("chart") → 触发 repaint
```

经 FRB 暴露给 Dart 的只有三个：`api_canvas_create(name, width, height)`、`api_canvas_destroy(name)`、`api_canvas_flush(name)`（`rust/src/api/canvas.rs`）；画板生命周期由 `canvas::global_canvas()`（`CanvasManager`）管理。像素数据的零拷贝路径走 Rust 侧 C FFI `xiyuan_canvas_lock` / `xiyuan_canvas_unlock`。

像素数据绝不通过 frb 传输 (2MB+/帧会卡死 UI)。当前: CustomPainter 占位渲染。生产: TextureRegistry + Texture widget (GPU 零拷贝)。

## PixelCanvas (StatefulWidget)

| 属性 | 类型 | 说明 |
|------|------|------|
| textureId | int | 纹理 ID |
| canvasName | String | 画板名称 |
| width | double | 宽度 |
| height | double | 高度 |
| fps | double? | 帧率 (可选, 1-60) |

### 行为

- 设置 fps 时自动创建 Timer.periodic 调用 CanvasFactory.flush()
- 使用 CustomPaint + _CanvasPlaceholderPainter 渲染占位内容
- 占位内容: 棋盘格背景 + 画板信息 + 角落标记 + 活动帧指示器

## CanvasFactory (静态)

| 方法 | 说明 |
|------|------|
| create(name, width, height, fps?) | 创建命名画板, 返回 PixelCanvas |
| destroy(name) | 销毁画板 |
| flush(name) | 刷新画板 (交换前后缓冲) |

## 关联

- [[bridge-api]] — apiCanvasCreate, apiCanvasDestroy, apiCanvasFlush

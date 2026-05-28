# PixelCanvas

> 像素画板 Widget (双缓冲渲染)

## 文件

`flutter/lib/widgets/pixel_canvas.dart`

## 架构

```
Rust: painter.fill_rect("chart", x, y, w, h, r, g, b)
Rust: painter.flush("chart")
Dart: CanvasFactory.flush("chart") → 触发 repaint
```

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

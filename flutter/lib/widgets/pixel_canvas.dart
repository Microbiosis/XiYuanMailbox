/// pixel_canvas.dart — 像素画板渲染
///
/// 架构原则（防踩坑）：
///   - 像素数据绝不通过 frb/MethodChannel 传输（2MB+/帧会卡死 UI）
///   - 当前：CustomPainter 占位渲染（开发期可视化）
///   - 生产：TextureRegistry + Texture widget（GPU 零拷贝）
///     Rust 侧已完成: xiyuan_canvas_lock/unlock C FFI（返回 RGBA 指针）
///     Flutter 侧待做: 平台 TextureRegistry 注册 + native 纹理绑定
///   - CanvasFactory 通过 frb 仅传 textureId (u64)，不传像素数据
///
/// 工作流:
///   Rust: canvas_api.fill_rect("chart", x, y, w, h, r, g, b)
///   Rust: canvas_api.flush("chart")
///   Dart: CanvasFactory.flush("chart") → 触发 repaint
library;

import 'dart:async';
import 'package:flutter/material.dart';
import '../bridge/api/canvas.dart';

/// 像素画板 Widget
///
/// 当前使用 CustomPainter 做占位渲染（棋盘格 + 纹理 ID）。
/// 生产环境升级为 Texture(textureId: id) 实现零拷贝。
class PixelCanvas extends StatefulWidget {
  final int textureId;
  final String canvasName;
  final double width;
  final double height;
  final double? fps;

  const PixelCanvas({
    super.key,
    required this.textureId,
    required this.canvasName,
    required this.width,
    required this.height,
    this.fps,
  });

  @override
  State<PixelCanvas> createState() => _PixelCanvasState();
}

class _PixelCanvasState extends State<PixelCanvas>
    with SingleTickerProviderStateMixin {
  Timer? _ticker;
  int _frameCount = 0;

  @override
  void initState() {
    super.initState();
    if (widget.fps != null && widget.fps! > 0 && widget.fps! <= 60) {
      _ticker = Timer.periodic(
        Duration(microseconds: (1000000 / widget.fps!).round()),
        (_) {
          // 通知 Rust 交换前后缓冲
          CanvasFactory.flush(widget.canvasName);
          if (mounted) {
            setState(() => _frameCount++);
          }
        },
      );
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.width,
      height: widget.height,
      child: CustomPaint(
        size: Size(widget.width, widget.height),
        painter: _CanvasPlaceholderPainter(
          textureId: widget.textureId,
          canvasName: widget.canvasName,
          frame: _frameCount,
        ),
      ),
    );
  }
}

/// 占位 Painter — 开发期可视化画板状态
///
/// 生产环境替换为:
///   Texture(textureId: widget.textureId)
///   前提: 平台 TextureRegistry 已通过 native 插件注册纹理
class _CanvasPlaceholderPainter extends CustomPainter {
  final int textureId;
  final String canvasName;
  final int frame;

  _CanvasPlaceholderPainter({
    required this.textureId,
    required this.canvasName,
    required this.frame,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 背景
    final bgPaint = Paint()..color = const Color(0xFFF0F0F0);
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), bgPaint);

    // 棋盘格（表示像素画板区域）
    final gridPaint =
        Paint()
          ..color = const Color(0xFFE0E0E0)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.5;
    const gridSize = 20.0;
    for (double x = 0; x < w; x += gridSize) {
      canvas.drawLine(Offset(x, 0), Offset(x, h), gridPaint);
    }
    for (double y = 0; y < h; y += gridSize) {
      canvas.drawLine(Offset(0, y), Offset(w, y), gridPaint);
    }

    // 边框
    final borderPaint =
        Paint()
          ..color = const Color(0xFFBDBDBD)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5;
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), borderPaint);

    // 活动帧指示器（右上角闪烁点）
    if (frame % 2 == 0) {
      final dotPaint = Paint()..color = const Color(0xFF4CAF50);
      canvas.drawCircle(const Offset(12, 12), 4, dotPaint);
    }

    // 画板信息
    final tp = TextPainter(
      text: TextSpan(
        text: 'Canvas: $canvasName\n',
        style: const TextStyle(color: Color(0xFF757575), fontSize: 11),
        children: [
          TextSpan(
            text: 'Texture #$textureId  ${w.toInt()}×${h.toInt()}',
            style: const TextStyle(color: Color(0xFF9E9E9E), fontSize: 10),
          ),
        ],
      ),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
    );
    tp.layout(maxWidth: w - 20);
    tp.paint(canvas, Offset((w - tp.width) / 2, (h - tp.height) / 2));

    // 角落标记
    final cornerPaint =
        Paint()
          ..color = const Color(0xFF1A73E8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0;
    // 左上
    canvas.drawLine(const Offset(4, 4), const Offset(4, 12), cornerPaint);
    canvas.drawLine(const Offset(4, 4), const Offset(12, 4), cornerPaint);
    // 右上
    canvas.drawLine(Offset(w - 4, 4), Offset(w - 4, 12), cornerPaint);
    canvas.drawLine(Offset(w - 4, 4), Offset(w - 12, 4), cornerPaint);
    // 左下
    canvas.drawLine(Offset(4, h - 4), Offset(4, h - 12), cornerPaint);
    canvas.drawLine(Offset(4, h - 4), Offset(12, h - 4), cornerPaint);
    // 右下
    canvas.drawLine(Offset(w - 4, h - 4), Offset(w - 4, h - 12), cornerPaint);
    canvas.drawLine(Offset(w - 4, h - 4), Offset(w - 12, h - 4), cornerPaint);
  }

  @override
  bool shouldRepaint(_CanvasPlaceholderPainter oldDelegate) {
    return frame != oldDelegate.frame;
  }
}

/// 画板工厂 — 通过 frb API 管理 Rust 画板生命周期
///
/// frb 仅传输 textureId (u64)，不传像素数据。
/// 像素数据的零拷贝路径通过 Rust 侧 C FFI (xiyuan_canvas_lock) 实现，
/// Flutter 侧通过 TextureRegistry 对接（待平台插件）。
class CanvasFactory {
  /// 创建命名画板，返回可嵌入 Widget 树的 PixelCanvas
  static Future<PixelCanvas> create({
    required String name,
    required double width,
    required double height,
    double? fps,
  }) async {
    final textureId = await apiCanvasCreate(
      name: name,
      width: width.round(),
      height: height.round(),
    );

    return PixelCanvas(
      textureId: textureId.toInt(),
      canvasName: name,
      width: width,
      height: height,
      fps: fps,
    );
  }

  /// 销毁画板
  static Future<void> destroy(String name) async {
    apiCanvasDestroy(name: name);
  }

  /// 刷新画板（交换前后缓冲）
  static Future<void> flush(String name) async {
    apiCanvasFlush(name: name);
  }
}

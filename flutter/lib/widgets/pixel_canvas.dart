/// pixel_canvas.dart — Flutter Texture 零拷贝像素渲染
///
/// 通过 Flutter 原生 Texture widget 直接读取 Rust GPU 纹理。
/// 像素数据从不进入 Dart 层（内存中只有 GPU 纹理句柄）。
///
/// 工作流:
///   Lua: painter.fill_rect("chart", ...)
///   Lua: painter.flush("chart")              ← 原子交换前后缓冲
///   Rust: 前端缓冲 → GPU 纹理上传
///   Flutter: Texture(textureId: id)          ← 零拷贝读取

import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Flutter→Rust 纹理注册通道
const _channel = MethodChannel('xiyuan.canvas');

/// 像素画板 Widget — 通过 Texture 零拷贝显示 Rust 画板
class PixelCanvas extends StatefulWidget {
  final int textureId;
  final double width;
  final double height;
  final double? fps; // null = 不自动刷新, 60 = 60fps 动画

  const PixelCanvas({
    super.key,
    required this.textureId,
    required this.width,
    required this.height,
    this.fps,
  });

  @override
  State<PixelCanvas> createState() => _PixelCanvasState();
}

class _PixelCanvasState extends State<PixelCanvas> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    if (widget.fps != null && widget.fps! > 0) {
      _ticker = Timer.periodic(
        Duration(microseconds: (1000000 / widget.fps!).round()),
        (_) => setState(() {}), // 触发重绘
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
      child: Texture(textureId: widget.textureId),
    );
  }
}

/// 静态方法 — 创建 Rust 画板并返回 PixelCanvas
///
/// 示例:
///   final canvas = await PixelCanvas.create(name: 'heatmap', w: 800, h: 600, fps: 30);
///   // Lua 侧: painter.fill_rect('heatmap', ...)  painter.flush('heatmap')
class CanvasFactory {
  /// 创建命名画板，返回可嵌入 Widget 树的 PixelCanvas
  static Future<PixelCanvas> create({
    required String name,
    required double width,
    required double height,
    double? fps,
  }) async {
    final textureId = await _channel.invokeMethod<int>('createCanvas', {
      'name': name,
      'width': width.round(),
      'height': height.round(),
    });

    if (textureId == null) {
      throw Exception('Failed to create canvas: $name');
    }

    return PixelCanvas(
      textureId: textureId,
      width: width,
      height: height,
      fps: fps,
    );
  }

  /// 销毁画板
  static Future<void> destroy(String name) async {
    await _channel.invokeMethod('destroyCanvas', {'name': name});
  }
}

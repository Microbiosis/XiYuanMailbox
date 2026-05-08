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
///
/// V3.4.0 P4: CanvasFactory 改用 frb API 管理画板生命周期。
///   Texture widget 部分待平台通道（MethodChannel）就绪后激活。
library;

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../bridge/api.dart';

/// Flutter→Rust 纹理注册通道（预留，Texture widget 就绪后启用）
// ignore: unused_element
const _channel = MethodChannel('xiyuan.canvas');

/// 像素画板 Widget — 通过 Texture 零拷贝显示 Rust 画板
class PixelCanvas extends StatefulWidget {
  final int textureId;
  final double width;
  final double height;
  final double? fps;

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
        (_) => setState(() {}),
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
    // 当前使用占位容器，Texture widget 待平台通道就绪后替换
    return SizedBox(
      width: widget.width,
      height: widget.height,
      child: Container(
        color: Colors.grey.shade100,
        child: const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.brush, size: 48, color: Colors.grey),
              SizedBox(height: 8),
              Text('画板就绪', style: TextStyle(color: Colors.grey)),
            ],
          ),
        ),
      ),
    );
    // 就绪后替换为: Texture(textureId: widget.textureId)
  }
}

/// 画板工厂 — 通过 frb API 管理 Rust 画板生命周期
class CanvasFactory {
  /// 创建命名画板，返回可嵌入 Widget 树的 PixelCanvas
  static Future<PixelCanvas> create({
    required String name,
    required double width,
    required double height,
    double? fps,
  }) async {
    // 通过 frb API 创建画板（替代 MethodChannel）
    final textureId = await apiCanvasCreate(
      name: name,
      width: width.round(),
      height: height.round(),
    );

    return PixelCanvas(
      textureId: textureId.toInt(),
      width: width,
      height: height,
      fps: fps,
    );
  }

  /// 销毁画板
  static Future<void> destroy(String name) async {
    apiCanvasDestroy(name: name);
  }

  /// 刷新画板（交换双缓冲）
  static Future<void> flush(String name) async {
    apiCanvasFlush(name: name);
  }
}

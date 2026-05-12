package com.xiyuan.mailbox

import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        // flutter_rust_bridge 通过 dart:ffi 自动加载 libxiyuan_core.so
        // System.loadLibrary 确保原生库在 Dart FFI 调用前就位
        try {
            System.loadLibrary("xiyuan_core")
        } catch (_: UnsatisfiedLinkError) {
            // 开发阶段可能尚未交叉编译 .so，静默降级
        }
        super.onCreate(savedInstanceState)
    }
}

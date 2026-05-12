# XiYuan Mailbox ProGuard Rules
# 保持 Rust FFI 符号不被混淆

# flutter_rust_bridge
-keep class com.xiyuan.mailbox.** { *; }
-dontwarn com.xiyuan.mailbox.**

# Rust JNI
-keep class rust.** { *; }
-keepclassmembers class rust.** { *; }

# mlua / Lua 5.5 (vendored)
-keep class mlua.** { *; }

# Flutter
-keep class io.flutter.** { *; }
-dontwarn io.flutter.**

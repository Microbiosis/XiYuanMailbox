// build.rs — 查找系统 Lua 5.5 头文件和库（仅 module 模式需要）
//
// bundled（默认）：mlua/vendored 编译期静态链接 Lua，无需系统库
// module：作为动态库由宿主机 Lua 5.5 加载，需查找系统头文件和库

use std::env;
use std::path::PathBuf;

fn main() {
    // bundled 模式：mlua 内嵌编译 Lua，不需要系统库
    // 仅当未启用 bundled 时才搜索系统 Lua
    if cfg!(feature = "bundled") {
        // mlua-sys 自行编译 Lua，我们无需额外链接
        return;
    }

    // 优先通过环境变量指定
    if env::var("LUA_INC").is_ok() && env::var("LUA_LIB").is_ok() {
        println!("cargo:rerun-if-env-changed=LUA_INC");
        println!("cargo:rerun-if-env-changed=LUA_LIB");
        return;
    }

    // 尝试 pkg-config
    for name in &["lua5.5", "lua-5.5", "lua5.4", "lua-5.4", "lua"] {
        if pkg_config::probe_library(name).is_ok() {
            println!("cargo:rustc-cfg=found_lua_via_pkgconfig");
            return;
        }
    }

    // 手动搜索常见路径
    let candidates = &[
        "/usr/include/lua5.5",
        "/usr/include/lua",
        "/usr/local/include/lua",
        "/opt/homebrew/include/lua",
        "/usr/local/opt/lua/include/lua",
    ];

    for path in candidates {
        let header = PathBuf::from(path).join("lua.h");
        if header.exists() {
            println!(
                "cargo:rustc-link-search=native={}",
                path.replace("/include/", "/lib/")
            );
            println!("cargo:rustc-link-lib=lua");
            println!("cargo:include={}", path);
            return;
        }
    }

    // Windows: 尝试默认链接
    let target = env::var("TARGET").unwrap_or_default();
    if target.contains("windows") {
        println!("cargo:rustc-link-lib=lua55");
    } else {
        println!("cargo:rustc-link-lib=lua5.5");
    }
    println!("cargo:warning=Lua 5.5 头文件未自动检测到");
    println!("cargo:warning=请设置环境变量 LUA_INC 和 LUA_LIB");
    println!("cargo:warning=或安装 Lua 5.5 开发包:");
    println!("cargo:warning=  Ubuntu: sudo apt install liblua5.5-dev");
    println!("cargo:warning=  macOS:  brew install lua");
    println!("cargo:warning=  Termux: pkg install lua");
}

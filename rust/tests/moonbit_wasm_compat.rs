// tests/moonbit_wasm_compat.rs — MoonBit WASM 兼容性验证
//
// 验证目标：
//   1. wasmtime 可加载 MoonBit WASM
//   2. plugin_main 签名匹配
//   3. 宿主函数可调用
//   4. 固定偏移量内存协议：插件写 → 宿主读

use std::path::PathBuf;

fn test_wasm_path() -> PathBuf {
    let manifest_dir = env!("CARGO_MANIFEST_DIR");
    PathBuf::from(manifest_dir)
        .parent()
        .unwrap()
        .join("sdk")
        .join("_build")
        .join("wasm")
        .join("debug")
        .join("build")
        .join("xiyuan_plugin_sdk.wasm")
}

#[test]
fn moonbit_memory_protocol() {
    use wasmtime::*;

    let wasm_path = test_wasm_path();
    if !wasm_path.exists() {
        eprintln!("跳过: WASM 文件不存在: {}", wasm_path.display());
        return;
    }

    let wasm_bytes = std::fs::read(&wasm_path).expect("读取 WASM");
    let engine = Engine::default();
    let module = Module::from_binary(&engine, &wasm_bytes).expect("编译 WASM");

    // 打印导出
    println!("导出:");
    for export in module.exports() {
        match export.ty() {
            ExternType::Func(f) => {
                let p: Vec<_> = f.params().collect();
                let r: Vec<_> = f.results().collect();
                println!("  {} : func({:?}) -> {:?}", export.name(), p, r);
            }
            ExternType::Memory(_) => println!("  {} : memory", export.name()),
            _ => {}
        }
    }

    // 注册宿主函数
    let mut linker = Linker::<()>::new(&engine);
    linker
        .func_wrap("env", "util_now_ms", || -> i64 {
            std::time::SystemTime::now()
                .duration_since(std::time::UNIX_EPOCH)
                .unwrap()
                .as_millis() as i64
        })
        .unwrap();

    let mut store = Store::new(&engine, ());
    let instance = linker.instantiate(&mut store, &module).unwrap();

    // 调用 plugin_main(0, 0)
    let plugin_main = instance
        .get_typed_func::<(i32, i32), i32>(&mut store, "plugin_main")
        .unwrap();
    let written = plugin_main.call(&mut store, (0, 0)).unwrap();
    println!("plugin_main 返回: {written} (写入字节数)");

    // 读取协议头：0x100 = 输出地址, 0x104 = 输出长度
    let memory = instance
        .get_memory(&mut store, "memory")
        .expect("获取 memory");
    let mem_data = memory.data(&store);

    let out_addr = i32::from_le_bytes([
        mem_data[0x100],
        mem_data[0x101],
        mem_data[0x102],
        mem_data[0x103],
    ]);
    let out_len = i32::from_le_bytes([
        mem_data[0x104],
        mem_data[0x105],
        mem_data[0x106],
        mem_data[0x107],
    ]);

    println!("协议头: 输出地址=0x{out_addr:X}, 长度={out_len}");

    if out_addr > 0 && out_len > 0 {
        let start = out_addr as usize;
        let end = start + out_len as usize;
        if end <= mem_data.len() {
            let msg = std::str::from_utf8(&mem_data[start..end]).unwrap_or("<invalid utf8>");
            println!("插件输出: \"{msg}\"");
            assert_eq!(msg, "Hello from MoonBit plugin!");
            println!("✓ 固定偏移量内存协议验证通过！");
        }
    }

    assert!(written > 0, "应写入字节数 > 0");
}

#[test]
fn moonbit_inspect_exports() {
    use wasmtime::*;

    let wasm_path = test_wasm_path();
    if !wasm_path.exists() {
        eprintln!("跳过");
        return;
    }
    let wasm_bytes = std::fs::read(&wasm_path).unwrap();
    let engine = Engine::default();
    let module = Module::from_binary(&engine, &wasm_bytes).unwrap();

    println!("导出:");
    for export in module.exports() {
        match export.ty() {
            ExternType::Func(f) => {
                let p: Vec<_> = f.params().collect();
                let r: Vec<_> = f.results().collect();
                println!("  {} : func({:?}) -> {:?}", export.name(), p, r);
            }
            ExternType::Memory(_) => println!("  {} : memory", export.name()),
            _ => {}
        }
    }
    println!("导入:");
    for import in module.imports() {
        println!("  {}.{}", import.module(), import.name());
    }
}

// patch_memory_export.rs — 给 WASM 模块补导出 memory
//
// 用法: rustc patch_memory_export.rs -o patch_wasm && ./patch_wasm input.wasm output.wasm
//
// 问题: MoonBit wasm 后端不导出 memory，宿主无法读写插件线性内存
// 方案: 后处理 WASM 二进制，追加 memory export

use std::env;
use std::fs;

fn main() {
    let args: Vec<String> = env::args().collect();
    if args.len() < 3 {
        eprintln!("用法: {} <input.wasm> <output.wasm>", args[0]);
        std::process::exit(1);
    }

    let input = &args[1];
    let output = &args[2];

    let wasm = fs::read(input).expect("读取输入文件");
    let patched = patch_memory_export(&wasm);
    fs::write(output, &patched).expect("写入输出文件");

    println!("已补导出 memory: {input} → {output}");
    println!("  原始大小: {} 字节", wasm.len());
    println!("  修补后:   {} 字节", patched.len());
}

fn patch_memory_export(wasm: &[u8]) -> Vec<u8> {
    use wasmparser::Parser;

    // 1. 找到 export section 的位置和内容
    let mut export_section_offset = None;
    let mut export_section_size = None;
    let mut has_memory_export = false;
    let mut memory_index = 0u32;

    for payload in Parser::new(0).parse_all(wasm) {
        let payload = payload.unwrap();
        match payload {
            wasmparser::Payload::ExportSection(reader) => {
                export_section_offset = Some(reader.range().start);
                export_section_size = Some(reader.range().len());
                for export in reader {
                    let export = export.unwrap();
                    if export.name == "memory" {
                        has_memory_export = true;
                    }
                }
            }
            wasmparser::Payload::MemorySection(reader) => {
                for mem in reader {
                    let _ = mem.unwrap();
                    // memory index is sequential
                }
            }
            _ => {}
        }
    }

    if has_memory_export {
        println!("memory 已经导出，无需修补");
        return wasm.to_vec();
    }

    // 2. 重建模块：复制所有 section，在 export section 后追加 memory export
    let mut output = Vec::new();

    // 复制到 export section 之前
    if let Some(offset) = export_section_offset {
        output.extend_from_slice(&wasm[..offset]);

        // 解析原始 export section 内容
        let mut exports = Vec::new();
        for payload in Parser::new(0).parse_all(wasm) {
            let payload = payload.unwrap();
            if let wasmparser::Payload::ExportSection(reader) = payload {
                for export in reader {
                    let export = export.unwrap();
                    exports.push((
                        export.name.to_string(),
                        export.kind,
                        export.index,
                    ));
                }
            }
        }

        // 用 wasm-encoder 重写 export section
        let mut new_exports = wasm_encoder::ExportSection::new();
        for (name, kind, index) in &exports {
            let enc_kind = match kind {
                wasmparser::ExternalKind::Func => wasm_encoder::ExportKind::Func,
                wasmparser::ExternalKind::Table => wasm_encoder::ExportKind::Table,
                wasmparser::ExternalKind::Memory => wasm_encoder::ExportKind::Memory,
                wasmparser::ExternalKind::Global => wasm_encoder::ExportKind::Global,
                wasmparser::ExternalKind::Tag => wasm_encoder::ExportKind::Tag,
            };
            new_exports.export(name, enc_kind, *index);
        }
        // 追加 memory export (index 0 是第一个 memory)
        new_exports.export("memory", wasm_encoder::ExportKind::Memory, memory_index);

        let export_bytes = new_exports.finish();
        // 写入 section header
        output.push(wasm_encoder::SectionId::Export as u8);
        encode_section_len(&mut output, export_bytes.len());
        output.extend_from_slice(&export_bytes);

        // 跳过原始 export section，复制剩余部分
        let skip_end = offset + export_section_size.unwrap_or(0);
        output.extend_from_slice(&wasm[skip_end..]);
    } else {
        // 没有 export section？直接追加
        output.extend_from_slice(wasm);
        let mut new_exports = wasm_encoder::ExportSection::new();
        new_exports.export("memory", wasm_encoder::ExportKind::Memory, memory_index);
        let export_bytes = new_exports.finish();
        output.push(wasm_encoder::SectionId::Export as u8);
        encode_section_len(&mut output, export_bytes.len());
        output.extend_from_slice(&export_bytes);
    }

    output
}

fn encode_section_len(buf: &mut Vec<u8>, len: usize) {
    let mut val = len as u64;
    loop {
        let mut byte = (val & 0x7F) as u8;
        val >>= 7;
        if val != 0 {
            byte |= 0x80;
        }
        buf.push(byte);
        if val == 0 {
            break;
        }
    }
}

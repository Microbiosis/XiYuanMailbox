// canvas_lua.rs — Lua 绘图 API 绑定
//
// 通过 mlua 将 Rust 双缓冲画板暴露给 Lua：
//   painter.create(name, w, h)      → 创建画板，返回 texture_id
//   painter.set_pixel(name, x, y, r, g, b, a)
//   painter.draw_line(name, x0,y0, x1,y1, r,g,b,a)
//   painter.fill_rect(name, x, y, w, h, r,g,b,a)
//   painter.clear(name, r, g, b)
//   painter.flush(name)             → 原子交换前后缓冲
//   painter.flush_all()             → 刷新全部画板

use crate::canvas::{global_canvas, Pixel};
use mlua::{Lua, Result as LuaResult, Table};

/// 注册绘图 API 到 Lua 全局表
pub fn register(lua: &Lua) -> LuaResult<()> {
    let painter = lua.create_table_with_capacity(0, 8)?;

    // painter.create(name, width, height) → texture_id
    painter.set(
        "create",
        lua.create_function(|_, (name, w, h): (String, u32, u32)| {
            global_canvas()
                .create(&name, w, h)
                .map_err(mlua::Error::external)
        })?,
    )?;

    // painter.set_pixel(name, x, y, r, g, b, a?)
    painter.set(
        "set_pixel",
        lua.create_function(
            |_, (name, x, y, r, g, blue, alpha): (String, u32, u32, u8, u8, u8, Option<u8>)| {
                if let Some(buf) = global_canvas().get(&name) {
                    if let Ok(mut board) = buf.lock() {
                        board.set_pixel(x, y, Pixel::new(r, g, blue, alpha.unwrap_or(255)));
                    }
                }
                Ok(())
            },
        )?,
    )?;

    // painter.draw_line(name, x0, y0, x1, y1, r, g, b, a?)
    painter.set(
        "draw_line",
        lua.create_function(
            |_,
             (name, x0, y0, x1, y1, r, g, blue, alpha): (
                String,
                i32,
                i32,
                i32,
                i32,
                u8,
                u8,
                u8,
                Option<u8>,
            )| {
                if let Some(buf) = global_canvas().get(&name) {
                    if let Ok(mut board) = buf.lock() {
                        board.draw_line(
                            x0,
                            y0,
                            x1,
                            y1,
                            Pixel::new(r, g, blue, alpha.unwrap_or(255)),
                        );
                    }
                }
                Ok(())
            },
        )?,
    )?;

    // painter.fill_rect(name, x, y, w, h, r, g, b, a?)
    painter.set(
        "fill_rect",
        lua.create_function(
            |_,
             (name, x, y, w, h, r, g, blue, alpha): (
                String,
                u32,
                u32,
                u32,
                u32,
                u8,
                u8,
                u8,
                Option<u8>,
            )| {
                if let Some(buf) = global_canvas().get(&name) {
                    if let Ok(mut board) = buf.lock() {
                        board.fill_rect(x, y, w, h, Pixel::new(r, g, blue, alpha.unwrap_or(255)));
                    }
                }
                Ok(())
            },
        )?,
    )?;

    // painter.clear(name, r, g, b) — 清空画板为纯色
    painter.set(
        "clear",
        lua.create_function(|_, (name, r, g, b): (String, u8, u8, u8)| {
            if let Some(buf) = global_canvas().get(&name) {
                if let Ok(mut board) = buf.lock() {
                    board.clear(Pixel::new(r, g, b, 255));
                }
            }
            Ok(())
        })?,
    )?;

    // painter.flush(name) — 交换指定画板的前后缓冲
    painter.set(
        "flush",
        lua.create_function(|_, name: String| {
            if let Some(buf) = global_canvas().get(&name) {
                if let Ok(mut b) = buf.lock() {
                    b.flush();
                }
            }
            Ok(())
        })?,
    )?;

    // painter.flush_all() — 刷新全部画板
    painter.set(
        "flush_all",
        lua.create_function(|_, _: ()| {
            global_canvas().flush_all();
            Ok(())
        })?,
    )?;

    // 挂载到 ext 表和全局
    if let Ok(ext) = lua.globals().get::<Table>("ext") {
        ext.set("painter", painter.clone())?;
    }
    lua.globals().set("painter", painter)?;
    Ok(())
}

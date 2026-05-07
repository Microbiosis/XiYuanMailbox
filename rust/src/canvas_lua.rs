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

use mlua::{Lua, Result as LuaResult, Table};
use crate::canvas::{global_canvas, Pixel};

/// 注册绘图 API 到 Lua 全局表
pub fn register(lua: &Lua) -> LuaResult<()> {
    let painter = lua.create_table_with_capacity(0, 8)?;

    // painter.create(name, width, height) → texture_id
    painter.set("create", lua.create_function(|_, (name, w, h): (String, u32, u32)| {
        Ok(global_canvas().create(&name, w, h))
    })?)?;

    // painter.set_pixel(name, x, y, r, g, b, a?)
    painter.set("set_pixel", lua.create_function(|_, (name, x, y, r, g, b, a): (String, u32, u32, u8, u8, u8, Option<u8>)| {
        if let Some(buf) = global_canvas().get(&name) {
            if let Ok(mut b) = buf.lock() {
                b.set_pixel(x, y, Pixel::new(r, g, b, a.unwrap_or(255)));
            }
        }
        Ok(())
    })?)?;

    // painter.draw_line(name, x0, y0, x1, y1, r, g, b, a?)
    painter.set("draw_line", lua.create_function(
        |_, (name, x0, y0, x1, y1, r, g, b, a): (String, i32, i32, i32, i32, u8, u8, u8, Option<u8>)| {
            if let Some(buf) = global_canvas().get(&name) {
                if let Ok(mut b) = buf.lock() {
                    b.draw_line(x0, y0, x1, y1, Pixel::new(r, g, b, a.unwrap_or(255)));
                }
            }
            Ok(())
        },
    )?)?;

    // painter.fill_rect(name, x, y, w, h, r, g, b, a?)
    painter.set("fill_rect", lua.create_function(
        |_, (name, x, y, w, h, r, g, b, a): (String, u32, u32, u32, u32, u8, u8, u8, Option<u8>)| {
            if let Some(buf) = global_canvas().get(&name) {
                if let Ok(mut b) = buf.lock() {
                    b.fill_rect(x, y, w, h, Pixel::new(r, g, b, a.unwrap_or(255)));
                }
            }
            Ok(())
        },
    )?)?;

    // painter.clear(name, r, g, b) — 清空画板为纯色
    painter.set("clear", lua.create_function(|_, (name, r, g, b): (String, u8, u8, u8)| {
        if let Some(buf) = global_canvas().get(&name) {
            if let Ok(mut b) = buf.lock() {
                b.clear(Pixel::new(r, g, b, 255));
            }
        }
        Ok(())
    })?)?;

    // painter.flush(name) — 交换指定画板的前后缓冲
    painter.set("flush", lua.create_function(|_, name: String| {
        if let Some(buf) = global_canvas().get(&name) {
            if let Ok(mut b) = buf.lock() {
                b.flush();
            }
        }
        Ok(())
    })?)?;

    // painter.flush_all() — 刷新全部画板
    painter.set("flush_all", lua.create_function(|_, (): ()| {
        global_canvas().flush_all();
        Ok(())
    })?)?;

    // painter.destroy(name) — 销毁画板
    painter.set("destroy", lua.create_function(|_, name: String| {
        global_canvas().destroy(&name);
        Ok(())
    })?)?;

    lua.globals().set("painter", painter)?;
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;
    use mlua::Lua;

    #[test]
    fn test_lua_canvas_api() {
        let lua = Lua::new();
        register(&lua).unwrap();

        // 创建画板 + 绘制 + 刷新
        lua.load(r#"
            local id = painter.create("test", 100, 100)
            assert(type(id) == "number")

            painter.fill_rect("test", 10, 10, 80, 80, 255, 0, 0)  -- 红色矩形
            painter.draw_line("test", 0, 0, 99, 99, 0, 255, 0)     -- 绿色对角线
            painter.set_pixel("test", 50, 50, 0, 0, 255)           -- 蓝色中心点

            painter.flush("test")           -- 交换缓冲
            painter.destroy("test")
        "#).exec().unwrap();
    }

    #[test]
    fn test_lua_double_buffering() {
        let lua = Lua::new();
        register(&lua).unwrap();

        lua.load(r#"
            painter.create("anim", 200, 200)
            -- 模拟动画帧
            for frame = 1, 60 do
                local r = (frame * 4) % 256
                local g = (frame * 7) % 256
                local b = (frame * 11) % 256
                painter.clear("anim", 20, 20, 30)              -- 暗背景
                painter.fill_rect("anim", 50, 50, 100, 100, r, g, b)
                painter.flush("anim")                           -- 原子交换 → 无撕裂
            end
            painter.destroy("anim")
        "#).exec().unwrap();
    }
}

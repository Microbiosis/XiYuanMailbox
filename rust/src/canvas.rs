// canvas.rs — 双缓冲像素画板 (Rust 侧)
//
// 前端缓冲区：Flutter Texture 读取（GPU 纹理，零拷贝）
// 后端缓冲区：Rust 绘图 API 写入
// flush() 原子交换前后缓冲区，消除撕裂

use std::collections::HashMap;
use std::sync::atomic::{AtomicBool, AtomicU64, Ordering};
use std::sync::{Arc, Mutex, RwLock};
use tracing::debug;

/// RGBA 像素
#[derive(Clone, Copy, Debug, Default)]
pub struct Pixel {
    pub r: u8,
    pub g: u8,
    pub b: u8,
    pub a: u8,
}

impl Pixel {
    pub const fn new(r: u8, g: u8, b: u8, a: u8) -> Self {
        Self { r, g, b, a }
    }
    pub const WHITE: Self = Self::new(255, 255, 255, 255);
    pub const BLACK: Self = Self::new(0, 0, 0, 255);
    pub const RED: Self = Self::new(255, 0, 0, 255);
    pub const GREEN: Self = Self::new(0, 255, 0, 255);
    pub const BLUE: Self = Self::new(0, 0, 255, 255);
}

/// RGBA 双缓冲像素缓冲区
pub struct PixelBuffer {
    width: u32,
    height: u32,
    /// 前端缓冲 (Flutter 读取)
    front: Vec<u8>,
    /// 后端缓冲 (Rust 写入)
    back: Vec<u8>,
    /// 是否脏（后端有未同步的写入）
    dirty: AtomicBool,
    /// Flutter 正在读取前端缓冲区（canvas_lock 期间为 true）
    /// flush_all 在此标志为 true 时跳过该缓冲区，防止撕裂
    locked_for_read: AtomicBool,
}

impl PixelBuffer {
    pub fn new(width: u32, height: u32) -> Self {
        let size = (width * height * 4) as usize;
        Self {
            width,
            height,
            front: vec![255u8; size], // 白色背景
            back: vec![255u8; size],
            dirty: AtomicBool::new(false),
            locked_for_read: AtomicBool::new(false),
        }
    }

    /// 在后端缓冲区设置像素
    pub fn set_pixel(&mut self, x: u32, y: u32, pixel: Pixel) {
        if x >= self.width || y >= self.height {
            return;
        }
        let idx = ((y * self.width + x) * 4) as usize;
        self.back[idx] = pixel.r;
        self.back[idx + 1] = pixel.g;
        self.back[idx + 2] = pixel.b;
        self.back[idx + 3] = pixel.a;
        self.dirty.store(true, Ordering::Release);
    }

    /// 在后端缓冲区设置像素 (RGB 分量)
    pub fn set_pixel_rgb(&mut self, x: u32, y: u32, r: u8, g: u8, b: u8) {
        self.set_pixel(x, y, Pixel::new(r, g, b, 255));
    }

    /// 填充矩形
    pub fn fill_rect(&mut self, x: u32, y: u32, w: u32, h: u32, pixel: Pixel) {
        let x_end = (x + w).min(self.width);
        let y_end = (y + h).min(self.height);
        for py in y..y_end {
            for px in x..x_end {
                self.set_pixel_fast(px, py, pixel);
            }
        }
        self.dirty.store(true, Ordering::Release);
    }

    /// 无边界检查的像素写入（内部使用）
    fn set_pixel_fast(&mut self, x: u32, y: u32, pixel: Pixel) {
        let idx = ((y * self.width + x) * 4) as usize;
        self.back[idx] = pixel.r;
        self.back[idx + 1] = pixel.g;
        self.back[idx + 2] = pixel.b;
        self.back[idx + 3] = pixel.a;
    }

    /// 画线 (Bresenham)
    pub fn draw_line(&mut self, x0: i32, y0: i32, x1: i32, y1: i32, pixel: Pixel) {
        let mut x = x0;
        let mut y = y0;
        let dx = (x1 - x0).abs();
        let dy = -(y1 - y0).abs();
        let sx = if x0 < x1 { 1 } else { -1 };
        let sy = if y0 < y1 { 1 } else { -1 };
        let mut err = dx + dy;

        loop {
            if x >= 0 && y >= 0 && (x as u32) < self.width && (y as u32) < self.height {
                self.set_pixel_fast(x as u32, y as u32, pixel);
            }
            if x == x1 && y == y1 {
                break;
            }
            let e2 = 2 * err;
            if e2 >= dy {
                err += dy;
                x += sx;
            }
            if e2 <= dx {
                err += dx;
                y += sy;
            }
        }
        self.dirty.store(true, Ordering::Release);
    }

    /// 原子交换前后缓冲区（消除撕裂）
    pub fn flush(&mut self) {
        if self.dirty.swap(false, Ordering::AcqRel) {
            std::mem::swap(&mut self.front, &mut self.back);
        }
    }

    /// 获取前端缓冲区引用（Flutter Texture 读取，不拷贝）
    pub fn front_buffer(&self) -> &[u8] {
        &self.front
    }

    pub fn width(&self) -> u32 {
        self.width
    }
    pub fn height(&self) -> u32 {
        self.height
    }

    /// 清空后端缓冲区
    pub fn clear(&mut self, pixel: Pixel) {
        for chunk in self.back.as_chunks_mut::<4>().0 {
            chunk[0] = pixel.r;
            chunk[1] = pixel.g;
            chunk[2] = pixel.b;
            chunk[3] = pixel.a;
        }
        self.dirty.store(true, Ordering::Release);
    }
}

// ═══════════════════════════════════════════════════════════
// Canvas 管理器（多个命名画板）
// ═══════════════════════════════════════════════════════════

pub struct CanvasManager {
    canvases: RwLock<HashMap<String, Arc<Mutex<PixelBuffer>>>>,
    next_texture_id: AtomicU64,
}

impl CanvasManager {
    pub fn new() -> Self {
        Self {
            canvases: RwLock::new(HashMap::new()),
            next_texture_id: AtomicU64::new(1),
        }
    }
}

impl Default for CanvasManager {
    fn default() -> Self {
        Self::new()
    }
}

impl CanvasManager {
    /// 创建画板，返回 texture_id (Flutter 用它绑定 Texture widget)
    pub fn create(&self, name: &str, width: u32, height: u32) -> Result<u64, String> {
        if width == 0 || height == 0 {
            return Err(format!("画板尺寸无效: {width}x{height}"));
        }
        let buf = Arc::new(Mutex::new(PixelBuffer::new(width, height)));
        let id = self.next_texture_id.fetch_add(1, Ordering::Relaxed);
        crate::write_or_recover(&self.canvases, "Canvas.canvases").insert(name.to_string(), buf);
        debug!(
            "Canvas '{}' created: {}x{}, texture_id={}",
            name, width, height, id
        );
        Ok(id)
    }

    /// 获取画板引用
    pub fn get(&self, name: &str) -> Option<Arc<Mutex<PixelBuffer>>> {
        crate::read_or_recover(&self.canvases, "Canvas.canvases")
            .get(name)
            .cloned()
    }

    /// 销毁画板
    pub fn destroy(&self, name: &str) {
        crate::write_or_recover(&self.canvases, "Canvas.canvases").remove(name);
    }

    /// 刷新所有画板（跳过 Flutter 正在读取的缓冲区，防止撕裂）
    pub fn flush_all(&self) {
        for buf in crate::read_or_recover(&self.canvases, "Canvas.canvases").values() {
            if let Ok(mut b) = buf.lock() {
                if !b.locked_for_read.load(Ordering::Acquire) {
                    b.flush();
                }
            }
        }
    }
}

// ═══════════════════════════════════════════════════════════
// 全局画板管理器
// ═══════════════════════════════════════════════════════════

use std::sync::LazyLock;
static CANVAS_MGR: LazyLock<CanvasManager> = LazyLock::new(CanvasManager::new);

pub fn global_canvas() -> &'static CanvasManager {
    &CANVAS_MGR
}

// ═══════════════════════════════════════════════════════════
// 爆雷点⑥缓解：零拷贝 FFI 像素传输
//
// flutter_rust_bridge 的 Vec<u8> 传输每帧会复制 8MB+ 数据（1080p RGBA）。
// 解决：通过 extern "C" 暴露前端缓冲区的原始指针给 Flutter TextureRegistry，
// GPU 直接映射这块内存为纹理，完全消除 CPU 侧拷贝。
//
// Flutter 侧集成步骤：
//   1. 用 TextureRegistry 注册纹理
//   2. 在 markFrameAvailable 回调中调用 xiyuan_canvas_lock(name)
//      获取 (ptr, width, height) 三元组
//   3. 用 ui.PixelBuffer 直接 wrap 该指针
//   4. 渲染完毕后调用 xiyuan_canvas_unlock(name) 通知 Rust 可写入后端缓冲区
// ═══════════════════════════════════════════════════════════

/// 画板信息（通过 FFI 传给 Flutter）
#[repr(C)]
pub struct CanvasInfo {
    /// 前端缓冲区指针（RGBA8888，width * height * 4 字节）
    pub data_ptr: *const u8,
    /// 宽度（像素）
    pub width: u32,
    /// 高度（像素）
    pub height: u32,
    /// 数据长度（字节）
    pub data_len: usize,
}

/// 全局锁持有表 — canvas_lock 期间保持 MutexGuard 存活，
/// 防止 flush_all 在 Flutter 读取期间交换前后缓冲区。
/// 改用 PixelBuffer 内的 locked_for_read 标志实现，无需外部锁持有。
///
/// 获取画板的前端缓冲区信息（零拷贝，直接返回指针）
/// Flutter 侧通过 TextureRegistry 映射此指针为 GPU 纹理
///
/// 安全性：设置 locked_for_read 标志，flush_all 将跳过此缓冲区，
/// 直到 canvas_unlock 被调用清除标志。
pub fn canvas_lock(name: &str) -> Option<CanvasInfo> {
    global_canvas().get(name).and_then(|buf| {
        buf.lock().ok().map(|guard| {
            let front = guard.front_buffer();
            let info = CanvasInfo {
                data_ptr: front.as_ptr(),
                width: guard.width(),
                height: guard.height(),
                data_len: front.len(),
            };
            // 标记缓冲区已锁定，flush_all 将跳过
            guard.locked_for_read.store(true, Ordering::Release);
            info
        })
    })
}

/// 通知 Rust 侧：Flutter 已完成本帧渲染，可以安全交换前后缓冲区
/// 清除 locked_for_read 标志，允许 flush_all 交换缓冲区
pub fn canvas_unlock(name: &str) -> bool {
    if let Some(buf) = global_canvas().get(name)
        && let Ok(mut guard) = buf.lock()
    {
        guard.locked_for_read.store(false, Ordering::Release);
        guard.flush();
        return true;
    }
    false
}

/// 获取画板尺寸（不锁定缓冲区）
pub fn canvas_size(name: &str) -> Option<(u32, u32)> {
    global_canvas()
        .get(name)
        .and_then(|buf| buf.lock().ok().map(|guard| (guard.width(), guard.height())))
}

/// 列出所有活跃画板名称
pub fn canvas_list() -> Vec<String> {
    global_canvas()
        .canvases
        .read()
        .unwrap()
        .keys()
        .cloned()
        .collect()
}

// ═══════════════════════════════════════════════════════════
// extern "C" FFI 入口（供 Flutter 通过 dart:ffi 直接调用）
// ═══════════════════════════════════════════════════════════

use std::ffi::CStr;
use std::os::raw::c_char;

/// 将 C 字符串指针转换为 Rust String（FFI 辅助函数）
unsafe fn cstr_to_string(ptr: *const c_char) -> Option<String> {
    if ptr.is_null() {
        return None;
    }
    unsafe { CStr::from_ptr(ptr).to_str().ok().map(|s| s.to_string()) }
}

/// FFI: 锁定画板，返回前端缓冲区指针信息
///
/// # Safety
///
/// `name_ptr` 必须指向有效的 null-terminated C 字符串。
/// `out_width/out_height/out_len` 必须指向有效的可写内存。
/// 返回的指针在 xiyuan_canvas_unlock 调用前持续有效。
#[unsafe(no_mangle)]
pub unsafe extern "C" fn xiyuan_canvas_lock(
    name_ptr: *const c_char,
    out_width: *mut u32,
    out_height: *mut u32,
    out_len: *mut usize,
) -> *const u8 {
    if out_width.is_null() || out_height.is_null() || out_len.is_null() {
        return std::ptr::null();
    }

    let name = match unsafe { cstr_to_string(name_ptr) } {
        Some(s) => s,
        None => return std::ptr::null(),
    };

    match canvas_lock(&name) {
        Some(info) => {
            unsafe {
                *out_width = info.width;
                *out_height = info.height;
                *out_len = info.data_len;
            }
            info.data_ptr
        }
        None => std::ptr::null(),
    }
}

/// FFI: 解锁画板，允许 Rust 侧交换前后缓冲区
///
/// # Safety
///
/// `name_ptr` 必须指向有效的 null-terminated C 字符串。
#[unsafe(no_mangle)]
pub unsafe extern "C" fn xiyuan_canvas_unlock(name_ptr: *const c_char) -> bool {
    let name = match unsafe { cstr_to_string(name_ptr) } {
        Some(s) => s,
        None => return false,
    };
    canvas_unlock(&name)
}

/// FFI: 获取画板尺寸
///
/// # Safety
///
/// `name_ptr` 必须指向有效的 null-terminated C 字符串。
/// `out_width/out_height` 必须指向有效的可写内存。
#[unsafe(no_mangle)]
pub unsafe extern "C" fn xiyuan_canvas_size(
    name_ptr: *const c_char,
    out_width: *mut u32,
    out_height: *mut u32,
) -> bool {
    if out_width.is_null() || out_height.is_null() {
        return false;
    }

    let name = match unsafe { cstr_to_string(name_ptr) } {
        Some(s) => s,
        None => return false,
    };

    match canvas_size(&name) {
        Some((w, h)) => {
            unsafe {
                *out_width = w;
                *out_height = h;
            }
            true
        }
        None => false,
    }
}

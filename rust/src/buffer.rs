// buffer.rs — 动态缓冲区（替代 xiyuan_buffer_t）
//
// Rust 的 Vec<u8> 自带自动扩容和所有权管理，
// 无需手工 realloc、检查 SIZE_MAX 溢出。


/// 字符串构建缓冲区
pub struct Buffer {
    inner: String,
}

impl Buffer {
    pub fn new(capacity: usize) -> Self {
        Self {
            inner: String::with_capacity(capacity.max(256)),
        }
    }

    pub fn append(&mut self, data: &str) {
        self.inner.push_str(data);
    }

    pub fn append_char(&mut self, c: char) {
        self.inner.push(c);
    }

    pub fn append_bytes(&mut self, data: &[u8]) {
        if let Ok(s) = std::str::from_utf8(data) {
            self.inner.push_str(s);
        }
    }

    pub fn clear(&mut self) {
        self.inner.clear();
    }

    pub fn as_str(&self) -> &str {
        &self.inner
    }

    pub fn into_string(self) -> String {
        self.inner
    }

    pub fn len(&self) -> usize {
        self.inner.len()
    }

    pub fn is_empty(&self) -> bool {
        self.inner.is_empty()
    }

    pub fn capacity(&self) -> usize {
        self.inner.capacity()
    }
}

/// 字节缓冲区（用于网络 I/O）
pub struct ByteBuffer {
    inner: Vec<u8>,
}

impl ByteBuffer {
    pub fn new(capacity: usize) -> Self {
        Self {
            inner: Vec::with_capacity(capacity.max(256)),
        }
    }

    pub fn extend(&mut self, data: &[u8]) {
        self.inner.extend_from_slice(data);
    }

    pub fn as_bytes(&self) -> &[u8] {
        &self.inner
    }

    pub fn len(&self) -> usize {
        self.inner.len()
    }

    pub fn is_empty(&self) -> bool {
        self.inner.is_empty()
    }

    pub fn clear(&mut self) {
        self.inner.clear();
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_buffer_growth() {
        let mut buf = Buffer::new(4);
        for _i in 0..1000 {
            buf.append_char('x');
        }
        assert_eq!(buf.len(), 1000);
    }

    #[test]
    fn test_byte_buffer() {
        let mut buf = ByteBuffer::new(10);
        buf.extend(b"hello");
        assert_eq!(buf.as_bytes(), b"hello");
    }
}

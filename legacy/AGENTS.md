
### 2026-05-01 - 源码集成

**集成内容：**

第三方库源码已集成到 `src/xiyuan/libs/_vendors/` 目录：

| 库 | Lua 源码 | C/C++ 源码 | 说明 |
|----|----------|------------|------|
| LuaSocket | socket.lua, http.lua, ftp.lua, smtp.lua, url.lua, ltn12.lua, mime.lua, headers.lua, tp.lua, mbox.lua | *.c, *.h | 网络通信 |
| LuaSec | ssl.lua, https.lua, options.lua | *.c | SSL/TLS 加密 |
| LuaLanes | lanes.lua | *.cpp, *.hpp, *.h | 多线程 |
| LuaFileSystem | _lfs.lua, lfs.lua | lfs.c, lfs.h | 文件系统 |

**目录结构：**
- `_vendors/*.lua` - Lua 源码（可直接使用）
- `_vendors/c_src/` - C/C++ 源码（用于参考和未来编译）

**注意事项：**
- LuaFileSystem: 纯 Lua 可用 ✓
- MIME: 纯 Lua 可用 ✓
- LuaSocket: Lua 源码作为 API 封装，核心需要 C 扩展
- LuaSec: 需要 OpenSSL + C 编译
- LuaLanes: 需要 C++ 编译

### 2026-05-01 - 跨平台兼容性增强

**改进内容：**

1. **重构 libs/init.lua**
   - 添加多级回退机制（系统库 → 源码 → 纯 Lua）
   - 添加平台检测（Windows/Linux/macOS）
   - 添加库状态报告功能

2. **创建纯 Lua 回退**
   - `_lfs.lua` - LuaFileSystem 纯 Lua 实现
   - `mime` - MIME 纯 Lua 回退实现

3. **跨平台兼容性矩阵**

| 库 | 系统库 | 源码集成 | 纯 Lua |
|----|--------|----------|--------|
| LuaFileSystem | ✓ | ✓ | ✓ |
| LuaSocket | ✓ | ✓ | - |
| LuaSec | ✓ | ✓ | - |
| MIME | ✓ | ✓ | ✓ |
| LuaLanes | ✓ | ✓ | - |

> 注：编译产物（.so/.dll）已移除，项目保留纯 Lua 源码

4. **源码集成目录**
   - `src/xiyuan/libs/_vendors/` - 第三方库 Lua 源码
   - `src/xiyuan/libs/_lfs.lua` - LuaFileSystem 纯 Lua 实现
   - `src/xiyuan/libs/lfs.lua` - lfs 模块别名

5. **Windows 兼容性**
   - 自动检测 Windows 平台
   - 自动回退到系统安装的库
   - 提供清晰的错误提示

**测试结果：**
- Linux: 所有库正常加载 ✓
- 源码集成: luasocket/luasec/lanes 正常 ✓
- 纯 Lua 回退: lfs/mime 正常 ✓
- doctor 命令: 正常 ✓

### 2026-05-01 - 文件重命名

**重命名的文件（消除同名冲突）：**

| 原名 | 新名 |
|------|------|
| cli/commands.lua | cli/cli_commands.lua |
| lib/net/imap/commands.lua | lib/net/imap/imap_commands.lua |
| lib/net/imap/client.lua | lib/net/imap/imap_client.lua |
| lib/net/smtp/client.lua | lib/net/smtp/smtp_client.lua |
| core/config/config.lua | core/config/core_config.lua |
| lib/security/config.lua | lib/security/security_config.lua |
| ui/adapter.lua | ui/ui_adapter.lua |
| lib/cloud/adapter.lua | lib/cloud/cloud_adapter.lua |

**更新引用：**
- bin/xiyuan.lua
- src/xiyuan/lib/net/imap/init.lua
- src/xiyuan/lib/net/smtp/init.lua
- src/xiyuan/ui/init.lua
- src/xiyuan/lib/cloud/init.lua
- README.md

### 2026-05-01 - 跨平台动态库加载方案

**新增文件：**
- `src/xiyuan/libs/platform_loader.lua` - 统一跨平台加载器

**加载方案：**

```
┌─────────────────────────────────────────┐
│      跨平台加载器 (platform_loader)      │
├─────────────────────────────────────────┤
│  1. 尝试内置 .so/.dll                   │
│  2. 尝试系统安装的库                     │
│  3. 尝试纯 Lua 回退                      │
│  4. 返回 (module, source, status)        │
└─────────────────────────────────────────┘
```

**使用方式：**
```lua
local loader = require("xiyuan.libs.platform_loader")

-- 检查平台
print(loader.is_windows())  -- true/false
print(loader.is_linux())    -- true/false
print(loader.get_separator()) -- / 或 \

-- 加载库
local socket, source, status = loader.load("socket")

-- 获取完整报告
print(loader.get_report())
```

**纯 Lua 回退：**
- LuaFileSystem → `xiyuan.libs._lfs`
- MIME → `xiyuan.libs.mime`

**Windows 用户：**
- 自动检测 Windows 平台
- 自动搜索 LuaRocks 安装路径
- 自动回退到纯 Lua 实现

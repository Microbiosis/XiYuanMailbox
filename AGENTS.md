
### 2026-05-01 - 跨平台兼容性增强

**改进内容：**

1. **重构 libs/init.lua**
   - 添加多级回退机制（.so → 系统库 → 纯 Lua）
   - 添加平台检测（Windows/Linux/macOS）
   - 添加库状态报告功能

2. **创建纯 Lua 回退**
   - `_lfs.lua` - LuaFileSystem 纯 Lua 实现
   - `mime` - MIME 纯 Lua 回退实现

3. **跨平台兼容性矩阵**

| 库 | .so/.dll | 系统库 | 纯 Lua |
|----|----------|--------|--------|
| LuaFileSystem | ✓ | ✓ | ✓ (新增) |
| LuaSocket | ✓ | ✓ | - |
| LuaSec | ✓ | ✓ | - |
| MIME | ✓ | ✓ | ✓ (新增) |
| LuaLanes | - | ✓ | - |

4. **Windows 兼容性**
   - 自动检测 Windows 平台
   - 自动回退到系统安装的库
   - 提供清晰的错误提示

**测试结果：**
- Linux: 所有库正常加载 ✓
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

### 2026-05-01 - 跨平台编译脚本

**新增文件：**
- `scripts/build/build.lua` - 统一编译入口（Lua）
- `scripts/build/build_unix.sh` - Unix 编译脚本
- `scripts/build/build_windows.bat` - Windows 编译脚本
- `scripts/build/README.md` - 编译指南

**编译命令：**
```bash
# Linux/macOS
lua scripts/build/build.lua all

# Windows
scripts\build\build_windows.bat
```

**编译产物：**
- Linux: `*.so`
- Windows: `*.dll`

# Windows 兼容性说明

## 当前状态

项目中的动态库文件：

| 文件 | Linux/macOS | Windows |
|------|-------------|---------|
| `*.so` | ✅ 可用 | ❌ 需要 .dll |
| `src/xiyuan/libs/socket/core.so` | ✅ | ❌ 需重建 |
| `src/xiyuan/libs/ssl.so` | ✅ | ❌ 需重建 |
| `src/xiyuan/libs/lfs.so` | ✅ | ❌ 需重建 |
| `src/xiyuan/libs/lanes_core.so` | ✅ | ❌ 需重建 |

## Windows 解决方案

### 方案 1：使用 LuaRocks 安装（推荐）

LuaRocks 会自动编译 Windows 兼容的 .dll 文件：

```powershell
# 1. 安装 LuaRocks
scoop install luarocks
# 或从 https://luarocks.org/ 下载

# 2. 安装依赖
luarocks install luafilesystem
luarocks install lanes
luarocks install luasocket
luarocks install luasec

# 3. 告诉项目使用系统库
set LUA_PATH=./src/xiyuan/?.lua;./src/?/init.lua;%LUA_PATH%
set LUA_CPATH=C:\Program Files\LuaRocks\share\lua\5.5\?.dll;C:\path\to\luarocks\libs\?.dll;%LUA_CPATH%

# 4. 运行
lua bin\xiyuan.lua doctor
```

### 方案 2：复用 LuaSocket 源码（推荐）

项目已内置 LuaSocket 源码，可以重新编译为 .dll：

```powershell
# 1. 安装 Visual Studio Build Tools
# 下载：https://visualstudio.microsoft.com/downloads/

# 2. 编译 LuaSocket
cd src\xiyuan\libs\socket
cl /I"C:\path\to\lua\src" /LD core.c socket.lua mime.lua /Fe:socket.dll

# 3. 编译 LuaSec
cd ..\luasec
cl /I"C:\path\to\lua\src" /I"C:\OpenSSL\include" /LD ssl.c options.c ... /Fe:ssld.dll
```

### 方案 3：下载预编译 DLL

```powershell
# 从 LuaRocks 官方下载 DLL 文件
# https://luarocks.org/mirrors/

# 或使用 vcpkg
vcpkg install lua luasocket luasec luafilesystem
```

## 自动检测回退

项目代码会自动检测动态库是否可用：

```lua
-- 伪代码
local ok, socket = pcall(require, "socket")
if not ok then
    print("[!] socket 不可用，请安装 LuaSocket")
    -- 可以使用纯 Lua 回退或终止
end
```

## 快速测试

```powershell
# 测试 Lua 是否工作
lua -e "print(_VERSION)"

# 测试项目
lua bin\xiyuan.lua version

# 如果报错 "cannot load module"，说明需要安装 DLL
```

## 常见问题

### Q: 报错 "cannot load module 'socket.core'"

**A:** LuaSocket 的 .dll 未安装。运行：
```powershell
luarocks install luasocket
```

### Q: 报错 "SSL not supported"

**A:** LuaSec 未安装。运行：
```powershell
luarocks install luasec
```

### Q: luarocks install 失败

**A:** 检查 Visual Studio Build Tools 是否安装，LuaRocks 需要 C 编译器。

### Q: 网络功能完全无法使用

**A:** 确认已安装 luasocket：
```powershell
luarocks show luasocket
```

## 项目改进计划

未来版本将提供：
- [ ] Windows 预编译 DLL 下载
- [ ] 自动检测并提示安装
- [ ] 纯 Lua 网络回退（可选，慢但可用）

## 获取帮助

如果遇到问题，请提供：
1. `lua -v` 输出
2. `luarocks --version` 输出
3. 完整错误信息

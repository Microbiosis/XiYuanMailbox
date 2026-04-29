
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

# XiYuan Mailbox Windows 快速参考

**版本**: v3.3.0 "Tide"
**适用系统**: Windows 10 / Windows 11

---

## 快速启动

### 使用启动脚本

```batch
# 进入项目目录
cd XiYuanMailbox

# 双击或命令行运行
run.bat
```

### 模式选择

```batch
run.bat --tui    # 终端界面（默认）
run.bat --cli    # 命令行模式
run.bat --gui    # 图形界面
```

---

## 手动启动

```batch
# 设置路径
set LUA_PATH=src\?.lua;src\?\init.lua;

# 启动
lua src\xiyan.lua --tui
```

---

## 测试

```batch
test.bat
```

---

## 常见错误

| 错误 | 解决 |
|------|------|
| `lua: not found` | 安装 Lua 5.5 |
| `module not found` | 设置 LUA_PATH |
| 中文乱码 | `chcp 65001` |

---

## 入口文件

- **主入口**: `src\xiyan.lua`
- **模块**: `src\xiyan\init.lua`
- **测试**: `tests\run.lua`

---

*详见 [WINDOWS.md](WINDOWS.md)*

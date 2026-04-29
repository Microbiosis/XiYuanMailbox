# Windows 使用指南

## 一、下载 Lua 5.5

### 方法 1：下载编译好的二进制（推荐）

1. 访问 https://sourceforge.net/projects/luaforwindows/
2. 下载 LuaForWindows_v5.1.5-52.exe（虽然是 5.1，但兼容）
3. 安装时选择添加到 PATH

### 方法 2：下载 Lua 5.5 源码编译

1. 下载 https://www.lua.org/ftp/lua-5.5.0.tar.gz
2. 使用 Visual Studio 编译

### 方法 3：使用 Scoop（推荐高级用户）

```powershell
scoop install lua
```

### 方法 4：使用 Chocolatey

```powershell
choco install lua -y
```

## 二、获取汐源邮箱

```powershell
# 克隆项目
git clone <项目地址>
cd xiyuan

# 或下载 ZIP 包并解压
```

## 三、编译 .so 文件（Windows 上是 .dll）

Windows 上需要重新编译 LuaSocket、LuaSec 等库：

### 使用 LuaRocks

```powershell
# 安装 LuaRocks
scoop install luarocks

# 安装依赖（会编译 .dll）
luarocks install luafilesystem
luarocks install lanes
luarocks install luasocket
luarocks install luasec
```

## 四、运行项目

```powershell
# 进入项目目录
cd xiyuan

# 方式 1：使用项目内置 Lua
.\lua.exe bin\xiyuan.lua version

# 方式 2：使用系统 Lua
lua bin\xiyuan.lua version

# 方式 3：添加执行权限后直接运行
lua bin\xiyuan.lua help
```

## 五、配置邮箱账户

```powershell
# 添加账户（交互式）
lua bin\xiyuan.lua account add

# 查看账户
lua bin\xiyuan.lua account list
```

## 六、常用命令

```powershell
lua bin\xiyuan.lua help        # 查看帮助
lua bin\xiyuan.lua doctor      # 环境检测
lua bin\xiyuan.lua list        # 列出邮件
lua bin\xiyuan.lua folders     # 文件夹列表
lua bin\xiyuan.lua read 1      # 读取第 1 封邮件
lua bin\xiyuan.lua send       # 发送邮件
```

## 七、可能的问题

### 问题 1：找不到 .dll 文件

```
Error: cannot load module 'socket.core'
```

解决：将 LuaRocks 安装目录下的 socket.dll 复制到项目 src\xiyuan\libs\ 下

### 问题 2：路径分隔符错误

Windows 使用 `\` 而不是 `/`

解决：项目代码已自动处理，无需手动修改

### 问题 3：SSL 连接失败

需要安装 LuaSec 的依赖（OpenSSL DLL）

解决：从 https://slproweb.com/products/Win32OpenSSL.html 下载 OpenSSL DLL

## 八、目录结构说明

```
xiyuan/
├── bin/
│   └── xiyuan.lua      # 主入口
├── src/
│   └── xiyuan/
│       ├── libs/       # 第三方库（.dll 在 Windows 上）
│       ├── lib/        # 核心库
│       ├── cli/        # 命令行界面
│       └── gui/        # 图形界面
├── config/
│   └── config.yaml     # 配置文件
├── lua                 # 编译好的 Lua 5.5（Linux 用）
└── data/              # 数据目录
```

## 九、获取帮助

- 查看帮助：`lua bin\xiyuan.lua help`
- 环境检测：`lua bin\xiyuan.lua doctor`
- 报告问题：请提供错误信息和环境信息

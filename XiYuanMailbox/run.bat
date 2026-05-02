@echo off
REM
REM XiYuan Mailbox Windows 启动脚本
REM 汐源邮箱 - 潮汐之源，连接无限
REM

setlocal EnableDelayedExpansion

REM 设置项目根目录
set PROJECT_ROOT=%~dp0
cd /d "%PROJECT_ROOT%"

REM 设置 Lua 搜索路径
set LUA_PATH=%PROJECT_ROOT%src\?.lua;%PROJECT_ROOT%src\?\init.lua;;

REM 显示启动信息
echo ========================================
echo   XiYuan Mailbox v3.3.0 "Tide"
echo   汐源邮箱 - 潮汐之源，连接无限
echo ========================================
echo.

REM 默认模式
set MODE=tui

REM 解析命令行参数
:parse_args
if "%~1"=="" goto :run
if /i "%~1"=="--gui" set MODE=gui & shift & goto :parse_args
if /i "%~1"=="--tui" set MODE=tui & shift & goto :parse_args
if /i "%~1"=="--cli" set MODE=cli & shift & goto :parse_args
if /i "%~1"=="--help" goto :help
if /i "%~1"=="-h" goto :help
shift
goto :parse_args

:help
echo 用法: run.bat [选项]
echo.
echo 选项:
echo   --gui    启动 GUI 图形界面
echo   --tui    启动 TUI 终端界面 ^(默认^)
echo   --cli    启动 CLI 命令行模式
echo   --help   显示帮助信息
echo.
echo 示例:
echo   run.bat           使用 TUI 模式启动
echo   run.bat --gui     使用 GUI 模式启动
echo   run.bat --cli     使用 CLI 模式启动
exit /b 0

:run
echo [启动] 模式: %MODE%
echo.

REM 设置控制台编码为 UTF-8
chcp 65001 >nul 2>&1

REM 启动应用
lua src\xiyan.lua --%MODE%

if errorlevel 1 (
    echo.
    echo [错误] 启动失败
    echo 请确保已安装 Lua 5.5+
    echo 下载地址: https://sourceforge.net/projects/luabinaries/
    pause
)

endlocal

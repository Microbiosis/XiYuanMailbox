@echo off
REM XiYuan Mailbox Windows Startup Script
REM V3.3.0 "Tide"

setlocal EnableDelayedExpansion

set PROJECT_ROOT=%~dp0
cd /d "%PROJECT_ROOT%"

set LUA_PATH=%PROJECT_ROOT%src\?.lua;%PROJECT_ROOT%src\?\init.lua;;

echo          ~  ~  ~  ~  ~  ~  ~  ~  ~  ~
echo       ~       汐 源 邮 箱        ~
echo       ~   XiYuan Mailbox        ~
echo       ~   V3.3.0 "Tide" 潮汐    ~
echo       ~   潮汐之源 连接无限     ~
echo          ~  ~  ~  ~  ~  ~  ~  ~  ~  ~
echo.

set MODE=tui

:parse_args
if "%~1"=="" goto run
if /i "%~1"=="--gui" set MODE=gui & shift & goto parse_args
if /i "%~1"=="--tui" set MODE=tui & shift & goto parse_args
if /i "%~1"=="--cli" set MODE=cli & shift & goto parse_args
if /i "%~1"=="--help" goto help
if /i "%~1"=="-h" goto help
shift
goto parse_args

:help
echo Usage: run.bat [OPTIONS]
echo.
echo Options:
echo   --gui    Start GUI mode
echo   --tui    Start TUI mode (default)
echo   --cli    Start CLI mode
echo   --help   Show this help
exit /b 0

:run
echo [INFO] Mode: %MODE%
echo.

REM Set UTF-8 encoding
chcp 65001 >nul 2>&1

lua src\xiyan.lua --%MODE%

if errorlevel 1 (
    echo.
    echo [ERROR] Failed to start
    echo Please ensure Lua 5.5+ is installed
    pause
)

endlocal

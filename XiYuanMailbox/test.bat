@echo off
REM
REM XiYuan Mailbox Windows 测试脚本
REM

setlocal EnableDelayedExpansion

set PROJECT_ROOT=%~dp0
cd /d "%PROJECT_ROOT%"

set LUA_PATH=%PROJECT_ROOT%src\?.lua;%PROJECT_ROOT%src\?\init.lua;;

echo ========================================
echo   XiYuan Mailbox 测试
echo ========================================
echo.

chcp 65001 >nul 2>&1

lua tests\run.lua

if errorlevel 1 (
    echo.
    echo [错误] 测试失败
    pause
)

endlocal

@echo off
REM XiYuan Mailbox Test Script

setlocal

set PROJECT_ROOT=%~dp0
cd /d "%PROJECT_ROOT%"

set LUA_PATH=%PROJECT_ROOT%src\?.lua;%PROJECT_ROOT%src\?\init.lua;

echo ========================================
echo   XiYuan Mailbox Test
echo ========================================
echo.

chcp 65001 >nul 2>&1

lua tests\run.lua

if errorlevel 1 (
    echo.
    echo [ERROR] Test failed
    pause
)

endlocal

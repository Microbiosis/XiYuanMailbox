@echo off
setlocal EnableExtensions EnableDelayedExpansion

REM ── XiYuan Mailbox — 一键构建 + 部署 ──
REM 部署目标可通过环境变量 XIYUAN_DEPLOY_DIR 覆盖；默认 ./dist/release。
REM 注意：部署目录与用户数据根不同；用户数据通过 XiYuanDataRoot 环境变量配置，
REM       默认写入 application-support 目录，不会被部署覆盖。

if "%XIYUAN_DEPLOY_DIR%"=="" (
  set "DEPLOY_DIR=%~dp0dist\release"
) else (
  set "DEPLOY_DIR=%XIYUAN_DEPLOY_DIR%"
)

echo === XiYuan Mailbox — 一键构建 + 部署 ===
echo 部署目标: %DEPLOY_DIR%
echo.

echo [1/3] flutter build windows --release ...
call "%~dp0build.bat"
set "RC=%ERRORLEVEL%"
if not "%RC%"=="0" (
  echo ❌ Flutter 构建失败 (exit=%RC%)
  exit /b %RC%
)

echo.

REM 源目录存在性检查
set "SRC=%~dp0flutter\build\windows\x64\runner\Release"
if not exist "%SRC%\xiyuan_mailbox.exe" (
  echo ❌ 构建产物不存在: %SRC%\xiyuan_mailbox.exe
  exit /b 1
)

echo [2/3] 准备部署目录 %DEPLOY_DIR% ...
if not exist "%DEPLOY_DIR%" (
  mkdir "%DEPLOY_DIR%" || (
    echo ❌ 无法创建部署目录: %DEPLOY_DIR%
    exit /b 1
  )
)

echo [3/3] 复制构建产物 ...
REM /MIR 会先清空目标目录再拷贝，可避免残留旧文件；如需保留增量可换 /E /Y。
xcopy /Y /E /I "%SRC%\*" "%DEPLOY_DIR%\" >nul
set "RC=%ERRORLEVEL%"
if not "%RC%"=="0" (
  echo ❌ 部署失败 (xcopy exit=%RC%)
  exit /b %RC%
)

REM 验证 DLL 与 EXE 同时落地
if not exist "%DEPLOY_DIR%\xiyuan_core.dll" (
  echo ❌ 部署目录缺少 xiyuan_core.dll: %DEPLOY_DIR%
  exit /b 1
)

echo.
echo ✅ 部署完成 — %DEPLOY_DIR%\xiyuan_mailbox.exe
endlocal

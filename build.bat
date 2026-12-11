@echo off
setlocal EnableExtensions EnableDelayedExpansion

REM Locate ATL/MFC component via vswhere; add its include/lib paths to env so that
REM plugin MSBuild invocations (flutter_local_notifications_windows needs <atlbase.h>) succeed.

set "VSWHERE=%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe"
if not exist "%VSWHERE%" set "VSWHERE=%ProgramFiles%\Microsoft Visual Studio\Installer\vswhere.exe"

set "ATLMFC_INCLUDE="
set "ATLMFC_LIB="

if exist "%VSWHERE%" (
  REM 使用 cmd /c 包装防止含空格的路径被 for /f 截断
  for /f "usebackq delims=" %%I in (`cmd /c "\"%VSWHERE%\" -all -products * -property installationPath"`) do (
    set "_VS=%%I"
    if not defined ATLMFC_INCLUDE (
      if exist "!_VS!\VC\Tools\MSVC" (
        set "_LAST="
        for /f "delims=" %%T in ('dir /b /ad /on "!_VS!\VC\Tools\MSVC"') do (
          set "_LAST=%%T"
        )
        if defined _LAST (
          if exist "!_VS!\VC\Tools\MSVC\!_LAST!\atlmfc\include" (
            set "ATLMFC_INCLUDE=!_VS!\VC\Tools\MSVC\!_LAST!\atlmfc\include"
            set "ATLMFC_LIB=!_VS!\VC\Tools\MSVC\!_LAST!\atlmfc\lib\x64"
          )
        )
      )
    )
  )
)

if not defined ATLMFC_INCLUDE (
  echo [ERROR] No MSVC toolset with ATL/MFC component was found.
  echo         Please install "C++ ATL for latest build tools (x86 ^& x64)" via Visual Studio Installer.
  exit /b 1
)

if defined INCLUDE (
  set "INCLUDE=%INCLUDE%;%ATLMFC_INCLUDE%"
) else (
  set "INCLUDE=%ATLMFC_INCLUDE%"
)
if defined LIB (
  set "LIB=%LIB%;%ATLMFC_LIB%"
) else (
  set "LIB=%ATLMFC_LIB%"
)

echo === XiYuan Mailbox - Windows Release Build ===
echo   ATL include: %ATLMFC_INCLUDE%
echo   ATL lib:     %ATLMFC_LIB%
echo.

pushd "%~dp0flutter" >nul
call flutter build windows --release
set "RC=%ERRORLEVEL%"
popd >nul

if not "%RC%"=="0" (
  echo [ERROR] flutter build failed (exit=%RC%)
  exit /b %RC%
)

echo [OK] Build complete.
endlocal

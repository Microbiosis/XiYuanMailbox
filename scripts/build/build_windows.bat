@echo off
REM ========================================
REM 汐源邮箱 - Windows 编译脚本
REM ========================================

echo.
echo ========================================
echo   汐源邮箱 - 编译动态库
echo ========================================
echo.

REM 检查 Visual Studio
if not exist "%VSINSTALLDIR%" (
    echo [!] 未检测到 Visual Studio
    echo [!] 请安装 Visual Studio Build Tools
    echo     下载地址: https://visualstudio.microsoft.com/downloads/
    echo.
    goto :error
)

REM 获取 Lua 路径
where lua >nul 2>&1
if errorlevel 1 (
    echo [!] 未找到 Lua
    echo [!] 请安装 Lua 5.5
    echo     推荐使用 Scoop: scoop install lua
    echo.
    goto :error
)

REM 获取 Lua 版本
for /f "delims=" %%i in ('lua -e "print(_VERSION)"') do set LUA_VERSION=%%i
echo Lua 版本: %LUA_VERSION%

REM 获取 Lua include 路径
for /f "delims=" %%i in ('lua -e "print(package.path:match('(.-)[^%%]+$'))"') do set LUA_INCLUDE=%%i
if "%LUA_INCLUDE%"=="" set LUA_INCLUDE=C:\lua5.5\include

echo.

REM 创建输出目录
if not exist "src\xiyuan\libs" mkdir src\xiyuan\libs

REM 下载源码
echo [*] 检查第三方库源码...
if not exist "libs\luasocket_src" (
    echo [*] 下载 LuaSocket...
    powershell -Command "Invoke-WebRequest -Uri 'https://lunarmodules.org/luasocket-3.1.0.tar.gz' -OutFile 'libs\socket.tar.gz'"
    tar -xzf libs\socket.tar.gz -C libs
    move libs\luasocket-* libs\luasocket_src
    del libs\socket.tar.gz
)

if not exist "libs\luasec_src" (
    echo [*] 下载 LuaSec...
    powershell -Command "Invoke-WebRequest -Uri 'https://lunarmodules.org/luasec-1.3.2.tar.gz' -OutFile 'libs\luasec.tar.gz'"
    tar -xzf libs\luasec.tar.gz -C libs
    move libs\luasec-* libs\luasec_src
    del libs\luasec.tar.gz
)

REM 编译 LuaSocket
echo [*] 编译 LuaSocket...
set SOCKET_SRC=libs\luasocket_src\src
set SOCKET_OUT=src\xiyuan\libs\socket.dll

cl /I"%LUA_INCLUDE%" /LD /EHsc /O2 /MD ^
    %SOCKET_SRC%\luasocket.c ^
    %SOCKET_SRC%\auxiliar.c ^
    %SOCKET_SRC%\buffer.c ^
    %SOCKET_SRC%\except.c ^
    %SOCKET_SRC%\inet.c ^
    %SOCKET_SRC%\options.c ^
    %SOCKET_SRC%\tcp.c ^
    %SOCKET_SRC%\udp.c ^
    %SOCKET_SRC%\timeout.c ^
    %SOCKET_SRC%\io.c ^
    %SOCKET_SRC%\select.c ^
    %SOCKET_SRC%\mime.c ^
    /Fe:%SOCKET_OUT% ^
    /link /DLL

if errorlevel 1 (
    echo [!] LuaSocket 编译失败
    goto :error
)

REM 复制 Lua 文件
copy /Y %SOCKET_SRC%\socket.lua src\xiyuan\libs\ >nul
copy /Y %SOCKET_SRC%\url.lua src\xiyuan\libs\ >nul
copy /Y %SOCKET_SRC%\http.lua src\xiyuan\libs\ >nul
copy /Y %SOCKET_SRC%\ftp.lua src\xiyuan\libs\ >nul
copy /Y %SOCKET_SRC%\smtp.lua src\xiyuan\libs\ >nul
copy /Y %SOCKET_SRC%\ltn12.lua src\xiyuan\libs\ >nul

echo [+] LuaSocket 编译完成

REM 编译 LuaSec
echo [*] 编译 LuaSec...
set SEC_SRC=libs\luasec_src\src
set SEC_OUT=src\xiyuan\libs\ssl.dll

REM 需要 OpenSSL include 和 lib 路径
set OPENSSL_INCLUDE=C:\OpenSSL-Win64\include
set OPENSSL_LIB=C:\OpenSSL-Win64\lib\VC

if exist "%OPENSSL_INCLUDE%" (
    cl /I"%LUA_INCLUDE%" /I"%OPENSSL_INCLUDE%" /LD /EHsc /O2 /MD ^
        %SEC_SRC%\ssl.c ^
        %SEC_SRC%\options.c ^
        %SEC_SRC%\x509.c ^
        %SEC_SRC%\context.c ^
        %SEC_SRC%\config.c ^
        %SEC_SRC%\ec.c ^
        /Fe:%SEC_OUT% ^
        /link /DLL "%OPENSSL_LIB%\libssl64MD.lib" "%OPENSSL_LIB%\libcrypto64MD.lib"
) else (
    echo [!] 未找到 OpenSSL，跳过 LuaSec 编译
    echo [!] 请安装 OpenSSL: https://slproweb.com/products/Win32OpenSSL.html
)

echo.
echo ========================================
echo   编译完成！
echo ========================================
echo.
echo 提示:
echo   - SSL 库需要 OpenSSL
echo   - 下载地址: https://slproweb.com/products/Win32OpenSSL.html
echo.
goto :end

:error
echo.
echo ========================================
echo   编译失败
echo ========================================
echo.

:end
pause

#!/usr/bin/env pwsh
#
# XiYuan Mailbox Windows PowerShell 启动脚本
# 汐源邮箱 - 潮汐之源，连接无限
#

$ErrorActionPreference = "Stop"
$ProjectRoot = $PSScriptRoot

# 设置 Lua 搜索路径
$env:LUA_PATH = "src\?.lua;src\?\init.lua;;"

# 设置控制台编码
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$OutputEncoding = [System.Text.Encoding]::UTF8
chcp 65001 | Out-Null

# 显示启动信息
Write-Host ""
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  XiYuan Mailbox v3.3.0" -ForegroundColor Cyan
Write-Host '  代号: "Tide" (潮汐)' -ForegroundColor Cyan
Write-Host "  汐源邮箱 - 潮汐之源，连接无限" -ForegroundColor DarkGray
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

# 解析参数
$Mode = "tui"

for ($i = 0; $i -lt $args.Count; $i++) {
    switch ($args[$i]) {
        "--gui" { $Mode = "gui" }
        "--tui" { $Mode = "tui" }
        "--cli" { $Mode = "cli" }
        "--help" { Show-Help; exit 0 }
        "-h" { Show-Help; exit 0 }
    }
}

function Show-Help {
    Write-Host @"
用法: .\run.ps1 [选项]

选项:
  --gui    启动 GUI 图形界面
  --tui    启动 TUI 终端界面 (默认)
  --cli    启动 CLI 命令行模式
  --help   显示帮助信息

示例:
  .\run.ps1           使用 TUI 模式启动
  .\run.ps1 --gui     使用 GUI 模式启动
  .\run.ps1 --cli     使用 CLI 模式启动

"@
}

Write-Host "[启动] 模式: $Mode" -ForegroundColor Green
Write-Host ""

# 检查 Lua 是否安装
$luaCmd = Get-Command lua -ErrorAction SilentlyContinue
if (-not $luaCmd) {
    Write-Host "[错误] 未找到 Lua 命令" -ForegroundColor Red
    Write-Host ""
    Write-Host "请安装 Lua 5.5+:" -ForegroundColor Yellow
    Write-Host "  - 下载: https://sourceforge.net/projects/luabinaries/" -ForegroundColor DarkGray
    Write-Host "  - 或使用 Scoop: scoop install lua" -ForegroundColor DarkGray
    Write-Host "  - 或使用 Chocolatey: choco install lua -y" -ForegroundColor DarkGray
    exit 1
}

Write-Host "[信息] Lua 版本: $(lua -v 2>&1)" -ForegroundColor DarkGray
Write-Host ""

# 启动应用
try {
    lua "$ProjectRoot\src\xiyan.lua" "--$Mode"
} catch {
    Write-Host ""
    Write-Host "[错误] 启动失败: $_" -ForegroundColor Red
    exit 1
}

# obsidian-cli.ps1 — Obsidian Local REST API 命令行工具
#
# 用法:
#   .\obsidian-cli.ps1 list [path]            — 列出 vault 文件
#   .\obsidian-cli.ps1 read <path>            — 读取笔记内容
#   .\obsidian-cli.ps1 write <path> <content> — 写入笔记
#   .\obsidian-cli.ps1 append <path> <content> — 追加内容
#   .\obsidian-cli.ps1 open <path>            — 在 Obsidian 中打开
#   .\obsidian-cli.ps1 cmd <command_id>       — 执行 Obsidian 命令
#   .\obsidian-cli.ps1 commands               — 列出所有命令
#   .\obsidian-cli.ps1 vault                  — 获取 vault 信息
#   .\obsidian-cli.ps1 active                 — 获取当前活动文件
#   .\obsidian-cli.ps1 ping                   — 测试连接

param(
    [Parameter(Position=0, Mandatory=$true)]
    [ValidateSet("list","read","write","append","open","cmd","commands","vault","active","ping")]
    [string]$Command,

    [Parameter(Position=1, ValueFromRemainingArguments=$true)]
    [string[]]$Args
)

$BASE = "https://127.0.0.1:27123"
$API_KEY = "69EADA63D29127B794E0B92C3F5A806D2F19556876F44CC6ECE0CC0EE26FE47B"

function Invoke-ObsidianCurl {
    param(
        [string]$Method,
        [string]$Path,
        [string]$Body
    )
    $uri = "$BASE$Path"
    $curlArgs = @("-s", "-k", "-X", $Method, $uri, "-H", "Authorization: Bearer $API_KEY")
    if ($Body) {
        $curlArgs += @("-H", "Content-Type: application/json", "-d", $Body)
    }
    & curl.exe @curlArgs 2>&1
}

switch ($Command) {
    "ping" {
        Invoke-ObsidianCurl -Method "GET" -Path "/"
    }
    "vault" {
        Invoke-ObsidianCurl -Method "GET" -Path "/vault/"
    }
    "active" {
        Invoke-ObsidianCurl -Method "GET" -Path "/active/"
    }
    "commands" {
        Invoke-ObsidianCurl -Method "GET" -Path "/commands/"
    }
    "list" {
        $path = if ($Args) { $Args[0] } else { "" }
        Invoke-ObsidianCurl -Method "GET" -Path "/vault/$path"
    }
    "read" {
        if (-not $Args) { Write-Error "用法: obsidian-cli read <path>"; exit 1 }
        $path = $Args[0]
        $encoded = [Uri]::EscapeDataString($path)
        Invoke-ObsidianCurl -Method "GET" -Path "/vault/$encoded"
    }
    "write" {
        if ($Args.Count -lt 2) { Write-Error "用法: obsidian-cli write <path> <content>"; exit 1 }
        $path = $Args[0]
        $content = ($Args[1..($Args.Count-1)]) -join " "
        $encoded = [Uri]::EscapeDataString($path)
        $body = @{ content = $content } | ConvertTo-Json -Compress
        Invoke-ObsidianCurl -Method "PUT" -Path "/vault/$encoded" -Body $body
    }
    "append" {
        if ($Args.Count -lt 2) { Write-Error "用法: obsidian-cli append <path> <content>"; exit 1 }
        $path = $Args[0]
        $content = ($Args[1..($Args.Count-1)]) -join " "
        $encoded = [Uri]::EscapeDataString($path)
        $body = @{ content = $content } | ConvertTo-Json -Compress
        Invoke-ObsidianCurl -Method "POST" -Path "/vault/$encoded" -Body $body
    }
    "open" {
        if (-not $Args) { Write-Error "用法: obsidian-cli open <path>"; exit 1 }
        $path = $Args[0]
        $encoded = [Uri]::EscapeDataString($path)
        Invoke-ObsidianCurl -Method "POST" -Path "/open/$encoded"
    }
    "cmd" {
        if (-not $Args) { Write-Error "用法: obsidian-cli cmd <command_id>"; exit 1 }
        $cmdId = $Args[0]
        Invoke-ObsidianCurl -Method "POST" -Path "/commands/$cmdId"
    }
}

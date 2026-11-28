<#
  show.ps1 - 按实际编码回显文本文件
  ----------------------------------------------------------------
  用途：netsh 等系统命令在输出被重定向时会写成 UTF-8 字节，
        而控制台代码页是 936，直接 type 会显示为乱码。
        本脚本先按 UTF-8 严格解码，失败再按本地代码页解码，
        然后用 Write-Host 输出，保证两种情况下都不乱码。
  用法：powershell -NoProfile -ExecutionPolicy Bypass -File show.ps1 -File "路径"
#>
param(
    [Parameter(Mandatory = $true)][string]$File
)

$ErrorActionPreference = 'SilentlyContinue'
try { [Console]::OutputEncoding = [System.Text.Encoding]::GetEncoding(936) } catch { }

if (-not (Test-Path -LiteralPath $File)) { exit 1 }

$bytes = [System.IO.File]::ReadAllBytes($File)
if ($bytes.Length -eq 0) { exit 0 }

$text = $null
try {
    $strict = New-Object System.Text.UTF8Encoding($false, $true)
    $text = $strict.GetString($bytes)
}
catch {
    $text = [System.Text.Encoding]::GetEncoding(936).GetString($bytes)
}

Write-Host $text.TrimEnd()
exit 0

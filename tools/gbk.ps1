# ================================================================
#  gbk.ps1 - 构建辅助：把 UTF-8/LF 的草稿转成项目要求的 GBK + CRLF
#  用途：编辑 .bat / .txt 时先用 UTF-8 写临时文件，再用本脚本落盘，
#        避免手工转码出错。仅在开发机上使用，不参与工具箱运行。
#  用法：powershell -NoProfile -File tools\gbk.ps1 -In 草稿 -Out 目标
# ================================================================
param(
    [Parameter(Mandatory = $true)][string]$In,
    [Parameter(Mandatory = $true)][string]$Out
)

$text = [System.IO.File]::ReadAllText($In, [System.Text.Encoding]::UTF8)
$text = $text -replace "`r`n", "`n"
$text = $text -replace "`r", "`n"
$text = $text -replace "`n", "`r`n"
[System.IO.File]::WriteAllText($Out, $text, [System.Text.Encoding]::GetEncoding(936))

$bytes = [System.IO.File]::ReadAllBytes($Out)
$crlf = 0
for ($i = 0; $i -lt $bytes.Length - 1; $i++) { if ($bytes[$i] -eq 13 -and $bytes[$i + 1] -eq 10) { $crlf++ } }
Write-Host ("OK  " + $Out + "  " + $bytes.Length + " bytes  CRLF=" + $crlf)

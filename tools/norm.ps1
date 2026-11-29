# ================================================================
#  norm.ps1 - 构建辅助：把文件统一成 UTF-8（无 BOM）+ CRLF
#  用途：本项目所有 .bat / .vbs / .ps1 / .txt 一律 UTF-8 + CRLF，
#        用本脚本落盘可避免编辑器写入 BOM 或 LF 导致 cmd 解析失败。
#        仅在开发机上使用，不参与工具箱运行。
#  用法：powershell -NoProfile -File tools\norm.ps1 文件1 文件2 ...
#        powershell -NoProfile -File tools\norm.ps1 lib\*.bat
# ================================================================
param(
    [Parameter(Mandatory = $true, ValueFromRemainingArguments = $true)][string[]]$Files
)

$utf8 = New-Object System.Text.UTF8Encoding($false)
$total = 0

foreach ($pattern in $Files) {
    $items = @(Get-ChildItem -Path $pattern -File -ErrorAction SilentlyContinue)
    if ($items.Count -eq 0) { Write-Host ("SKIP  " + $pattern); continue }

    foreach ($f in $items) {
        $text = [System.IO.File]::ReadAllText($f.FullName, [System.Text.Encoding]::UTF8)
        # BOM 字符被 ReadAllText 吃掉后不会残留，这里再兜一次
        $text = $text.TrimStart([char]0xFEFF)
        $text = $text -replace "`r`n", "`n"
        $text = $text -replace "`r", "`n"
        $text = $text -replace "`n", "`r`n"
        [System.IO.File]::WriteAllText($f.FullName, $text, $utf8)

        $bytes = [System.IO.File]::ReadAllBytes($f.FullName)
        $crlf = 0
        $bare = 0
        for ($i = 0; $i -lt $bytes.Length; $i++) {
            if ($bytes[$i] -eq 10) {
                if ($i -gt 0 -and $bytes[$i - 1] -eq 13) { $crlf++ } else { $bare++ }
            }
        }
        $bom = ""
        if ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) { $bom = "  [BOM!]" }
        Write-Host ("OK    {0,-32} {1,8} bytes  CRLF={2}  bareLF={3}{4}" -f $f.Name, $bytes.Length, $crlf, $bare, $bom)
        $total++
    }
}

Write-Host ("---- " + $total + " file(s) ----")

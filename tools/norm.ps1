# ================================================================
#  norm.ps1 - build helper: normalise files to UTF-8 (no BOM) + CRLF
#  Purpose: every .bat / .vbs / .ps1 / .txt in this project is UTF-8
#           with CRLF. Writing them through this script avoids stray
#           BOMs or bare LF introduced by editors, both of which break
#           cmd parsing.
#  Development machine only, never part of the toolbox runtime.
#  Usage: powershell -NoProfile -File tools\norm.ps1 file1 file2 ...
#         powershell -NoProfile -File tools\norm.ps1 lib\*.bat
#
#  Must stay pure ASCII: see the note in lib\readkey.ps1.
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
        # ReadAllText eats the BOM, strip a leftover one just in case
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

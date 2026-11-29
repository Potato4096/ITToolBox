# ================================================================
#  norm.ps1 - build helper: normalise line endings to CRLF
#  Purpose: cmd's parser is unhappy with bare LF in .bat files, and the
#           repo style is CRLF everywhere. This rewrites files with CRLF
#           and strips a stray UTF-8 BOM.
#
#  IMPORTANT: the rewrite is done at BYTE level (ISO-8859-1 maps every
#  byte to one char and back), so the file's own encoding is preserved.
#  That matters because the text packs in i18n\ and data\ are GBK, not
#  UTF-8 - decoding them as UTF-8 here would corrupt every Chinese char.
#
#  It also reports non-ASCII bytes per file: every .bat/.vbs/.ps1 must
#  show 0, while .txt packs are expected to have plenty.
#
#  Development machine only, never part of the toolbox runtime.
#  Usage: powershell -NoProfile -File tools\norm.ps1 file1 file2 ...
#         powershell -NoProfile -File tools\norm.ps1 lib\*.bat
#
#  Must stay pure ASCII: see the note in lib\readkey.ps1.
# ================================================================
param(
    [Parameter(Mandatory = $true, ValueFromRemainingArguments = $true)][string[]]$Files
)

$latin1 = [System.Text.Encoding]::GetEncoding(28591)
$total = 0

foreach ($pattern in $Files) {
    $items = @(Get-ChildItem -Path $pattern -File -ErrorAction SilentlyContinue)
    if ($items.Count -eq 0) { Write-Host ("SKIP  " + $pattern); continue }

    foreach ($f in $items) {
        $bytes = [System.IO.File]::ReadAllBytes($f.FullName)

        $bom = ""
        if ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) {
            $bom = "  [BOM stripped]"
            $bytes = $bytes[3..($bytes.Length - 1)]
        }

        $hi = 0
        for ($i = 0; $i -lt $bytes.Length; $i++) { if ($bytes[$i] -gt 0x7E) { $hi++ } }

        # Byte <-> char one to one, so no decoding happens at all.
        $text = $latin1.GetString($bytes)
        $text = $text -replace "`r`n", "`n"
        $text = $text -replace "`r", "`n"
        $text = $text -replace "`n", "`r`n"
        [System.IO.File]::WriteAllBytes($f.FullName, $latin1.GetBytes($text))

        $bytes = [System.IO.File]::ReadAllBytes($f.FullName)
        $crlf = 0
        $bare = 0
        for ($i = 0; $i -lt $bytes.Length; $i++) {
            if ($bytes[$i] -eq 10) {
                if ($i -gt 0 -and $bytes[$i - 1] -eq 13) { $crlf++ } else { $bare++ }
            }
        }
        Write-Host ("OK    {0,-24} {1,7} B  CRLF={2,-4} bareLF={3,-3} nonASCII={4}{5}" -f $f.Name, $bytes.Length, $crlf, $bare, $hi, $bom)
        $total++
    }
}

Write-Host ("---- " + $total + " file(s) ----")

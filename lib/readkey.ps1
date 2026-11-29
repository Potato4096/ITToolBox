# ================================================================
#  readkey.ps1 - console single key reader (called by lib\input.bat)
#  Output: one marker line, parsed by the batch file
#    UP / DOWN / LEFT / RIGHT / ENTER / ESC / HOME / END / PGUP / PGDN
#    KEY:x  a printable character, x being the character itself
#    OTHER  any other key      FALLBACK  no console available
#  Why PowerShell: cmd cannot read arrow keys. This is the only key
#  reading implementation; every module reaches it through input.bat,
#  so replacing it later means touching one file only.
#
#  Must stay pure ASCII. PowerShell 5.1 decides the source encoding by
#  the BOM, so a BOM-less UTF-8 file with non-ASCII text would be read
#  as ANSI and garble. Keeping it ASCII removes the question entirely.
# ================================================================
$ErrorActionPreference = 'Stop'

# Testing hook: with IT_READKEY_FILE pointing at a text file, each call
# returns the first remaining line and drops it. That is the only way to
# drive this engine unattended - the real code path below needs a live
# console, so a letter key that the engine failed to translate could
# never be caught by the regression run. Leave the variable unset.
$seq = $env:IT_READKEY_FILE
if ($seq -and (Test-Path -LiteralPath $seq)) {
    $lines = @(Get-Content -LiteralPath $seq)
    if ($lines.Count -gt 0) {
        $first = [string]$lines[0]
        if ($lines.Count -gt 1) {
            Set-Content -LiteralPath $seq -Value $lines[1..($lines.Count - 1)] -Encoding ASCII
        } else {
            Remove-Item -LiteralPath $seq -Force
        }
        $first
        exit 0
    }
    'FALLBACK'
    exit 0
}

try {
    if ([Console]::IsInputRedirected) { 'FALLBACK'; exit 0 }
    $k = [Console]::ReadKey($true)

    switch ($k.Key.ToString()) {
        'UpArrow'    { 'UP';    exit 0 }
        'DownArrow'  { 'DOWN';  exit 0 }
        'LeftArrow'  { 'LEFT';  exit 0 }
        'RightArrow' { 'RIGHT'; exit 0 }
        'Enter'      { 'ENTER'; exit 0 }
        'Escape'     { 'ESC';   exit 0 }
        'Home'       { 'HOME';  exit 0 }
        'End'        { 'END';   exit 0 }
        'PageUp'     { 'PGUP';  exit 0 }
        'PageDown'   { 'PGDN';  exit 0 }
        'Backspace'  { 'BACK';  exit 0 }
        'Spacebar'   { 'SPACE'; exit 0 }
        default {
            # A printable character is reported as KEY:<char> and nothing
            # else: which character means which item is decided by the
            # menu's own key table, never here. Hard coding digits or 'q'
            # in this spot used to break the letter keys of the tools
            # group - L and H simply did nothing in arrow key mode.
            $c = $k.KeyChar
            if ($c -match '^[0-9A-Za-z]$') { 'KEY:' + $c }
            else { 'OTHER' }
        }
    }
}
catch {
    'FALLBACK'
}

# ================================================================
#  readkey.ps1 - 控制台单键读取助手（由 lib\input.bat 调用）
#  输出：一行标记字符串，交给批处理解析
#    UP / DOWN / LEFT / RIGHT / ENTER / ESC / HOME / END / PGUP / PGDN
#    D0-D9（数字键）  QUIT（q 键）  OTHER（其它键）  FALLBACK（无控制台）
#  说明：BAT 无法直接读取方向键，故以 PowerShell 的 ReadKey 作为
#        唯一的按键读取实现，全部模块通过 input.bat 间接使用，
#        后续若要替换为原生小程序，只需改 input.bat 一处。
# ================================================================
$ErrorActionPreference = 'Stop'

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
            $c = $k.KeyChar
            if ($c -match '^[0-9]$') { 'D' + $c }
            elseif ($c -eq 'q' -or $c -eq 'Q') { 'QUIT' }
            else { 'OTHER' }
        }
    }
}
catch {
    'FALLBACK'
}

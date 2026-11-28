<#
  lab.ps1 - 机房维护辅助（进程扫描与列表）
  ----------------------------------------------------------------
  用法：
    powershell -NoProfile -ExecutionPolicy Bypass -File lab.ps1 -Action scan -ListFile "..\data\classroom-apps.txt"
    powershell -NoProfile -ExecutionPolicy Bypass -File lab.ps1 -Action list
  输出：管道分隔的纯文本，交给 BAT 解析与排版
    scan -> PID|进程名|文件描述
    list -> PID|进程名|内存MB|文件描述
  职责：只做"找出是哪些进程"，不做结束动作。结束由调用方先行确认后执行，
        保证用户看到的就是将被结束的清单。
#>
param(
    [ValidateSet('scan', 'list')]
    [string]$Action = 'scan',
    [string]$ListFile = '',
    [int]$Top = 20
)

$ErrorActionPreference = 'SilentlyContinue'
try { [Console]::OutputEncoding = [System.Text.Encoding]::GetEncoding(936) } catch { }

function Clean {
    param([string]$Text)
    if (-not $Text) { return '' }
    # 去掉会干扰 BAT 解析的字符（括号、重定向、管道、转义符等）
    $s = $Text.Trim() -replace '\|', '/' -replace '[\r\n\t]', ' '
    $s = $s -replace '[()<>^&%!]', ''
    $s = $s -replace '\s+', ' '
    if ($s.Length -gt 40) { $s = $s.Substring(0, 40) + '...' }
    return $s
}

if ($Action -eq 'list') {
    # 按占用内存排序，给出一个方便定位的进程列表
    Get-Process | Where-Object { $_.Id -gt 4 } |
        Sort-Object -Property WorkingSet64 -Descending |
        Select-Object -First $Top |
        ForEach-Object {
            $mb = [math]::Round($_.WorkingSet64 / 1MB, 1)
            '{0}|{1}.exe|{2}|{3}' -f $_.Id, $_.ProcessName, $mb, ''
        }
    exit 0
}

# ---------------- scan：匹配机房管理类软件 ----------------
$names = New-Object System.Collections.Generic.List[string]
if ($ListFile -and (Test-Path -LiteralPath $ListFile)) {
    foreach ($raw in (Get-Content -LiteralPath $ListFile -Encoding Default)) {
        $line = $raw.Trim()
        if ($line -eq '' -or $line.StartsWith(';')) { continue }
        $n = ($line -split '\|')[0].Trim()
        if ($n -ne '') { $names.Add($n) }
    }
}

# 文件描述里出现这些词，多半是课堂教学管理类软件
$keywords = @('教室', '课堂', '教学', '机房', '学生端', '教师端', '广播', 'Classroom', 'NetClass', 'School', 'Tutor')

$result = New-Object System.Collections.Generic.List[object]
foreach ($p in (Get-CimInstance Win32_Process)) {
    if ($p.ProcessId -le 4) { continue }
    $desc = $p.Description
    $hit = $false

    foreach ($n in $names) {
        if ($p.Name -and $p.Name -ieq $n) { $hit = $true; break }
    }
    if (-not $hit -and $desc) {
        foreach ($k in $keywords) {
            if ($desc -like ('*' + $k + '*')) { $hit = $true; break }
        }
    }
    if ($hit) {
        $clean = Clean $desc
        if ($clean -ieq $p.Name) { $clean = '' }
        $result.Add([pscustomobject]@{
                Pid  = $p.ProcessId
                Name = $p.Name
                Desc = $clean
            })
    }
}

$result | Sort-Object -Property Name | ForEach-Object {
    '{0}|{1}|{2}' -f $_.Pid, $_.Name, $_.Desc
}
exit 0

<#
    power.ps1 - 电源能力查询与睡眠执行
    ------------------------------------------------------------
    为什么需要这个脚本：

    1) 睡眠不能用 rundll32 实现
       rundll32 powrprof.dll,SetSuspendState 0,1,0 是流传最广的写法，但
       rundll32 的入口签名与 SetSuspendState 并不匹配，参数字节会被错位解析，
       在已启用休眠的系统上往往直接执行"休眠"而不是"睡眠"（内存写入磁盘、
       断电重启，与用户预期完全不同）。这里改为 P/Invoke 直接调用 powrprof，
       三个参数严格按 BOOLEAN(1 字节) 传递：
           hibernate           = 0  进入睡眠而不是休眠
           forceCritical       = 0  不强制，允许其他程序拒绝
           disableWakeEvent    = 0  保留键盘/鼠标唤醒能力（设 1 会导致
                                    睡眠后只能按电源键唤醒）

    2) 电源能力必须实测，不能猜
       powercfg /a 才反映这台机器真实支持的状态。台式机常见 S3 被固件关闭、
       休眠被关闭，盲目执行只会失败。本脚本解析它的输出，供界面判断。

    接口：
        -Action status   打印电源能力摘要（默认）
        -Action sleep    进入睡眠；成功时本进程被系统挂起，唤醒后继续

    输出为直接写控制台，中文走 Unicode 控制台 API，不会被代码页影响。
    ============================================================
#>

param(
    [ValidateSet('status', 'sleep')]
    [string]$Action = 'status'
)

$ErrorActionPreference = 'Stop'

# ------------------------------------------------------------ 电源状态解析
function Get-PowerStates {
    $raw = @()
    try { $raw = @(& powercfg.exe /a 2>$null | ForEach-Object { [string]$_ }) } catch { }

    $avail = New-Object System.Collections.ArrayList
    $unavail = New-Object System.Collections.ArrayList
    $mode = ''

    foreach ($line in $raw) {
        $t = $line.Trim()
        if ($t -match '此系统上有以下睡眠状态|following sleep states are available') { $mode = 'a'; continue }
        if ($t -match '此系统上没有以下睡眠状态|following sleep states are not available') { $mode = 'u'; continue }
        if ($t.Length -eq 0) { continue }
        # 条目行固定 4 空格缩进；原因行以 tab 或更多空格缩进，跳过
        if ($line -notmatch '^\s{4}\S') { continue }
        if ($mode -eq 'a') { [void]$avail.Add($t) }
        elseif ($mode -eq 'u') { [void]$unavail.Add($t) }
    }

    return @{ Available = $avail; Unavailable = $unavail }
}

function Find-State {
    param($List, [string]$Pattern)
    foreach ($x in $List) {
        if ($x -match $Pattern) { return $x }
    }
    return $null
}

# ------------------------------------------------------------ 状态页
function Show-Status {
    $st = Get-PowerStates

    $fw = $env:firmware_type
    if (-not $fw) { $fw = '未知' }

    $sleep = Find-State $st.Available '待机|Standby'
    $hib = Find-State $st.Available '休眠|Hibernate'
    $fast = Find-State $st.Available '快速启动|Fast Startup|Fast startup'
    $hyb = Find-State $st.Available '混合睡眠|Hybrid Sleep|Hybrid sleep'

    Write-Host ' '
    Write-Host '   固件类型        ' -NoNewline
    if ($fw -eq 'UEFI') {
        Write-Host ($fw + '    支持重启到 BIOS') -ForegroundColor Green
    } else {
        Write-Host ($fw + '    不支持重启到 BIOS') -ForegroundColor Yellow
    }

    Write-Host '   睡眠（待机）    ' -NoNewline
    if ($sleep) {
        Write-Host ('可用    ' + $sleep) -ForegroundColor Green
    } else {
        Write-Host '不可用  固件未提供待机状态' -ForegroundColor Yellow
    }

    Write-Host '   休眠            ' -NoNewline
    if ($hib) {
        Write-Host '可用' -ForegroundColor Green
    } else {
        Write-Host '不可用  需先执行 powercfg /hibernate on' -ForegroundColor Yellow
    }

    Write-Host '   快速启动        ' -NoNewline
    if ($fast) {
        Write-Host '可用' -ForegroundColor Green
    } else {
        Write-Host '不可用' -ForegroundColor Yellow
    }

    Write-Host '   混合睡眠        ' -NoNewline
    if ($hyb) {
        Write-Host '可用' -ForegroundColor Green
    } else {
        Write-Host '不可用' -ForegroundColor Yellow
    }

    if ($st.Unavailable.Count -gt 0) {
        Write-Host ' '
        Write-Host '   不可用的状态：' -ForegroundColor DarkGray
        foreach ($u in $st.Unavailable) {
            Write-Host ('     - ' + $u) -ForegroundColor DarkGray
        }
    }

    Write-Host ' '
    Write-Host '   完整信息可在命令行执行 powercfg /a 查看。' -ForegroundColor DarkGray
}

# ------------------------------------------------------------ 睡眠
function Invoke-Sleep {
    $st = Get-PowerStates
    $sleep = Find-State $st.Available '待机|Standby'
    if (-not $sleep) {
        Write-Host ' '
        Write-Host '   本机未提供可用的待机（睡眠）状态，无法进入睡眠。' -ForegroundColor Yellow
        Write-Host '   可在"电源与睡眠能力"页查看固件支持的状态。' -ForegroundColor DarkGray
        exit 1
    }

    Add-Type -Namespace ITB -Name PowerApi -MemberDefinition @'
[DllImport("powrprof.dll", SetLastError = true)]
public static extern byte SetSuspendState(byte hibernate, byte forceCritical, byte disableWakeEvent);
'@

    Write-Host ' '
    Write-Host '   正在进入睡眠，按电源键或键盘即可唤醒...' -ForegroundColor Cyan
    Start-Sleep -Milliseconds 700

    # 参数 0,0,0：睡眠 / 不强制 / 保留唤醒事件
    $rc = [ITB.PowerApi]::SetSuspendState([byte]0, [byte]0, [byte]0)
    if ($rc -eq 0) {
        $err = [System.Runtime.InteropServices.Marshal]::GetLastWin32Error()
        Write-Host ' '
        Write-Host ('   进入睡眠失败（错误码 ' + $err + '）。') -ForegroundColor Red
        Write-Host '   常见原因：当前有程序持有唤醒锁、电源策略被组策略限制。' -ForegroundColor DarkGray
        exit 1
    }
    # 成功时系统已挂起，唤醒后从这里继续
    exit 0
}

switch ($Action) {
    'status' { Show-Status }
    'sleep' { Invoke-Sleep }
}

<#
  info.ps1 - 系统与硬件信息采集
  ----------------------------------------------------------------
  用法：powershell -NoProfile -ExecutionPolicy Bypass -File info.ps1 -Section overview
  参数：-Section overview | os | account | cpu | memory | disk | gpu
  职责：只负责"取数据并排版打印"，不做菜单、不做交互。
        配色由调用方（BAT）决定，本脚本使用控制台默认色。
  编码：本文件为 UTF-8 with BOM，PowerShell 5.1 可正确识别中文。
#>
param(
    [ValidateSet('overview', 'os', 'account', 'cpu', 'memory', 'disk', 'gpu')]
    [string]$Section = 'overview'
)

$ErrorActionPreference = 'SilentlyContinue'
try { [Console]::OutputEncoding = [System.Text.Encoding]::GetEncoding(936) } catch { }

# ---------------- 排版助手 ----------------
function Get-DisplayWidth {
    param([string]$Text)
    if (-not $Text) { return 0 }
    $w = 0
    foreach ($ch in $Text.ToCharArray()) {
        $c = [int]$ch
        if (($c -ge 0x1100 -and $c -le 0x115F) -or ($c -ge 0x2E80 -and $c -le 0xA4CF) -or
            ($c -ge 0xAC00 -and $c -le 0xD7A3) -or ($c -ge 0xF900 -and $c -le 0xFAFF) -or
            ($c -ge 0xFE30 -and $c -le 0xFE6F) -or ($c -ge 0xFF00 -and $c -le 0xFF60) -or
            ($c -ge 0xFFE0 -and $c -le 0xFFE6)) { $w += 2 } else { $w += 1 }
    }
    return $w
}

function Line {
    param([string]$Label, [string]$Value)
    $pad = 12 - (Get-DisplayWidth $Label)
    if ($pad -lt 1) { $pad = 1 }
    Write-Host ('   ' + $Label + (' ' * $pad) + $Value)
}

function Note {
    param([string]$Text)
    Write-Host ('   ' + $Text) -ForegroundColor DarkGray
}

function Head {
    param([string]$Text)
    Write-Host ' '
    Write-Host ('   ' + $Text) -ForegroundColor Cyan
}

function Or {
    param($Value, [string]$Default = '未获取')
    if ($null -eq $Value) { return $Default }
    $s = ([string]$Value).Trim()
    if ($s -eq '') { return $Default }
    return $s
}

function GB {
    param($Bytes)
    if (-not $Bytes) { return '未知' }
    return ('{0:N1} GB' -f ($Bytes / 1GB))
}

# ---------------- 各分区 ----------------
function Show-Overview {
    $os = Get-CimInstance Win32_OperatingSystem
    $cs = Get-CimInstance Win32_ComputerSystem
    $bios = Get-CimInstance Win32_BIOS
    $bb = Get-CimInstance Win32_BaseBoard
    $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1

    Head '本机标识'
    Line '计算机名' $env:COMPUTERNAME
    Line '登录用户' ($env:USERDOMAIN + '\' + $env:USERNAME)
    Line '制造商' (Or $cs.Manufacturer)
    Line '型号' (Or $cs.Model)
    Line '序列号' (Or $bios.SerialNumber)
    Line '主板' ((Or $bb.Manufacturer '') + ' ' + (Or $bb.Product ''))
    if ($bb.SerialNumber) { Line '主板编号' $bb.SerialNumber }

    Head '系统与运行状态'
    Line '操作系统' (Or $os.Caption)
    Line '版本号' ($(Or $os.Version) + '   内部版本 ' + $(Or $os.BuildNumber))
    if ($os.InstallDate) {
        Line '安装时间' (([DateTime]$os.InstallDate).ToString('yyyy-MM-dd'))
    }
    $boot = $null
    try { $boot = [DateTime]$os.LastBootUpTime } catch { }
    if ($boot) {
        Line '上次启动' ($boot.ToString('yyyy-MM-dd HH:mm'))
        $span = (Get-Date) - $boot
        Line '已运行' ('{0} 天 {1} 小时 {2} 分' -f $span.Days, $span.Hours, $span.Minutes)
    }

    Head '核心配置'
    Line '处理器' (Or $cpu.Name)
    Line '物理核心' ((Or $cpu.NumberOfCores) + ' 核   逻辑 ' + (Or $cpu.NumberOfLogicalProcessors) + ' 线程')
    Line '内存' ((GB $cs.TotalPhysicalMemory) + '   可用 ' + (GB ([double]$os.FreePhysicalMemory * 1KB)))
    $d = Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' | Select-Object -First 1
    if ($d) { Line '系统盘' ($d.DeviceID + '  ' + (GB $d.Size) + '   可用 ' + (GB $d.FreeSpace)) }
}

function Show-Os {
    $os = Get-CimInstance Win32_OperatingSystem
    Head '操作系统'
    Line '名称' (Or $os.Caption)
    Line '版本' (Or $os.Version)
    Line '内部版本' (Or $os.BuildNumber)
    Line '系统类型' (Or $os.OSArchitecture)
    Line '安装时间' $(if ($os.InstallDate) { ([DateTime]$os.InstallDate).ToString('yyyy-MM-dd HH:mm') } else { '未获取' })
    Line '系统目录' (Or $os.SystemDirectory)
    $lang = '未知'
    try { $lang = [System.Globalization.CultureInfo]::GetCultureInfo([int]$os.OSLanguage).DisplayName } catch { }
    Line '系统语言' $lang
    Line '注册用户' (Or $os.RegisteredUser)
    $boot = $null
    try { $boot = [DateTime]$os.LastBootUpTime } catch { }
    if ($boot) {
        Head '运行状态'
        Line '上次启动' ($boot.ToString('yyyy-MM-dd HH:mm'))
        $span = (Get-Date) - $boot
        Line '已运行' ('{0} 天 {1} 小时 {2} 分' -f $span.Days, $span.Hours, $span.Minutes)
    }
    Note '以上信息可直接用于填写机房设备登记表'
}

function Show-Account {
    $cs = Get-CimInstance Win32_ComputerSystem
    Head '计算机'
    Line '计算机名' $env:COMPUTERNAME
    Line '所属域' (Or $cs.Domain)
    if ($cs.PartOfDomain) { Line '网络类型' '已加入域' } else { Line '网络类型' '工作组' }
    Head '当前登录用户'
    Line '用户名' $env:USERNAME
    Line '用户域' (Or $env:USERDOMAIN)
    Line '用户目录' (Or $env:USERPROFILE)
    $admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    if ($admin) { Line '权限级别' '管理员' } else { Line '权限级别' '标准用户（受限）' }
}

function Show-Cpu {
    $c = Get-CimInstance Win32_Processor
    $one = $c | Select-Object -First 1
    Head '处理器'
    Line '型号' (Or $one.Name)
    Line '制造商' (Or $one.Manufacturer)
    Line '物理核心' (Or $one.NumberOfCores)
    Line '逻辑处理器' (Or $one.NumberOfLogicalProcessors)
    if ($one.MaxClockSpeed) { Line '基准频率' ('{0:N0} MHz' -f $one.MaxClockSpeed) }
    if ($one.L3CacheSize) { Line '三级缓存' ('{0:N1} MB' -f ($one.L3CacheSize / 1KB)) }
    if ($one.L2CacheSize) { Line '二级缓存' ('{0:N1} MB' -f ($one.L2CacheSize / 1KB)) }
    Line '插槽' (Or $one.SocketDesignation)
    Line '处理器个数' (@($c).Count)
    if ($one.VirtualizationFirmwareEnabled) { Line '硬件虚拟化' '已启用' } else { Line '硬件虚拟化' '未启用或不可用' }
    Note '物理核心 × 插槽数 = 逻辑处理器（开启超线程时）'
}

function Show-Memory {
    $os = Get-CimInstance Win32_OperatingSystem
    $totalKB = [double]$os.TotalVisibleMemorySize
    $freeKB = [double]$os.FreePhysicalMemory
    $usedKB = $totalKB - $freeKB
    $pct = 0
    if ($totalKB -gt 0) { $pct = [math]::Round($usedKB / $totalKB * 100) }

    Head '内存使用'
    Line '总容量' ('{0:N1} GB' -f ($totalKB / 1MB))
    Line '已使用' ('{0:N1} GB  （{1}%）' -f ($usedKB / 1MB), $pct)
    Line '可用' ('{0:N1} GB' -f ($freeKB / 1MB))

    $sticks = Get-CimInstance Win32_PhysicalMemory
    if ($sticks) {
        Head ('内存条（共 ' + $sticks.Count + ' 条）')
        $i = 0
        foreach ($s in $sticks) {
            $i++
            $loc = Or $s.DeviceLocator ('插槽' + $i)
            $size = GB $s.Capacity
            $speed = ''
            if ($s.Speed) { $speed = '  ' + $s.Speed + ' MHz' }
            Line $loc ($size + $speed + '  ' + (Or $s.Manufacturer ''))
        }
    }
    else {
        Note '未能读取内存条明细（虚拟机或权限不足时常见）'
    }
}

function Show-Disk {
    Head '分区容量'
    $dl = Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3'
    if (-not $dl) {
        Note '未检测到本地固定磁盘'
    }
    else {
        foreach ($d in $dl) {
            $size = [double]$d.Size / 1GB
            $free = [double]$d.FreeSpace / 1GB
            $usedPct = 0
            if ($size -gt 0) { $usedPct = [math]::Round(($size - $free) / $size * 100) }
            Line $d.DeviceID ('{0:N1} GB   可用 {1:N1} GB   已用 {2}%' -f $size, $free, $usedPct)
            if ($d.VolumeName) { Note ('    卷标：' + $d.VolumeName) }
        }
    }

    Head '物理磁盘'
    $pd = Get-PhysicalDisk
    if ($pd) {
        foreach ($p in $pd) {
            $type = Or $p.MediaType '未知'
            switch ($type) {
                'SSD' { $type = '固态硬盘' }
                'HDD' { $type = '机械硬盘' }
                'Unspecified' { $type = '类型未知' }
            }
            Line '磁盘' ((Or $p.FriendlyName) + '   ' + $type + '   ' + (GB $p.Size))
        }
    }
    else {
        Note '无法读取物理磁盘类型（需要 Windows 8 及以上）'
    }
}

function Show-Gpu {
    $vc = Get-CimInstance Win32_VideoController
    if (-not $vc) { Note '未检测到显示适配器'; return }
    $i = 0
    foreach ($v in $vc) {
        $i++
        Head ('显示适配器 ' + $i)
        Line '名称' (Or $v.Name)
        if ($v.AdapterRAM -and $v.AdapterRAM -gt 0) { Line '显存' (GB $v.AdapterRAM) }
        Line '驱动版本' (Or $v.DriverVersion)
        if ($v.DriverDate) {
            $dd = $null
            try { $dd = [DateTime]$v.DriverDate } catch { }
            if ($dd) { Line '驱动日期' ($dd.ToString('yyyy-MM-dd')) }
        }
        if ($v.CurrentHorizontalResolution -and $v.CurrentVerticalResolution) {
            Line '当前分辨率' ($v.CurrentHorizontalResolution.ToString() + ' x ' + $v.CurrentVerticalResolution.ToString())
        }
        if ($v.CurrentRefreshRate -and $v.CurrentRefreshRate -gt 0) { Line '刷新率' ($v.CurrentRefreshRate + ' Hz') }
    }
    Note '集成显卡会与处理器共享内存，其显存数值仅供参考'
}

# ---------------- 分发 ----------------
switch ($Section) {
    'overview' { Show-Overview }
    'os' { Show-Os }
    'account' { Show-Account }
    'cpu' { Show-Cpu }
    'memory' { Show-Memory }
    'disk' { Show-Disk }
    'gpu' { Show-Gpu }
}
exit 0

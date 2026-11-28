<#
  elevate.ps1 - 提权器内核
  ----------------------------------------------------------------
  职责：判断当前进程是否具备管理员权限，并保证一条命令在管理员上下文执行。
        不包含任何业务逻辑，命令内容全部由调用方通过 IT_ELEV_CMD 传入。

  接口：
    -Check              仅检测，不弹窗；已是管理员 exit 0，否则 exit 1
    -OutFile <路径>      命令输出写入该文件
    -DryRun             只把将要执行的命令写入 OutFile，不真正执行（自动化测试用）
    -Command <命令>      直接以参数形式传入命令；留空则读环境变量 IT_ELEV_CMD

  行为：
    已是管理员 -> 原地执行，不新建窗口、不弹 UAC，返回命令的退出码
    普通权限   -> 用 UAC 拉起一个隐藏的 cmd 执行同一条命令，等待完成后返回

  退出码：
    0     命令成功
    非 0  命令自身的退出码
    1223  用户取消了 UAC 提权
    9009  提权器自身异常（没有收到命令、命令无法启动等）

  实现说明：
    这里直接使用 System.Diagnostics.Process，而不是 Start-Process。原因是
    PowerShell 5.1 的 Start-Process 会先把当前环境变量塞进一个字典再传给子
    进程，一旦环境里同时存在 HTTPS_PROXY 与 https_proxy（仅大小写不同，常见
    于装了 curl / python / git-bash 之类工具的机器），它会抛
    "已添加项。字典中的关键字:'HTTPS_PROXY'所添加的关键字:'https_proxy'"，
    整个提权链路因此失效。ProcessStartInfo 没有这个毛病。
    UseShellExecute + Verb=runas 也正是 UAC 提权所需的调用方式。

  测试开关：
    IT_ELEVATE_FAKE_ADMIN=1   假装已提权，用于验证原地执行分支，不触发 UAC

  注意：本文件必须保存为 UTF-8 with BOM，否则 PowerShell 5.1 会按 ANSI 读，中文乱码。
#>
param(
    [switch]$Check,
    [string]$Command = '',
    [string]$OutFile = '',
    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [System.Text.Encoding]::GetEncoding(936) } catch { }

# ------------------------------------------------------------ 权限判断
function Test-AdminNow {
    # 自动化测试钩子：模拟已提权，避免无人值守时弹出 UAC
    if ($env:IT_ELEVATE_FAKE_ADMIN -eq '1') { return $true }
    try {
        $id = [Security.Principal.WindowsIdentity]::GetCurrent()
        $pr = New-Object Security.Principal.WindowsPrincipal($id)
        return $pr.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    }
    catch {
        return $false
    }
}

$isAdmin = Test-AdminNow

if ($Check) {
    if ($isAdmin) { exit 0 }
    exit 1
}

# ------------------------------------------------------------ 取命令
$cmd = $Command
if (-not $cmd) { $cmd = [string]$env:IT_ELEV_CMD }
$cmd = $cmd.Trim()
if (-not $cmd) { Write-Host '  提权器：没有收到要执行的命令。'; exit 9009 }

if (-not $OutFile) { $OutFile = Join-Path $env:TEMP 'itb_elev_out.txt' }
$outDir = Split-Path -Parent $OutFile
if ($outDir -and -not (Test-Path -LiteralPath $outDir)) {
    try { New-Item -ItemType Directory -Path $outDir -Force | Out-Null } catch { }
}
if (Test-Path -LiteralPath $OutFile) { Remove-Item -LiteralPath $OutFile -Force -ErrorAction SilentlyContinue }

if ($DryRun) {
    $mode = '直接执行'
    if (-not $isAdmin) { $mode = '申请提权后执行' }
    $txt = '[试运行] ' + $mode + "`r`n[试运行] 命令：$cmd`r`n"
    [System.IO.File]::WriteAllText($OutFile, $txt, [System.Text.Encoding]::GetEncoding(936))
    exit 0
}

# 工作目录取工具箱根目录：提权子进程会继承它，命令里就能用相对路径
$cwd = $env:IT_ROOT
if (-not $cwd -or -not (Test-Path -LiteralPath $cwd)) { $cwd = (Get-Location).Path }

# cmd /s /c 表示只剥掉最外层一对引号，内部引号原样交给命令；
# 整条命令用括号包住再重定向，多命令（a & b）的输出才不会只抓到最后一条。
$shell = $env:ComSpec
if (-not $shell) { $shell = 'cmd.exe' }

$psi = New-Object System.Diagnostics.ProcessStartInfo
$psi.FileName = $shell
$psi.Arguments = '/s /c "(' + $cmd + ') > "' + $OutFile + '" 2>&1"'
$psi.WorkingDirectory = $cwd
$psi.CreateNoWindow = $true

if ($isAdmin) {
    # 已经是管理员：原地执行，不产生新窗口、不弹 UAC
    $psi.UseShellExecute = $false
}
else {
    # 普通权限：UAC 拉起隐藏的 cmd，执行完把控制权交回本窗口
    $psi.UseShellExecute = $true
    $psi.Verb = 'runas'
    $psi.WindowStyle = 'Hidden'
}

$code = 1
try {
    $proc = [System.Diagnostics.Process]::Start($psi)
    if ($null -ne $proc) { $proc.WaitForExit() }
    $code = $null
    if ($null -ne $proc) {
        try { $code = $proc.ExitCode } catch { $code = $null }
    }
    # 走了 ShellExecute 时个别环境取不到退出码，用输出文件是否生成来兜底判断
    if ($null -eq $code) {
        if (Test-Path -LiteralPath $OutFile) { $code = 0 } else { $code = 1 }
    }
}
catch {
    if ($isAdmin) {
        Write-Host ('  提权器：命令未能启动（' + $_.Exception.Message + '）')
        exit 9009
    }
    Write-Host '  已取消管理员权限申请，操作未执行。'
    exit 1223
}

exit $code

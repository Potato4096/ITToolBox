# ================================================================
#  elevate.ps1 - the PowerShell elevation engine
#  Job: the two jumps plain batch cannot express.
#         1) asking UAC for an administrator console
#         2) creating a console under another identity and putting it
#            back into the session the user is looking at
#       It holds no policy of its own: the caller already decided which
#       target to use and only calls this file when lib\env.bat says the
#       method is available.
#
#  Called by lib\elevate.bat:
#    ... -File elevate.ps1 -Target Admin  -Cwd <dir>
#    ... -File elevate.ps1 -Register -Target System -Cwd <dir> -Result <f>
#                                        (administrator side: build the host)
#    ... -File elevate.ps1 -Target System -Cwd <dir>    (must run as SYSTEM)
#    ... -File elevate.ps1 -Target TrustedInstaller     (must run as SYSTEM)
#
#  Exit codes:
#     0     console created
#     1     the API refused (elevation failed for a reason other than UAC)
#     1223  the user closed the UAC prompt
#     3     started under the wrong identity (System/TI need SYSTEM first)
#     4     could not duplicate the token
#     5     TrustedInstaller service or process not available
#     6     could not create the process
#     2     -Register only: the ScheduledTasks cmdlets are missing
#
#  Why the session move is needed: a task registered with a SYSTEM
#  principal runs in session 0, which the logged on user never sees.
#  Duplicating the token, rewriting its session id to the active console
#  session (SeTcbPrivilege) and passing lpDesktop = winsta0\default is the
#  documented way to get a visible SYSTEM console back on the desktop.
#
#  Encoding: pure ASCII on purpose, same rule as every other script here.
#  Windows PowerShell reads a BOM-less .ps1 as ANSI, and ASCII is the only
#  byte range that is identical in every ANSI code page.
# ================================================================

param(
    [string]$Target = 'Admin',
    [string]$Cwd = '',
    [string]$Run = '',
    [string]$Out = '',
    [switch]$Register,
    [string]$Result = '',
    [int]$WaitSeconds = 40
)

$ErrorActionPreference = 'Stop'

$script:LogFile = Join-Path $env:TEMP 'itbtoolbox-elevate.log'

function Write-Log([string]$text) {
    try {
        $line = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss') + '  ' + $text
        Add-Content -Path $script:LogFile -Value $line -ErrorAction SilentlyContinue
    } catch { }
}

function Quit-With([int]$code, [string]$text) {
    Write-Log $text
    if ($Result) {
        try { Set-Content -LiteralPath $Result -Value ([string]$code) -Encoding ASCII } catch { }
    }
    try { [Console]::Error.WriteLine($text) } catch { }
    exit $code
}

if (-not $Cwd) { $Cwd = (Get-Location).Path }
# A bare drive ("D:") is what is left after a caller strips the trailing
# separator to keep it out of the command line; put it back so "cd /d"
# lands on the root and not on whatever directory that drive last had.
if ($Cwd -match '^[A-Za-z]:$') { $Cwd = $Cwd + '\' }
if (-not (Test-Path -LiteralPath $Cwd)) { $Cwd = $env:SystemRoot }

$shell = $env:ComSpec
if (-not $shell) { $shell = 'C:\Windows\System32\cmd.exe' }

$psExe = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
if (-not (Test-Path -LiteralPath $psExe)) { $psExe = 'powershell.exe' }

# ------------------------------------------------------------ task host
# Administrator side of the SYSTEM route.
#
# A batch file cannot express this: the task service stores the action as a
# single command line, and every quote inside it is a chance for "the task
# runs but nothing happens". The ScheduledTasks cmdlets take the program and
# its arguments as two separate parameters and do the quoting themselves, so
# the whole job is one Register-ScheduledTask call:
#
#     New-ScheduledTaskAction        -Execute powershell.exe -Argument ...
#     New-ScheduledTaskPrincipal     -UserId SYSTEM -LogonType ServiceAccount
#     Register-ScheduledTask / Start-ScheduledTask / Unregister-ScheduledTask
#
# The action is this very script with -Target System, so the SYSTEM side is
# the same code that has always done the session move. It reports back by
# writing its exit code into -Result; polling that file is what tells us the
# task really ran, instead of guessing from the task state.
#
# Return codes are read by lib\elevate.bat, which walks a chain:
#   0  console created
#   1  the task ran but reported a failure, or never reported at all
#   2  the ScheduledTasks cmdlets are missing (Windows 7 and earlier)
#   4  the task service refused to register or start the task
# 2 and 4 mean "this link is unusable", so the caller tries schtasks.exe.
# 1 means the link worked and the job still failed, so there is no point in
# asking a second host to do the same thing.
if ($Register) {
    foreach ($c in @('New-ScheduledTaskAction', 'New-ScheduledTaskPrincipal',
                     'New-ScheduledTaskSettingsSet', 'New-ScheduledTask',
                     'Register-ScheduledTask', 'Start-ScheduledTask',
                     'Get-ScheduledTask', 'Unregister-ScheduledTask')) {
        if (-not (Get-Command $c -ErrorAction SilentlyContinue)) {
            Write-Log ('ScheduledTasks cmdlet unavailable: ' + $c)
            exit 2
        }
    }

    $self = $PSCommandPath
    if (-not $self) { $self = $MyInvocation.MyCommand.Definition }

    if (-not $Result) { $Result = Join-Path $env:TEMP 'itb_console.txt' }
    if (Test-Path -LiteralPath $Result) {
        Remove-Item -LiteralPath $Result -Force -ErrorAction SilentlyContinue
    }

    # A directory that ends in a backslash would escape the closing quote of
    # the command line, so trim it. The child puts the separator back when
    # what it receives is a bare drive letter.
    if ($Cwd.Length -gt 1 -and $Cwd.EndsWith('\')) { $Cwd = $Cwd.TrimEnd('\') }

    $argLine = '-NoProfile -ExecutionPolicy Bypass -File "' + $self + '" -Target ' +
               $Target + ' -Cwd "' + $Cwd + '" -Result "' + $Result + '"'

    if ($env:IT_ELEV_TASK_DRYRUN -eq '1') {
        Write-Output ('[dry-run] ' + $psExe + ' ' + $argLine)
        exit 0
    }

    $taskName = 'ITToolBox' + (Get-Random -Minimum 10000 -Maximum 99999)
    Write-Log ('registering ' + $taskName + ' for ' + $Target)

    # "SYSTEM" and "NT AUTHORITY\SYSTEM" resolve to the same account; the
    # short form is not accepted by every build, so try it and fall back.
    $principal = $null
    foreach ($acct in @('SYSTEM', 'NT AUTHORITY\SYSTEM')) {
        try {
            $principal = New-ScheduledTaskPrincipal -UserId $acct -LogonType ServiceAccount -ErrorAction Stop
            break
        } catch { }
    }
    if (-not $principal) {
        Quit-With 4 'cannot build a SYSTEM principal'
    }

    try {
        $action = New-ScheduledTaskAction -Execute $psExe -Argument $argLine
        $settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Minutes 10)
        $task = New-ScheduledTask -Action $action -Principal $principal -Settings $settings
        Register-ScheduledTask -TaskName $taskName -InputObject $task -Force -ErrorAction Stop | Out-Null
        Start-ScheduledTask -TaskName $taskName -ErrorAction Stop
    } catch {
        $msg = $_.Exception.Message
        Write-Log ('task registration failed: ' + $msg)
        try { Unregister-ScheduledTask -TaskName $taskName -Confirm:$false -ErrorAction Stop | Out-Null } catch { }
        Quit-With 4 ('cannot register the SYSTEM task: ' + $msg)
    }

    # Wait for the verdict. 250 ms per round, the timeout is generous because
    # the task service can be slow to start the first instance after boot.
    $rc = 1
    $deadline = (Get-Date).AddSeconds($WaitSeconds)
    while ((Get-Date) -lt $deadline) {
        Start-Sleep -Milliseconds 250
        if (-not (Test-Path -LiteralPath $Result)) { continue }
        $text = ''
        try { $text = [string](Get-Content -LiteralPath $Result -TotalCount 1 -ErrorAction Stop) } catch { }
        $text = $text.Trim()
        if (-not $text) { continue }
        $parsed = 1
        if ([int]::TryParse($text, [ref]$parsed)) { $rc = $parsed }
        break
    }

    # Never remove the task while its instance is still running: the task
    # service owns the process tree, and deleting a live task can take the
    # console we just created down with it.
    for ($i = 0; $i -lt 40; $i++) {
        $state = ''
        try { $state = [string](Get-ScheduledTask -TaskName $taskName -ErrorAction Stop).State } catch { }
        if (-not $state -or $state -eq 'Ready') { break }
        Start-Sleep -Milliseconds 250
    }
    try { Unregister-ScheduledTask -TaskName $taskName -Confirm:$false -ErrorAction Stop | Out-Null } catch {
        Write-Log ('could not remove task ' + $taskName + ': ' + $_.Exception.Message)
    }
    if (Test-Path -LiteralPath $Result) {
        Remove-Item -LiteralPath $Result -Force -ErrorAction SilentlyContinue
    }

    Write-Log ('task ' + $taskName + ' finished, code ' + $rc)
    exit $rc
}

# ------------------------------------------------------------ administrator
# Start-Process -Verb RunAs raises the UAC prompt and leaves the new process
# in the user session by itself. Two shapes:
#   console  - return at once, the window belongs to the user from then on
#   command  - wait for it, because the caller wants the exit code and the
#              output, and only then hand both back
if ($Target -eq 'Admin') {
    $cmd = $Run
    if (-not $cmd) { $cmd = [string]$env:IT_ELEV_CMD }

    if (-not $cmd) {
        try {
            Start-Process -FilePath $shell -ArgumentList ('/k cd /d "' + $Cwd + '"') `
                -Verb RunAs -WorkingDirectory $Cwd | Out-Null
            exit 0
        } catch {
            $ex = $_.Exception
            if ($ex.InnerException) { $ex = $ex.InnerException }
            $code = 0
            if ($ex -is [System.ComponentModel.Win32Exception]) { $code = $ex.NativeErrorCode }
            if ($code -eq 1223 -or $ex.HResult -eq -2147023673) {
                Write-Log 'UAC cancelled by the user'
                exit 1223
            }
            Quit-With 1 ('admin elevation failed: ' + $ex.Message)
        }
    }

    # ---- command mode
    # Same three files as lib\elevate.vbs, on purpose: whichever engine ran,
    # the caller reads the same output file, and the two can stand in for
    # each other without the batch side knowing which one answered.
    $outFile = $Out
    if (-not $outFile) { $outFile = Join-Path $env:TEMP 'itb_elev_out.txt' }
    $doneFile = $outFile + '.done'
    $batFile = Join-Path (Split-Path -Parent $outFile) 'itb_elev_run.bat'

    foreach ($f in @($outFile, $doneFile, $batFile)) {
        try { if (Test-Path -LiteralPath $f) { Remove-Item -LiteralPath $f -Force -ErrorAction Stop } } catch { }
    }

    if ($env:IT_ELEV_DRYRUN -eq '1') {
        $who = 'standard user'
        if ($env:IT_ADMIN -eq '1') { $who = 'administrator' }
        $text = '[dry-run] permission: ' + $who + "`r`n" +
                '[dry-run] command: ' + $cmd + "`r`n"
        try { [IO.File]::WriteAllText($outFile, $text, [Text.Encoding]::Default) } catch { }
        exit 0
    }

    # The command goes into a temporary batch file instead of onto one
    # command line: commands carry quoted image names and paths, and nested
    # quoting is nearly impossible to align by hand. Letting cmd parse a file
    # gets it right for free, and %errorlevel% can be recorded there.
    $q = '"'
    $lines = @(
        '@echo off',
        'chcp 936 >nul 2>&1',
        ('call :__RUN 1>' + $q + $outFile + $q + ' 2>&1'),
        ('>' + $q + $doneFile + $q + ' echo %errorlevel%'),
        'exit /b 0',
        ':__RUN',
        $cmd
    )
    $body = ($lines -join "`r`n") + "`r`n"
    [IO.File]::WriteAllText($batFile, $body, [Text.Encoding]::Default)

    try {
        Start-Process -FilePath $shell -ArgumentList ('/s /c ' + $q + $batFile + $q) `
            -Verb RunAs -WorkingDirectory $Cwd -Wait -WindowStyle Hidden | Out-Null
    } catch {
        $ex = $_.Exception
        if ($ex.InnerException) { $ex = $ex.InnerException }
        $code = 0
        if ($ex -is [System.ComponentModel.Win32Exception]) { $code = $ex.NativeErrorCode }
        try { Remove-Item -LiteralPath $batFile -Force -ErrorAction SilentlyContinue } catch { }
        if ($code -eq 1223 -or $ex.HResult -eq -2147023673) {
            Write-Log 'UAC cancelled by the user'
            exit 1223
        }
        Write-Log ('admin command elevation failed: ' + $ex.Message)
        exit 1
    }

    $rc = 1
    if (Test-Path -LiteralPath $doneFile) {
        $line = ''
        try { $line = [string](Get-Content -LiteralPath $doneFile -TotalCount 1 -ErrorAction Stop) } catch { }
        $line = $line.Trim()
        $parsed = 1
        if ([int]::TryParse($line, [ref]$parsed)) { $rc = $parsed }
    }
    try { Remove-Item -LiteralPath $batFile -Force -ErrorAction SilentlyContinue } catch { }
    try { Remove-Item -LiteralPath $doneFile -Force -ErrorAction SilentlyContinue } catch { }
    Write-Log ('admin command finished, code ' + $rc)
    exit $rc
}

# ------------------------------------------------------------ system / TI
# Both targets need a SYSTEM host: schtasks (Vista+) or at (XP) started this
# script as SYSTEM already. Anything else is a caller mistake.
$id = [System.Security.Principal.WindowsIdentity]::GetCurrent()
if (-not $id.IsSystem) {
    Quit-With 3 ('must run as SYSTEM, current identity is ' + $id.Name)
}

Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;

public static class ITWin32
{
    public const uint TOKEN_ALL_ACCESS = 0x000F01FF;
    public const int SecurityImpersonation = 2;
    public const int TokenPrimary = 1;
    public const int TokenSessionId = 12;

    [StructLayout(LayoutKind.Sequential)]
    public struct LUID { public uint LowPart; public int HighPart; }

    [StructLayout(LayoutKind.Sequential)]
    public struct LUID_AND_ATTRIBUTES { public LUID Luid; public uint Attributes; }

    [StructLayout(LayoutKind.Sequential)]
    public struct TOKEN_PRIVILEGES { public uint PrivilegeCount; public LUID_AND_ATTRIBUTES Privileges; }

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    public struct STARTUPINFO
    {
        public int cb;
        public string lpReserved;
        public string lpDesktop;
        public string lpTitle;
        public int dwX;
        public int dwY;
        public int dwXSize;
        public int dwYSize;
        public int dwXCountChars;
        public int dwYCountChars;
        public int dwFillAttribute;
        public int dwFlags;
        public short wShowWindow;
        public short cbReserved2;
        public IntPtr lpReserved2;
        public IntPtr hStdInput;
        public IntPtr hStdOutput;
        public IntPtr hStdError;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct PROCESS_INFORMATION
    {
        public IntPtr hProcess;
        public IntPtr hThread;
        public int dwProcessId;
        public int dwThreadId;
    }

    [DllImport("kernel32.dll")]
    public static extern IntPtr GetCurrentProcess();

    [DllImport("kernel32.dll", SetLastError = true)]
    public static extern IntPtr OpenProcess(uint access, bool inherit, int pid);

    [DllImport("kernel32.dll", SetLastError = true)]
    public static extern bool CloseHandle(IntPtr handle);

    [DllImport("kernel32.dll")]
    public static extern uint WTSGetActiveConsoleSessionId();

    [DllImport("advapi32.dll", SetLastError = true)]
    public static extern bool OpenProcessToken(IntPtr process, uint access, out IntPtr token);

    [DllImport("advapi32.dll", SetLastError = true)]
    public static extern bool DuplicateTokenEx(IntPtr existing, uint access, IntPtr attributes,
        int level, int type, out IntPtr duplicate);

    [DllImport("advapi32.dll", SetLastError = true)]
    public static extern bool SetTokenInformation(IntPtr token, int infoClass, ref uint info, int length);

    [DllImport("advapi32.dll", SetLastError = true)]
    public static extern bool LookupPrivilegeValue(string system, string name, ref LUID luid);

    [DllImport("advapi32.dll", SetLastError = true)]
    public static extern bool AdjustTokenPrivileges(IntPtr token, bool disableAll,
        ref TOKEN_PRIVILEGES state, int length, IntPtr previous, IntPtr returned);

    [DllImport("advapi32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    public static extern bool CreateProcessAsUser(IntPtr token, string application, string commandLine,
        IntPtr processAttributes, IntPtr threadAttributes, bool inheritHandles, uint flags,
        IntPtr environment, string currentDirectory, ref STARTUPINFO startupInfo,
        out PROCESS_INFORMATION processInfo);

    [DllImport("advapi32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    public static extern bool CreateProcessWithTokenW(IntPtr token, uint logonFlags, string application,
        string commandLine, uint flags, IntPtr environment, string currentDirectory,
        ref STARTUPINFO startupInfo, out PROCESS_INFORMATION processInfo);
}
'@

# Enable one privilege on our own token. SYSTEM holds all of these but most
# of them start disabled, and the APIs refuse to act on a disabled one.
function Enable-Privilege([string]$name) {
    $luid = New-Object 'ITWin32+LUID'
    if (-not [ITWin32]::LookupPrivilegeValue($null, $name, [ref]$luid)) {
        Write-Log ('privilege not held: ' + $name)
        return $false
    }
    $item = New-Object 'ITWin32+LUID_AND_ATTRIBUTES'
    $item.Luid = $luid
    $item.Attributes = 2
    $state = New-Object 'ITWin32+TOKEN_PRIVILEGES'
    $state.PrivilegeCount = 1
    $state.Privileges = $item

    $h = [IntPtr]::Zero
    if (-not [ITWin32]::OpenProcessToken([ITWin32]::GetCurrentProcess(), 0x0028, [ref]$h)) {
        Write-Log ('OpenProcessToken failed for ' + $name)
        return $false
    }
    $ok = [ITWin32]::AdjustTokenPrivileges($h, $false, [ref]$state, 0, [IntPtr]::Zero, [IntPtr]::Zero)
    [void][ITWin32]::CloseHandle($h)
    return $ok
}

[void](Enable-Privilege 'SeDebugPrivilege')
[void](Enable-Privilege 'SeTcbPrivilege')
[void](Enable-Privilege 'SeAssignPrimaryTokenPrivilege')
[void](Enable-Privilege 'SeIncreaseQuotaPrivilege')
[void](Enable-Privilege 'SeImpersonatePrivilege')

$hToken = [IntPtr]::Zero
$hDup = [IntPtr]::Zero
$hProcess = [IntPtr]::Zero

if ($Target -eq 'TrustedInstaller') {
    # The service is demand start, so in the normal state there is no
    # process and nothing to take a token from. Starting it does not change
    # any configuration: stopping it again restores the original state.
    $tiExe = Join-Path $env:SystemRoot 'servicing\TrustedInstaller.exe'
    if (-not (Test-Path -LiteralPath $tiExe)) {
        Quit-With 5 'TrustedInstaller service is not installed'
    }
    $ti = @(Get-Process -Name 'TrustedInstaller' -ErrorAction SilentlyContinue)
    if ($ti.Count -eq 0) {
        Write-Log 'starting the TrustedInstaller service'
        try {
            Start-Process -FilePath (Join-Path $env:SystemRoot 'System32\sc.exe') -ArgumentList 'start', 'TrustedInstaller' -Wait -WindowStyle Hidden | Out-Null
        } catch {
            Write-Log ('sc start failed: ' + $_.Exception.Message)
        }
        for ($i = 0; $i -lt 60; $i++) {
            Start-Sleep -Milliseconds 250
            $ti = @(Get-Process -Name 'TrustedInstaller' -ErrorAction SilentlyContinue)
            if ($ti.Count -gt 0) { break }
        }
    }
    if ($ti.Count -eq 0) { Quit-With 5 'TrustedInstaller process did not start' }

    $hProcess = [ITWin32]::OpenProcess(0x0400, $false, $ti[0].Id)
    if ($hProcess -eq [IntPtr]::Zero) {
        Quit-With 5 ('OpenProcess on TrustedInstaller failed, error ' + [System.Runtime.InteropServices.Marshal]::GetLastWin32Error())
    }
    if (-not [ITWin32]::OpenProcessToken($hProcess, 0x0002 -bor 0x0008 -bor 0x0001, [ref]$hToken)) {
        Quit-With 5 ('OpenProcessToken failed, error ' + [System.Runtime.InteropServices.Marshal]::GetLastWin32Error())
    }
} else {
    if (-not [ITWin32]::OpenProcessToken([ITWin32]::GetCurrentProcess(), 0x0002 -bor 0x0008 -bor 0x0001, [ref]$hToken)) {
        Quit-With 4 ('OpenProcessToken failed, error ' + [System.Runtime.InteropServices.Marshal]::GetLastWin32Error())
    }
}

# A primary token is what a process needs; the one we hold is the token of
# an existing process, which may be impersonation only after duplication.
if (-not [ITWin32]::DuplicateTokenEx($hToken, 0x000F01FF, [IntPtr]::Zero, 2, 1, [ref]$hDup)) {
    Quit-With 4 ('DuplicateTokenEx failed, error ' + [System.Runtime.InteropServices.Marshal]::GetLastWin32Error())
}

# Move the token to the session the user is sitting in. 0xFFFFFFFF means
# nobody is logged on (a headless boot); leave it alone in that case.
$session = [uint32][ITWin32]::WTSGetActiveConsoleSessionId()
if ($session -ne [uint32]4294967295) {
    $sessionBytes = [BitConverter]::GetBytes($session)
    if (-not [ITWin32]::SetTokenInformation($hDup, 12, [ref]$session, 4)) {
        Write-Log ('SetTokenInformation(TokenSessionId) failed, error ' + [System.Runtime.InteropServices.Marshal]::GetLastWin32Error())
    }
}

$si = New-Object 'ITWin32+STARTUPINFO'
$si.cb = [System.Runtime.InteropServices.Marshal]::SizeOf($si)
$si.lpDesktop = 'winsta0\default'
$si.dwFlags = 1
$si.wShowWindow = 1

$pi = New-Object 'ITWin32+PROCESS_INFORMATION'

if ($Run) {
    $commandLine = '"' + $shell + '" /c ' + $Run
} else {
    $commandLine = '"' + $shell + '" /k cd /d "' + $Cwd + '"'
}

# CREATE_NEW_CONSOLE (0x10) so the child gets a window of its own instead of
# inheriting the invisible session 0 console we are running in.
$ok = [ITWin32]::CreateProcessAsUser($hDup, $shell, $commandLine, [IntPtr]::Zero, [IntPtr]::Zero,
    $false, 0x10, [IntPtr]::Zero, $Cwd, [ref]$si, [ref]$pi)
if (-not $ok) {
    $first = [System.Runtime.InteropServices.Marshal]::GetLastWin32Error()
    Write-Log ('CreateProcessAsUser failed, error ' + $first + ', retrying with CreateProcessWithTokenW')
    $ok = [ITWin32]::CreateProcessWithTokenW($hDup, 0, $shell, $commandLine, 0x10,
        [IntPtr]::Zero, $Cwd, [ref]$si, [ref]$pi)
    if (-not $ok) {
        $second = [System.Runtime.InteropServices.Marshal]::GetLastWin32Error()
        if ($hDup -ne [IntPtr]::Zero) { [void][ITWin32]::CloseHandle($hDup) }
        if ($hToken -ne [IntPtr]::Zero) { [void][ITWin32]::CloseHandle($hToken) }
        if ($hProcess -ne [IntPtr]::Zero) { [void][ITWin32]::CloseHandle($hProcess) }
        Quit-With 6 ('CreateProcess failed, ' + $first + ' / ' + $second)
    }
}

if ($pi.hProcess -ne [IntPtr]::Zero) { [void][ITWin32]::CloseHandle($pi.hProcess) }
if ($pi.hThread -ne [IntPtr]::Zero) { [void][ITWin32]::CloseHandle($pi.hThread) }
if ($hDup -ne [IntPtr]::Zero) { [void][ITWin32]::CloseHandle($hDup) }
if ($hToken -ne [IntPtr]::Zero) { [void][ITWin32]::CloseHandle($hToken) }
if ($hProcess -ne [IntPtr]::Zero) { [void][ITWin32]::CloseHandle($hProcess) }

Write-Log ('created ' + $Target + ' console in session ' + $session + ', pid ' + $pi.dwProcessId)

# Tell the administrator side the console really exists. It polls this file
# instead of trusting the task state, which says nothing about the outcome.
if ($Result) {
    try { Set-Content -LiteralPath $Result -Value '0' -Encoding ASCII } catch { }
}
exit 0

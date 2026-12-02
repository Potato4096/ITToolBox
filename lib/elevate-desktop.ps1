# ================================================================
#  elevate-desktop.ps1 - put a SYSTEM command prompt on the desktop
#
#  Job: a scheduled task can give this machine a SYSTEM process, but it
#  runs it in session 0, where nobody can see it. This script runs in
#  that process and moves a copy of itself back to the session the user
#  is actually looking at, then starts cmd.exe there.
#
#  How the move works, in Windows' own terms:
#    1. WTSEnumerateSessions     find a session whose state is Active
#    2. OpenProcessToken +
#       DuplicateTokenEx        copy this process's SYSTEM token as a
#                               primary token we are allowed to start a
#                               process with
#    3. SetTokenInformation      overwrite TokenSessionId (12) with that
#                               session - the one field that decides
#                               which desktop the new process lands on
#    4. CreateProcessAsUser      start cmd.exe with it, on winsta0\default
#
#  Session 0 is the whole reason this entry exists: a SYSTEM task alone
#  would put the console somewhere no screen is attached. On XP there is
#  no session isolation, so step 1 finds session 0 and the rest is a
#  formality - the same code path works there.
#
#  Written against the .NET 2.0 surface on purpose (no Is64BitProcess, no
#  [type]::new()) so PowerShell 2 on XP can run it. Struct marshalling
#  handles the 32/64 bit layout, so nothing here counts byte offsets.
#
#  Output: one line for the human watching the toolbox window. Exit 0
#  when a process was created, 1 when anything refused.
#
#  Called by modules\admin.bat entry 3, which puts this command line into
#  IT_ELEV_CMD and hands it to lib\elevate.bat :RunAsSystem - the task, the
#  wait, the output and the cleanup are that entry's, not this file's. This
#  file only ever runs as SYSTEM, never as the user.
#
#  Encoding: pure ASCII, same rule as every other script here.
# ================================================================

$ErrorActionPreference = 'Stop'

Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;

public static class ITDesk
{
    [StructLayout(LayoutKind.Sequential)]
    public struct WTS_SESSION_INFO
    {
        public int SessionID;
        public IntPtr pWinStationName;
        public int State;
    }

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

    [DllImport("wtsapi32.dll", SetLastError = true)]
    public static extern bool WTSEnumerateSessions(IntPtr hServer, int Reserved,
        int Version, ref IntPtr ppSessionInfo, ref int pCount);

    [DllImport("wtsapi32.dll")]
    public static extern void WTSFreeMemory(IntPtr pMemory);

    [DllImport("advapi32.dll", SetLastError = true)]
    public static extern bool OpenProcessToken(IntPtr hProcess, int access, ref IntPtr token);

    [DllImport("advapi32.dll", SetLastError = true)]
    public static extern bool DuplicateTokenEx(IntPtr existing, int access, IntPtr attrs,
        int impLevel, int tokenType, ref IntPtr newToken);

    [DllImport("advapi32.dll", SetLastError = true)]
    public static extern bool SetTokenInformation(IntPtr token, int infoClass,
        ref int info, int infoLen);

    [DllImport("advapi32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    public static extern bool CreateProcessAsUser(IntPtr token, string app, string cmdLine,
        IntPtr procAttrs, IntPtr threadAttrs, bool inherit, int flags, IntPtr env,
        string cwd, ref STARTUPINFO si, out PROCESS_INFORMATION pi);

    [DllImport("kernel32.dll")]
    public static extern IntPtr GetCurrentProcess();

    [DllImport("kernel32.dll", SetLastError = true)]
    public static extern bool CloseHandle(IntPtr h);
}
"@

$WTS_CURRENT_SERVER = [IntPtr]::Zero
$WTS_ACTIVE = 0
$TOKEN_ALL_ACCESS = 0xF01FF
$MAXIMUM_ALLOWED = 0x02000000
$SECURITY_IMPERSONATION = 2
$TOKEN_PRIMARY = 1
$TOKEN_SESSION_ID = 12
$CREATE_NEW_CONSOLE = 0x10
$STARTF_USESHOWWINDOW = 1
$SW_SHOW = 5

# ---- 1. which session is somebody looking at --------------------
$pInfo = [IntPtr]::Zero
$count = 0
if (-not [ITDesk]::WTSEnumerateSessions($WTS_CURRENT_SERVER, 0, 1, [ref]$pInfo, [ref]$count)) {
    Write-Output ("[desk] WTSEnumerateSessions failed: " + [Runtime.InteropServices.Marshal]::GetLastWin32Error())
    exit 1
}

$size = [Runtime.InteropServices.Marshal]::SizeOf([type][ITDesk+WTS_SESSION_INFO])
$active = @()
try {
    for ($i = 0; $i -lt $count; $i++) {
        $pOne = [IntPtr]([Int64]$pInfo + ($i * $size))
        $one = [Runtime.InteropServices.Marshal]::PtrToStructure($pOne, [type][ITDesk+WTS_SESSION_INFO])
        if ($one.State -eq $WTS_ACTIVE) { $active += $one.SessionID }
    }
} finally {
    if ($pInfo -ne [IntPtr]::Zero) { [ITDesk]::WTSFreeMemory($pInfo) }
}

if ($active.Count -eq 0) {
    Write-Output "[desk] no active session - nobody is logged on"
    exit 1
}

# Any session but zero first: on a classroom machine with the console
# locked there is still only one, and on XP zero is the only one there
# is. Picking the first non-zero keeps this right in both worlds.
$session = -1
foreach ($id in $active) {
    if ($id -ne 0) { $session = $id; break }
}
if ($session -lt 0) { $session = $active[0] }

# ---- 2. a token we are allowed to start a process with ----------
$token = [IntPtr]::Zero
if (-not [ITDesk]::OpenProcessToken([ITDesk]::GetCurrentProcess(), $TOKEN_ALL_ACCESS, [ref]$token)) {
    Write-Output ("[desk] OpenProcessToken failed: " + [Runtime.InteropServices.Marshal]::GetLastWin32Error())
    exit 1
}

$newToken = [IntPtr]::Zero
$dupOk = [ITDesk]::DuplicateTokenEx($token, $MAXIMUM_ALLOWED, [IntPtr]::Zero,
    $SECURITY_IMPERSONATION, $TOKEN_PRIMARY, [ref]$newToken)
$dupErr = [Runtime.InteropServices.Marshal]::GetLastWin32Error()
[ITDesk]::CloseHandle($token) | Out-Null
if (-not $dupOk) {
    Write-Output ("[desk] DuplicateTokenEx failed: " + $dupErr)
    exit 1
}

# ---- 3. move the token onto that session ------------------------
$sid = [int]$session
if (-not [ITDesk]::SetTokenInformation($newToken, $TOKEN_SESSION_ID, [ref]$sid, 4)) {
    Write-Output ("[desk] SetTokenInformation failed: " + [Runtime.InteropServices.Marshal]::GetLastWin32Error())
    [ITDesk]::CloseHandle($newToken) | Out-Null
    exit 1
}

# ---- 4. start the console on the visible desktop ----------------
$si = New-Object 'ITDesk+STARTUPINFO'
$si.cb = [Runtime.InteropServices.Marshal]::SizeOf([type][ITDesk+STARTUPINFO])
$si.lpDesktop = 'winsta0\default'
$si.dwFlags = $STARTF_USESHOWWINDOW
$si.wShowWindow = [int16]$SW_SHOW

$pi = New-Object 'ITDesk+PROCESS_INFORMATION'
$cmdExe = Join-Path $env:SystemRoot 'System32\cmd.exe'
$cwd = $env:SystemDrive + '\'

$ok = [ITDesk]::CreateProcessAsUser($newToken, $cmdExe, $null,
    [IntPtr]::Zero, [IntPtr]::Zero, $false, $CREATE_NEW_CONSOLE, [IntPtr]::Zero,
    $cwd, [ref]$si, [ref]$pi)
$createErr = [Runtime.InteropServices.Marshal]::GetLastWin32Error()

if ($pi.hProcess -ne [IntPtr]::Zero) { [ITDesk]::CloseHandle($pi.hProcess) | Out-Null }
if ($pi.hThread -ne [IntPtr]::Zero) { [ITDesk]::CloseHandle($pi.hThread) | Out-Null }
[ITDesk]::CloseHandle($newToken) | Out-Null

if (-not $ok) {
    Write-Output ("[desk] CreateProcessAsUser failed: " + $createErr)
    exit 1
}

Write-Output ("[desk] cmd.exe started as SYSTEM in session " + $session + ", pid " + $pi.dwProcessId)
exit 0

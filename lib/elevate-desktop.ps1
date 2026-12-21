# ================================================================
#  elevate-desktop.ps1 - put a token's console on the user's desktop
#
#  Half of the job, and the second half: the token is already in hand
#  (elevate-token.ps1 borrowed it), and what is left is getting a process
#  that uses it in front of a person. A scheduled task can give this
#  machine a SYSTEM process, but it runs it in session 0, where nobody can
#  see it - so this file moves the token to a session that has a screen and
#  starts the chosen program there (cmd.exe when no program was given).
#
#  How the move works, in Windows' own terms:
#    1. WTSEnumerateSessions     find a session whose state is Active
#    2. SetTokenInformation      overwrite TokenSessionId (12) with that
#                               session - the one field that decides
#                               which desktop the new process lands on
#    3. CreateProcessAsUser      start the program with it, on winsta0\default
#
#  Session 0 is the whole reason this entry exists: a SYSTEM task alone
#  would put the console somewhere no screen is attached. On XP there is
#  no session isolation, so step 1 finds session 0 and the rest is a
#  formality - the same code path works there.
#
#  The token is not made here. Which token to use - this process's own or
#  TrustedInstaller's - is elevate-token.ps1's question, and keeping it
#  there means this file never has to know how a token is obtained, and
#  that one never has to know where a desktop is.
#
#  Written against the .NET 2.0 surface on purpose (no Is64BitProcess, no
#  [type]::new()) so PowerShell 2 on XP can run it. Struct marshalling
#  handles the 32/64 bit layout, so nothing here counts byte offsets.
#
#  Output: one line for the human watching the toolbox window. Exit 0
#  when a process was created, 1 when anything refused.
#
#  Called by modules\admin.bat entries 3 and 4, which put this command
#  line into IT_ELEV_CMD and hand it to lib\elevate.bat :RunAsSystem - the
#  task, the wait, the output and the cleanup are that entry's, not this
#  file's. This file only ever runs as SYSTEM, never as the user.
#
#  Entry 3 passes -App <program>; blank means cmd.exe. Entry 4 passes
#  -Account ti and no -App, so its console stays a cmd window titled
#  TrustedInstaller as before.
#
#  Encoding: pure ASCII, same rule as every other script here.
# ================================================================

param(
    [string] $Account = 'self',
    [string] $App    = ''
)

$ErrorActionPreference = 'Stop'

$tag = '[desk]'
if ($Account -eq 'ti') { $tag = '[ti]' }

# The token half lives next door, dot-sourced rather than started as its
# own process: a handle means nothing outside the process that owns it.
$here = Split-Path -Parent $MyInvocation.MyCommand.Definition
. (Join-Path $here 'elevate-token.ps1')

try {
    $token = [IntPtr](Get-ITToken -Account $Account)
} catch {
    Write-Output ($tag + ' ' + $_.Exception.Message)
    exit 1
}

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
    public static extern bool SetTokenInformation(IntPtr token, int infoClass,
        ref int info, int infoLen);

    [DllImport("advapi32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    public static extern bool CreateProcessAsUser(IntPtr token, string app, string cmdLine,
        IntPtr procAttrs, IntPtr threadAttrs, bool inherit, int flags, IntPtr env,
        string cwd, ref STARTUPINFO si, out PROCESS_INFORMATION pi);

    [DllImport("kernel32.dll", SetLastError = true)]
    public static extern bool CloseHandle(IntPtr h);
}
"@

$WTS_CURRENT_SERVER = [IntPtr]::Zero
$WTS_ACTIVE = 0
$TOKEN_SESSION_ID = 12
$CREATE_NEW_CONSOLE = 0x10
$STARTF_USESHOWWINDOW = 1
$SW_SHOW = 5

# ---- 1. which session is somebody looking at --------------------
$pInfo = [IntPtr]::Zero
$count = 0
if (-not [ITDesk]::WTSEnumerateSessions($WTS_CURRENT_SERVER, 0, 1, [ref]$pInfo, [ref]$count)) {
    [ITDesk]::CloseHandle($token) | Out-Null
    Write-Output ($tag + ' WTSEnumerateSessions failed: ' + [Runtime.InteropServices.Marshal]::GetLastWin32Error())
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
    [ITDesk]::CloseHandle($token) | Out-Null
    Write-Output ($tag + ' no active session - nobody is logged on')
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

# ---- 2. move the token onto that session ------------------------
$sid = [int]$session
if (-not [ITDesk]::SetTokenInformation($token, $TOKEN_SESSION_ID, [ref]$sid, 4)) {
    $setErr = [Runtime.InteropServices.Marshal]::GetLastWin32Error()
    [ITDesk]::CloseHandle($token) | Out-Null
    Write-Output ($tag + ' SetTokenInformation failed: ' + $setErr)
    exit 1
}

# ---- 3. start the program on the visible desktop ----------------
$si = New-Object 'ITDesk+STARTUPINFO'
$si.cb = [Runtime.InteropServices.Marshal]::SizeOf([type][ITDesk+STARTUPINFO])
$si.lpDesktop = 'winsta0\default'
$si.dwFlags = $STARTF_USESHOWWINDOW
$si.wShowWindow = [int16]$SW_SHOW

$pi = New-Object 'ITDesk+PROCESS_INFORMATION'
$cmdExe = Join-Path $env:SystemRoot 'System32\cmd.exe'
$cwd = $env:SystemDrive + '\'

# Two shapes, decided by the account rather than by the menu:
#   ti   the TrustedInstaller console, always cmd.exe with the account in
#        its title - with a SYSTEM console open at the same time the two
#        windows are otherwise identical, and which one can rewrite a
#        system file is not a detail to guess at.
#   self entry 3: the program the user typed, cmd.exe when nothing was
#        typed. The string arrives as one quoted argument from the toolbox,
#        so characters that would confuse that line are already refused in
#        modules\admin.bat; the same check is repeated here because this
#        script can also be started on its own.
$appName = $cmdExe
$cmdLine = $null

if ($Account -eq 'ti') {
    $cmdLine = '"' + $cmdExe + '" /k title TrustedInstaller'
} else {
    $want = ''
    if ($App -ne $null) { $want = $App.Trim() }
    if ($want.Length -eq 0) { $want = 'cmd.exe' }
    if ($want.IndexOfAny([char[]](34, 33, 37, 38, 124, 60, 62, 94)) -ge 0) {
        [ITDesk]::CloseHandle($token) | Out-Null
        Write-Output ($tag + ' program contains a forbidden character')
        exit 1
    }

    # Resolve the executable before CreateProcessAsUser sees it: a missing
    # program then reads as a sentence instead of error 2 from the API,
    # and a path with spaces works without the user adding quotes.
    # Accepted shapes, in order:
    #     C:\Program Files\App\app.exe          whole string is a file
    #     C:\Program Files\App\app.exe /x y     file prefix, rest is args
    #     notepad /x                            name, resolved like Windows
    #                                           would (System32, Windows,
    #                                           PATH; .exe added if absent)
    $exe = $null
    $argsPart = ''

    if (Test-Path -LiteralPath $want -PathType Leaf) {
        $exe = (Get-Item -LiteralPath $want).FullName
    } else {
        # Longest-prefix scan: a path with spaces followed by arguments.
        $pos = 0
        while (($pos = $want.IndexOf([char]' ', $pos)) -ge 0) {
            $head = $want.Substring(0, $pos)
            if (Test-Path -LiteralPath $head -PathType Leaf) {
                $exe = (Get-Item -LiteralPath $head).FullName
                $argsPart = $want.Substring($pos + 1)
                break
            }
            $pos = $pos + 1
        }
    }

    if ($exe -eq $null) {
        $sp = $want.IndexOf([char]' ')
        if ($sp -lt 0) {
            $prog = $want
            $wantArgs = ''
        } else {
            $prog = $want.Substring(0, $sp)
            $wantArgs = $want.Substring($sp + 1)
        }

        $cands = @($prog)
        if ([IO.Path]::GetExtension($prog).Length -eq 0) { $cands += ($prog + '.exe') }

        foreach ($c in $cands) {
            if (Test-Path -LiteralPath $c -PathType Leaf) {
                $exe = (Get-Item -LiteralPath $c).FullName
                break
            }
            $s = Join-Path ($env:SystemRoot + '\System32') $c
            if (Test-Path -LiteralPath $s -PathType Leaf) { $exe = $s; break }
            $w = Join-Path $env:SystemRoot $c
            if (Test-Path -LiteralPath $w -PathType Leaf) { $exe = $w; break }
            if ($env:Path -ne $null) {
                foreach ($d in ($env:Path -split ';')) {
                    if ($d -eq $null -or $d.Length -eq 0) { continue }
                    $p = Join-Path $d $c
                    if (Test-Path -LiteralPath $p -PathType Leaf) { $exe = $p; break }
                }
            }
            if ($exe -ne $null) { break }
        }
        $argsPart = $wantArgs
    }

    if ($exe -eq $null) {
        [ITDesk]::CloseHandle($token) | Out-Null
        Write-Output ($tag + ' program not found: ' + $want)
        exit 1
    }

    $appName = $exe
    $cmdLine = '"' + $exe + '"'
    if ($argsPart.Length -gt 0) { $cmdLine = $cmdLine + ' ' + $argsPart }
}

$ok = [ITDesk]::CreateProcessAsUser($token, $appName, $cmdLine,
    [IntPtr]::Zero, [IntPtr]::Zero, $false, $CREATE_NEW_CONSOLE, [IntPtr]::Zero,
    $cwd, [ref]$si, [ref]$pi)
$createErr = [Runtime.InteropServices.Marshal]::GetLastWin32Error()

if ($pi.hProcess -ne [IntPtr]::Zero) { [ITDesk]::CloseHandle($pi.hProcess) | Out-Null }
if ($pi.hThread -ne [IntPtr]::Zero) { [ITDesk]::CloseHandle($pi.hThread) | Out-Null }
[ITDesk]::CloseHandle($token) | Out-Null

if (-not $ok) {
    Write-Output ($tag + ' CreateProcessAsUser failed: ' + $createErr)
    exit 1
}

$who = 'SYSTEM'
if ($Account -eq 'ti') { $who = 'TrustedInstaller' }
$leaf = Split-Path -Leaf $appName
Write-Output ($tag + ' ' + $leaf + ' started as ' + $who + ' in session ' + $session + ', pid ' + $pi.dwProcessId)
exit 0

# ================================================================
#  elevate-ui.ps1 - run a command as SYSTEM on the user's desktop
#
#  The interface half of the SYSTEM method. A scheduled task gives this
#  process a SYSTEM token in session 0, where nobody has a screen. This
#  script takes that token, moves it onto the session the user is looking
#  at, and starts the custom command there: the command runs, and its
#  interface appears on the current desktop.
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
#  The token is not made here. Which token to use is elevate-token.ps1's
#  question, and keeping it there means this file never has to know how a
#  token is obtained, and that one never has to know where a desktop is.
#
#  Command input, in order of preference:
#    -CmdFile <path>  the command string is written in that file (written
#                     by lib\elevate.bat when IT_ELEV_UI=1)
#    -App <string>    command string passed on the command line
#    neither          cmd.exe
#  A command that is the path of an existing .ps1 script is run with
#  powershell.exe -File (no console window of its own) - that is how the
#  TI command prompt passes lib\elevate-ti.ps1 through this path.
#
#  -Account ti is used by elevate-ti.ps1: it takes the TrustedInstaller
#  service token instead of this process's own and opens cmd.exe sitting
#  on the desktop with a TrustedInstaller title.
#
#  Written against the .NET 2.0 surface on purpose (no Is64BitProcess, no
#  [type]::new()) so PowerShell 2 on XP can run it. Struct marshalling
#  handles the 32/64 bit layout, so nothing here counts byte offsets.
#
#  Output: one line for the human watching the toolbox window. Exit 0
#  when a process was created, 1 when anything refused.
#
#  Encoding: pure ASCII, same rule as every other script here.
# ================================================================

param(
    [string] $Account = 'self',
    [string] $App     = '',
    [string] $CmdFile = ''
)

$ErrorActionPreference = 'Stop'

$tag = '[ui]'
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
$CREATE_NO_WINDOW = 0x08000000
$STARTF_USESHOWWINDOW = 1
$SW_SHOW = 5

# ---- 0. what command should run on that desktop -------------------
# Read here, before the session is touched: a malformed or missing command
# should not cost a token change.
$cmdExe = Join-Path $env:SystemRoot 'System32\cmd.exe'
$want = ''
$exe = $null
$argsPart = ''
$flags = $CREATE_NEW_CONSOLE
$shown = ''
$who = 'SYSTEM'

if ($Account -eq 'ti') {
    # TrustedInstaller console: always cmd.exe with the account in its title.
    $who = 'TrustedInstaller'
    $exe = $cmdExe
    $argsPart = '/k title TrustedInstaller'
    $shown = 'cmd.exe'
} else {
    if (-not [string]::IsNullOrEmpty($CmdFile)) {
        if (-not (Test-Path -LiteralPath $CmdFile -PathType Leaf)) {
            [ITDesk]::CloseHandle($token) | Out-Null
            Write-Output ($tag + ' command file not found: ' + $CmdFile)
            exit 1
        }
        # The file is written by cmd in the console code page (GBK on the
        # systems this tool is for); Encoding.Default is that page.
        $want = [IO.File]::ReadAllText($CmdFile, [Text.Encoding]::Default)
        if ($want -ne $null) { $want = $want.Trim() }
    }
    if ($want.Length -eq 0 -and $App -ne $null) { $want = $App.Trim() }
    if ($want.Length -eq 0) { $want = 'cmd.exe' }

    # Shell syntax characters cannot come along: double quote, bang,
    # percent, ampersand, pipe, angle brackets and caret. Spaces,
    # parentheses and non-ASCII path names are fine. modules\admin.bat
    # checks first; the same test is repeated here because this script can
    # also be started on its own.
    if ($want.IndexOfAny([char[]](34, 33, 37, 38, 124, 60, 62, 94)) -ge 0) {
        [ITDesk]::CloseHandle($token) | Out-Null
        Write-Output ($tag + ' program contains a forbidden character')
        exit 1
    }

    # Resolve the executable before CreateProcessAsUser sees it: a missing
    # program then reads as a sentence instead of error 2 from the API, and
    # a path with spaces works without the user adding quotes.
    # Accepted shapes, in order:
    #     C:\Scripts\thing.ps1                  a script: ran via powershell.exe
    #     C:\Program Files\App\app.exe          whole string is a file
    #     C:\Program Files\App\app.exe /x y     file prefix, rest is args
    #     notepad /x                            name, resolved like Windows
    #                                           would (System32, Windows,
    #                                           PATH; .exe added if absent)
    $isScript = $false
    if (Test-Path -LiteralPath $want -PathType Leaf) {
        $full = (Get-Item -LiteralPath $want).FullName
        if ([IO.Path]::GetExtension($full) -ieq '.ps1') {
            $psExe = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
            if (-not (Test-Path -LiteralPath $psExe -PathType Leaf)) {
                [ITDesk]::CloseHandle($token) | Out-Null
                Write-Output ($tag + ' powershell.exe not found for script: ' + $full)
                exit 1
            }
            $exe = $psExe
            $argsPart = '-NoProfile -ExecutionPolicy Bypass -File "' + $full + '"'
            $flags = $CREATE_NO_WINDOW
            $shown = Split-Path -Leaf $full
            $isScript = $true
        } else {
            $exe = $full
        }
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
        Write-Output ($tag + ' program not found: ' + $want + ' (searched current directory, System32, Windows and PATH)')
        exit 1
    }
    if (-not $isScript) { $shown = Split-Path -Leaf $exe }
}

$cmdLine = '"' + $exe + '"'
if ($argsPart.Length -gt 0) { $cmdLine = $cmdLine + ' ' + $argsPart }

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
$cwd = $env:SystemDrive + '\'

$ok = [ITDesk]::CreateProcessAsUser($token, $exe, $cmdLine,
    [IntPtr]::Zero, [IntPtr]::Zero, $false, $flags, [IntPtr]::Zero,
    $cwd, [ref]$si, [ref]$pi)
$createErr = [Runtime.InteropServices.Marshal]::GetLastWin32Error()

if ($pi.hProcess -ne [IntPtr]::Zero) { [ITDesk]::CloseHandle($pi.hProcess) | Out-Null }
if ($pi.hThread -ne [IntPtr]::Zero) { [ITDesk]::CloseHandle($pi.hThread) | Out-Null }
[ITDesk]::CloseHandle($token) | Out-Null

if (-not $ok) {
    Write-Output ($tag + ' CreateProcessAsUser failed: ' + $createErr)
    exit 1
}

Write-Output ($tag + ' ' + $shown + ' started as ' + $who + ' in session ' + $session + ', pid ' + $pi.dwProcessId)
exit 0

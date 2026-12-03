# ================================================================
#  elevate-token.ps1 - borrow a token, and nothing else
#
#  One question, one answer: which token should the console run under?
#  No session is searched for here, no token is moved anywhere and no
#  process is started - that is elevate-desktop.ps1's half, and the two
#  live in separate files so each can be read and tried on its own.
#
#  Two sources, chosen by the caller:
#    -Account self   this process's own token (a SYSTEM task's)
#    -Account ti     the token of the TrustedInstaller service process
#
#  Both end as a primary token from DuplicateTokenEx, because the rest of
#  the trip needs one: SetTokenInformation and CreateProcessAsUser both
#  refuse an impersonation token.
#
#  Returns the handle; the caller owns it and must close it. Nothing here
#  closes what it hands out - that would be closing the caller's token.
#
#  A library, not an entry: dot-source it, then call Get-ITToken. There is
#  no param block on purpose. A dot-sourced param rebinds the caller's own
#  variables in the caller's own scope, and the account - the one thing
#  this file exists to get right - would be the first casualty.
#
#  Encoding: pure ASCII, same rule as every other script here.
# ================================================================

if (-not ('ITToken' -as [type])) {
    Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;

public static class ITToken
{
    [DllImport("advapi32.dll", SetLastError = true)]
    public static extern bool OpenProcessToken(IntPtr hProcess, int access, ref IntPtr token);

    [DllImport("advapi32.dll", SetLastError = true)]
    public static extern bool DuplicateTokenEx(IntPtr existing, int access, IntPtr attrs,
        int impLevel, int tokenType, ref IntPtr newToken);

    [DllImport("kernel32.dll")]
    public static extern IntPtr GetCurrentProcess();

    [DllImport("kernel32.dll", SetLastError = true)]
    public static extern IntPtr OpenProcess(int access, bool inherit, int pid);

    [DllImport("kernel32.dll", SetLastError = true)]
    public static extern bool CloseHandle(IntPtr h);
}
"@
}

function Get-ITToken {
    param([string] $Account = 'self')

    $TOKEN_ALL_ACCESS       = 0xF01FF
    $MAXIMUM_ALLOWED        = 0x02000000
    # TOKEN_DUPLICATE | TOKEN_QUERY | TOKEN_ASSIGN_PRIMARY: enough to make
    # a primary copy that can be started with, nothing more than that.
    $TI_TOKEN_ACCESS        = 0x000B
    # PROCESS_QUERY_LIMITED_INFORMATION: the access OpenProcessToken needs
    # on Vista and later, and the least one that will do.
    $PROCESS_QUERY_LIMITED  = 0x1000
    $SECURITY_IMPERSONATION = 2
    $TOKEN_PRIMARY          = 1

    $token = [IntPtr]::Zero

    if ($Account -eq 'ti') {
        # TrustedInstaller runs on demand. Opening its process needs
        # SeDebugPrivilege, which SYSTEM holds enabled; the service is
        # started when it is not up, because a process has to exist before
        # it has a token. Nothing stops it on the way out: it shuts itself
        # down after a few idle minutes, and it may be in the middle of
        # work that was not ours to interrupt.
        $svcExe = Join-Path $env:SystemRoot 'servicing\TrustedInstaller.exe'
        if (-not (Test-Path -LiteralPath $svcExe)) {
            throw 'TrustedInstaller.exe is not on this system'
        }

        $tp = @(Get-Process -Name 'TrustedInstaller' -ErrorAction SilentlyContinue)
        if ($tp.Count -eq 0) {
            try {
                Start-Service -Name 'TrustedInstaller' -ErrorAction Stop
            } catch {
                throw 'Start-Service TrustedInstaller failed'
            }
            # Ten seconds in quarter-second steps: the service normally
            # comes up in one or two. A longer wait would only hold the
            # toolbox window open on a machine where it never will.
            for ($i = 0; $i -lt 40 -and $tp.Count -eq 0; $i++) {
                Start-Sleep -Milliseconds 250
                $tp = @(Get-Process -Name 'TrustedInstaller' -ErrorAction SilentlyContinue)
            }
        }
        if ($tp.Count -eq 0) {
            throw 'no TrustedInstaller process to take a token from'
        }

        $hProc = [ITToken]::OpenProcess($PROCESS_QUERY_LIMITED, $false, $tp[0].Id)
        if ($hProc -eq [IntPtr]::Zero) {
            throw ('OpenProcess(TrustedInstaller) failed: ' + [Runtime.InteropServices.Marshal]::GetLastWin32Error())
        }
        $opened = [ITToken]::OpenProcessToken($hProc, $TI_TOKEN_ACCESS, [ref]$token)
        $openErr = [Runtime.InteropServices.Marshal]::GetLastWin32Error()
        [ITToken]::CloseHandle($hProc) | Out-Null
        if (-not $opened) {
            throw ('OpenProcessToken(TrustedInstaller) failed: ' + $openErr)
        }
    } else {
        if (-not [ITToken]::OpenProcessToken([ITToken]::GetCurrentProcess(), $TOKEN_ALL_ACCESS, [ref]$token)) {
            throw ('OpenProcessToken failed: ' + [Runtime.InteropServices.Marshal]::GetLastWin32Error())
        }
    }

    $newToken = [IntPtr]::Zero
    if ($Account -eq 'ti') {
        # All access first, so the copy carries TOKEN_ADJUST_SESSIONID and
        # the next step can run on it. A token whose DACL trims that - not
        # expected from the service, but possible on a hardened image -
        # still duplicates under MAXIMUM_ALLOWED, and the failure then
        # shows up where it happens with a number instead of being guessed
        # at here.
        $dupOk = [ITToken]::DuplicateTokenEx($token, $TOKEN_ALL_ACCESS, [IntPtr]::Zero,
            $SECURITY_IMPERSONATION, $TOKEN_PRIMARY, [ref]$newToken)
        if (-not $dupOk) {
            $dupOk = [ITToken]::DuplicateTokenEx($token, $MAXIMUM_ALLOWED, [IntPtr]::Zero,
                $SECURITY_IMPERSONATION, $TOKEN_PRIMARY, [ref]$newToken)
        }
    } else {
        $dupOk = [ITToken]::DuplicateTokenEx($token, $MAXIMUM_ALLOWED, [IntPtr]::Zero,
            $SECURITY_IMPERSONATION, $TOKEN_PRIMARY, [ref]$newToken)
    }
    $dupErr = [Runtime.InteropServices.Marshal]::GetLastWin32Error()
    [ITToken]::CloseHandle($token) | Out-Null
    if (-not $dupOk) {
        throw ('DuplicateTokenEx failed: ' + $dupErr)
    }

    return $newToken
}

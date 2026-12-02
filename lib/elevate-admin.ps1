# ================================================================
#  elevate-admin.ps1 - the administrator console, method 1
#  Job: raise the UAC prompt and start cmd.exe with the administrator
#       token. No password: the prompt asks to confirm, nothing to type.
#
#  Called by lib\elevate.bat before the vbs route. The plan arrives in
#  the environment, so no path has to survive cmd's quoting:
#    IT_ADV_CWD    directory the console should stand in
#    IT_ELEV_CONS  the job file the console should run there, if any -
#                  it holds the cd and, when the caller asked for one,
#                  the command
#    ComSpec       the shell to start
#    IT_NT5=1      XP / 2003: no UAC, so this route has nothing to raise
#
#  Exit codes, the same three the vbs route answers:
#     0     the console was accepted and started
#     1223  the user closed the UAC prompt
#     1     anything else (policy, antivirus, no interactive session)
#     3     not usable here - XP has no prompt, hand over to the vbs route
#
#  Why Start-Process -Verb RunAs: the verb is the same shell verb the
#  vbs route uses, reached through PowerShell's own wrapper instead of
#  WSH. That is the whole method: same jump, different host. WSH is the
#  thing group policy most often switches off, PowerShell is the thing
#  that is almost always still there.
#
#  Nothing is waited for: the console is for whoever is sitting at the
#  machine, so this returns as soon as the shell has accepted it.
#
#  Encoding: pure ASCII, same rule as every other script here.
# ================================================================

$ErrorActionPreference = 'Stop'

# XP / 2003: -Verb RunAs has no prompt to raise and would fail in a way
# that looks like a real error. Answer "not usable here" instead, so the
# chain falls through to the vbs route, whose verb is the old logon
# dialog and does work there.
if ($env:IT_NT5 -eq '1') { exit 3 }

# The console's directory. Anything the caller cannot stand in becomes
# the system folder: a console opened on a path that no longer exists is
# a broken-looking toolbox, and a UNC path cannot be a process directory
# at all (cmd cannot cd to one either).
$cwd = $env:IT_ADV_CWD
if ([string]::IsNullOrEmpty($cwd)) { $cwd = $env:SystemRoot }
if (-not (Test-Path -LiteralPath $cwd -PathType Container)) { $cwd = $env:SystemRoot }
if ($cwd.StartsWith('\\')) { $cwd = $env:SystemRoot }

$shell = $env:ComSpec
if ([string]::IsNullOrEmpty($shell)) { $shell = Join-Path $env:SystemRoot 'System32\cmd.exe' }

# Two consoles, one callsite, same as the vbs route: with a job file the
# console runs it (it does the cd itself), without one it is the bare
# "cd then prompt". A quoted single argument to /k is taken as the whole
# command, which is why the path is wrapped exactly once.
#
# IT_ELEV_HIDDEN=1 changes the shape, not the jump: /c instead of /k and a
# hidden window, because that console is not for anybody to type in. The
# SYSTEM route uses it to borrow a token for three scheduler calls without
# putting a window on screen that the user did not ask for.
$job = $env:IT_ELEV_CONS
$hidden = ($env:IT_ELEV_HIDDEN -eq '1')
$mode = '/k'
if ($hidden) { $mode = '/c' }
if ([string]::IsNullOrEmpty($job) -or -not (Test-Path -LiteralPath $job)) {
    $arg = $mode + ' cd /d "' + $cwd + '"'
} else {
    $arg = $mode + ' call "' + $job + '"'
}

$rc = 0
try {
    if ($hidden) {
        Start-Process -FilePath $shell -ArgumentList $arg -WorkingDirectory $cwd -Verb RunAs -WindowStyle Hidden | Out-Null
    } else {
        Start-Process -FilePath $shell -ArgumentList $arg -WorkingDirectory $cwd -Verb RunAs | Out-Null
    }
} catch {
    # 0x800704C7 is ERROR_CANCELLED: the user closed the prompt. Held as a
    # signed 32-bit value because that is what .HResult reports, and a
    # dismissed prompt is the one answer that must stop the chain.
    if ($_.Exception.HResult -eq -2147023673) { $rc = 1223 } else { $rc = 1 }
}

exit $rc

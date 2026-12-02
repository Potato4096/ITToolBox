# ================================================================
#  elevate-system.ps1 - the SYSTEM command, method 3
#  Job: register the one-shot SYSTEM task lib\elevate.bat has described.
#       Starting it is the batch's job, so that exactly one place starts
#       it whichever method built it. Nothing is waited for and nothing is
#       read back: the batch keeps watching the result files.
#
#  Why it exists: the cmdlets take the action as an object - program and
#  arguments separately - so the argument string never has to survive
#  schtasks parsing it. It also has no length limit worth naming, where
#  /tr stops at 261 characters. New-ScheduledTask* arrived with
#  PowerShell 3, which is why this is the last method and not the first.
#
#  The plan arrives in the environment, so no path has to survive cmd's
#  quoting:
#    IT_SYS_TASK   task name
#    IT_SYS_ARGS   the switches for cmd.exe
#    IT_ADV_CWD    working directory for the command
#
#  Exit codes:
#     0   task registered
#     1   anything else
#
#  ServiceAccount, not Interactive: the command runs whether or not
#  anybody is logged on. An interactive token would only matter to a
#  console somebody has to look at, and that is a different entry.
#
#  Encoding: pure ASCII, same rule as every other script here.
# ================================================================

$ErrorActionPreference = 'Stop'

$task = [string]$env:IT_SYS_TASK
$cmdArgs = [string]$env:IT_SYS_ARGS
$cwd  = [string]$env:IT_ADV_CWD

if ([string]::IsNullOrEmpty($task)) { $task = 'ITToolBox_System' }
if ([string]::IsNullOrEmpty($cmdArgs)) { exit 1 }
if ([string]::IsNullOrEmpty($cwd) -or -not (Test-Path -LiteralPath $cwd)) {
    $cwd = $env:SystemRoot
}

try {
    # A definition left from an earlier run would be replaced by -Force
    # below anyway; the delete is also the cheapest way to be sure no
    # instance of it is still queued.
    try {
        Unregister-ScheduledTask -TaskName $task -Confirm:$false -ErrorAction SilentlyContinue | Out-Null
    } catch {
    }

    # The batch already decided what cmd should be told; this route only
    # keeps the two halves apart so the scheduler never re-parses them.
    $action = New-ScheduledTaskAction -Execute $env:ComSpec `
        -Argument $cmdArgs -WorkingDirectory $cwd

    $principal = New-ScheduledTaskPrincipal -UserId 'SYSTEM' `
        -LogonType ServiceAccount -RunLevel Highest

    Register-ScheduledTask -TaskName $task -Action $action `
        -Principal $principal -Force | Out-Null
} catch {
    exit 1
}

exit 0

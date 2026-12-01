# ================================================================
#  elevate-system.ps1 - the SYSTEM console, method 1
#  Job: register a one-shot task whose action is cmd.exe /k and start
#       it. Nothing is waited for: the console is for whoever is
#       sitting at the machine, so this returns as soon as the task
#       has been started.
#
#  Called by lib\elevate.bat with no arguments. The plan arrives in
#  the environment, so no path has to survive cmd's quoting:
#    IT_ADV_CWD    working directory for the new console
#    IT_SYS_TASK   task name
#
#  Exit codes:
#     0   the task was registered and started
#     1   anything else - no module, no rights, policy; method 2 will
#         try the same thing through schtasks, nothing has run yet
#
#  This is the shortest task that can exist: an action, a principal,
#  a start. No trigger, no settings, no wait. /k keeps the console
#  open after it appears, and the principal asks for an interactive
#  token so that it appears in the session the user is sitting in.
#
#  Encoding: pure ASCII, same rule as every other script here.
# ================================================================

$ErrorActionPreference = 'Stop'

$cwd  = [string]$env:IT_ADV_CWD
$task = [string]$env:IT_SYS_TASK

if ([string]::IsNullOrEmpty($task)) { $task = 'ITToolBox_System' }
if ([string]::IsNullOrEmpty($cwd) -or -not (Test-Path -LiteralPath $cwd)) {
    $cwd = $env:SystemRoot
}

try {
    # A task left over from an earlier session may still be holding a
    # console. -Force below replaces the definition, but not that
    # instance, so the old one goes first.
    try {
        Unregister-ScheduledTask -TaskName $task -Confirm:$false -ErrorAction SilentlyContinue | Out-Null
    } catch {
    }

    $action = New-ScheduledTaskAction -Execute $env:ComSpec -Argument '/k' `
        -WorkingDirectory $cwd

    # Interactive is the whole point of this entry: it asks for a token
    # in the session the user is sitting in, so the console appears on
    # the desktop they are looking at. ServiceAccount is the other
    # choice and the one this entry must not make - that token belongs
    # to session 0, where the console would exist and never be seen.
    # Refused (nobody logged on, a policy against it) means nothing is
    # registered here and method 2 gets its turn.
    $principal = New-ScheduledTaskPrincipal -UserId 'SYSTEM' `
        -LogonType Interactive -RunLevel Highest

    Register-ScheduledTask -TaskName $task -Action $action `
        -Principal $principal -Force | Out-Null
    Start-ScheduledTask -TaskName $task
} catch {
    exit 1
}

exit 0

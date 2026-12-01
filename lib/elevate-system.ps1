# ================================================================
#  elevate-system.ps1 - the SYSTEM task, method 1
#  Job: hand the command to the Task Scheduler as a one-shot SYSTEM
#       task and start it. It starts, then returns; waiting for the
#       result is the batch layer's job, because both methods share
#       that wait and only the start differs.
#
#  Called by lib\elevate.bat with no arguments. Everything arrives in
#  the environment instead of on the command line: the command may
#  contain quotes, carets and percent signs, and every one of them
#  would have to survive cmd's quoting on the way in.
#    IT_SYS_CMD    the command to run
#    IT_ADV_CWD    working directory
#    IT_SYS_RUN    path of the runner .cmd this script writes
#    IT_SYS_OUT    path that receives the command's output
#    IT_SYS_RC     path that receives the command's exit code
#    IT_SYS_TASK   task name
#
#  Exit codes:
#     0     the task was created and started
#     1     anything else - no module, no rights, policy; safe to
#           fall through to method 2, nothing has run yet
#
#  Why a runner file: the task action can only carry a program name
#  and an argument string, and building "cmd /c <command> > out 2>&1"
#  inside one is a quoting problem with no good answer. Writing the
#  command into a .cmd verbatim sidesteps quoting completely.
#
#  Encoding: pure ASCII on purpose, same rule as every other script
#  here. The runner it writes is asked for explicitly as ANSI, so a
#  Chinese command survives the trip to cmd.
# ================================================================

$ErrorActionPreference = 'Stop'

$cmd = [string]$env:IT_SYS_CMD
$cwd = [string]$env:IT_ADV_CWD
$run = [string]$env:IT_SYS_RUN
$out = [string]$env:IT_SYS_OUT
$rc = [string]$env:IT_SYS_RC
$task = [string]$env:IT_SYS_TASK

if ([string]::IsNullOrEmpty($cmd)) { $cmd = 'whoami /user' }
if ([string]::IsNullOrEmpty($task)) { $task = 'ITToolBox_System' }
if ([string]::IsNullOrEmpty($cwd) -or -not (Test-Path -LiteralPath $cwd)) {
    $cwd = $env:SystemRoot
}
if ([string]::IsNullOrEmpty($run) -or [string]::IsNullOrEmpty($out) -or [string]::IsNullOrEmpty($rc)) {
    exit 1
}

# The exit code line must be the last thing the runner does, and the
# batch layer treats the file appearing as "the command has finished".
# Two details that look cosmetic and are not:
#   - the command sits in a group, "( ... ) > out", so that a command
#     joined with & still sends every part's output to the file instead
#     of only the last part's;
#   - redirection goes first on the exit-code line, because "echo 0>file"
#     would be read as a redirect of stream 0 and echo would print
#     "ECHO is on." instead.
$nl = "`r`n"
$text = '@echo off' + $nl +
        'cd /d "' + $cwd + '"' + $nl +
        '(' + $cmd + ') > "' + $out + '" 2>&1' + $nl +
        '>"' + $rc + '" echo %errorlevel%' + $nl
[System.IO.File]::WriteAllText($run, $text, [System.Text.Encoding]::Default)

# A leftover from an earlier run would be overwritten by -Force anyway,
# but deleting it first also drops whatever state it carried.
try {
    Unregister-ScheduledTask -TaskName $task -Confirm:$false -ErrorAction SilentlyContinue | Out-Null
} catch {
}

$action = New-ScheduledTaskAction -Execute $run
$settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries `
    -DontStopIfGoingOnBatteries `
    -ExecutionTimeLimit (New-TimeSpan -Minutes 30)

# LogonType is the one thing here that schtasks cannot express, and it is
# exactly what decides whether a console started by the command can ever be
# seen:
#
#   Interactive     the task runs with an interactive token in the logged-on
#                   session, so anything the command opens lands on the
#                   desktop the user is looking at. Needs someone logged on.
#   ServiceAccount  the task runs in session 0, where there is no desktop;
#                   output still comes back through the files, a window does
#                   not. This is the only mode schtasks can produce, and the
#                   reason method 2 exists as the older, quieter route.
#
# Interactive is tried first because it is the richer of the two. A machine
# that refuses it - nobody logged on, a policy against interactive system
# tasks - falls back to ServiceAccount, which still runs the command and
# still returns its output.
$registered = $false
foreach ($logon in @('Interactive', 'ServiceAccount')) {
    try {
        $principal = New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType $logon -RunLevel Highest
        Register-ScheduledTask -TaskName $task -Action $action -Principal $principal `
            -Settings $settings -Force | Out-Null
        $registered = $true
        break
    } catch {
    }
}

if (-not $registered) { exit 1 }

Start-ScheduledTask -TaskName $task

exit 0

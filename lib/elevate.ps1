# ================================================================
#  elevate.ps1 - the administrator engines
#  Job: two jobs in one file, because both need the same shell and the
#       same Win32 error walk.
#
#       console  ask UAC for one elevated console               (mode=console)
#       run      start the prepared runner as administrator     (mode=run)
#
#  Called by lib\elevate.bat. The mode arrives in IT_ELEV_MODE
#  instead of on the command line: the command to run may contain
#  quotes, carets and percent signs, and every one of them would
#  have to survive cmd's quoting on the way in.
#
#  run mode reads the plan lib\elevate.bat has already laid out:
#    IT_SYS_CMD / IT_ADV_CWD / IT_SYS_RUN / IT_SYS_OUT / IT_SYS_RC
#  It only starts the runner. Waiting and reading the result are the
#  batch layer's job, so administrator and SYSTEM share one wait.
#
#  Exit codes:
#     0     accepted and started
#     1223  the user closed the UAC prompt
#     1     anything else (policy, antivirus, no console session)
#
#  Why Start-Process -Verb RunAs: it is the documented one-liner for
#  the shell "runas" verb, and on failure it throws a Win32Exception
#  instead of failing quietly, so a cancelled prompt can be told apart
#  from a refused one. The caller needs that difference: 1223 means the
#  user changed their mind and must not be retried with another method.
#
#  Encoding: pure ASCII on purpose, same rule as every other script
#  here. Windows PowerShell reads a BOM-less .ps1 as ANSI, and ASCII is
#  the only byte range that is identical in every ANSI code page. The
#  runner it writes is asked for explicitly as ANSI for the same reason
#  in reverse: cmd reads .cmd files in the OEM code page.
# ================================================================

param(
    [string]$Cwd = ''
)

$ErrorActionPreference = 'Stop'

$mode = [string]$env:IT_ELEV_MODE
if ([string]::IsNullOrEmpty($mode)) { $mode = 'console' }

# Start-Process wraps the real failure in one or two layers, hence the walk.
# 1223 = ERROR_CANCELLED, the only code that means "the user said no".
function Get-Win32Code {
    param([System.Exception]$Failure)
    $e = $Failure
    while ($null -ne $e) {
        if ($e -is [System.ComponentModel.Win32Exception]) {
            return [int]$e.NativeErrorCode
        }
        $e = $e.InnerException
    }
    return 1
}

# The runner is a .cmd on purpose. A runas call can only carry "program +
# one argument string", and building "cmd /c <command> > out" inside that
# string is a quoting problem with no good answer. Written verbatim into a
# file, the command keeps every character.
#   - the group "( ... )" sends the output of every part of a command
#     joined with & to the file, not just the last part's;
#   - redirection goes first on the exit-code line, because "echo 0>file"
#     would be read as a redirect of stream 0 and echo would print
#     "ECHO is on." instead.
function Write-Runner {
    param(
        [string]$Cmd,
        [string]$Dir,
        [string]$Run,
        [string]$Out,
        [string]$Rc
    )
    $nl = "`r`n"
    $text = '@echo off' + $nl +
            'cd /d "' + $Dir + '"' + $nl +
            '(' + $Cmd + ') > "' + $Out + '" 2>&1' + $nl +
            '>"' + $Rc + '" echo %errorlevel%' + $nl
    [System.IO.File]::WriteAllText($Run, $text, [System.Text.Encoding]::Default)
}

$shell = $env:ComSpec
if ([string]::IsNullOrEmpty($shell) -or -not (Test-Path -LiteralPath $shell)) {
    $shell = Join-Path $env:SystemRoot 'System32\cmd.exe'
}

# ------------------------------------------------------------ run mode
# Hand the runner to an elevated cmd and return. The elevated process is
# deliberately detached: the menu comes back at once, and the batch layer
# watches the exit-code file instead of a process handle it cannot hold.
if ($mode -eq 'run') {
    $cmd = [string]$env:IT_SYS_CMD
    $dir = [string]$env:IT_ADV_CWD
    $run = [string]$env:IT_SYS_RUN
    $out = [string]$env:IT_SYS_OUT
    $rc = [string]$env:IT_SYS_RC

    if ([string]::IsNullOrEmpty($cmd)) { $cmd = 'whoami /user' }
    if ([string]::IsNullOrEmpty($dir) -or -not (Test-Path -LiteralPath $dir)) {
        $dir = $env:SystemRoot
    }
    if ([string]::IsNullOrEmpty($run) -or [string]::IsNullOrEmpty($out) -or [string]::IsNullOrEmpty($rc)) {
        exit 1
    }

    Write-Runner -Cmd $cmd -Dir $dir -Run $run -Out $out -Rc $rc

    # One string, not an array: Start-Process quotes each array element on
    # its own, which would wrap the path inside an already quoted /c pair.
    $arguments = '/c "' + $run + '"'

    # No -WindowStyle here: it is documented to fight with -Verb on some
    # builds, and a failing method 1 would silently cost this machine the
    # only route that reports 1223 properly.
    try {
        Start-Process -FilePath $shell -ArgumentList $arguments -Verb RunAs | Out-Null
    } catch {
        $code = Get-Win32Code $_.Exception
        if ($code -eq 1223) { exit 1223 }
        exit 1
    }

    exit 0
}

# ------------------------------------------------------------ console mode
if ([string]::IsNullOrEmpty($Cwd)) { $Cwd = $env:SystemRoot }
if (-not (Test-Path -LiteralPath $Cwd)) { $Cwd = $env:SystemRoot }

# One string, not an array: Start-Process quotes each array element on its
# own, which would wrap the path inside an already quoted "cd /d" pair.
$arguments = '/k cd /d "' + $Cwd + '"'

try {
    Start-Process -FilePath $shell -ArgumentList $arguments -WorkingDirectory $Cwd -Verb RunAs | Out-Null
} catch {
    $code = Get-Win32Code $_.Exception
    if ($code -eq 1223) { exit 1223 }
    exit 1
}

exit 0

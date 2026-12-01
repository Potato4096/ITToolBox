# ================================================================
#  elevate.ps1 - the administrator console
#  Job: ask UAC for one elevated console and report what happened.
#       It holds no policy: lib\elevate.bat decides when to call it and
#       keeps its own fallback, so this file being unusable is a normal
#       outcome and not an error the user has to read about.
#
#  Called by lib\elevate.bat:
#    ... -File elevate.ps1 -Cwd <dir>
#
#  Exit codes:
#     0     the console was accepted and started
#     1223  the user closed the UAC prompt
#     1     anything else (policy, antivirus, no console session)
#
#  Why Start-Process -Verb RunAs: it is the documented one-liner for the
#  shell "runas" verb, and on failure it throws a Win32Exception instead
#  of failing quietly, so a cancelled prompt can be told apart from a
#  refused one. The caller needs that difference: 1223 means the user
#  changed their mind and must not be retried with another method.
#
#  Encoding: pure ASCII on purpose, same rule as every other script here.
#  Windows PowerShell reads a BOM-less .ps1 as ANSI, and ASCII is the only
#  byte range that is identical in every ANSI code page.
# ================================================================

param(
    [string]$Cwd = ''
)

$ErrorActionPreference = 'Stop'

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

if ([string]::IsNullOrEmpty($Cwd)) { $Cwd = $env:SystemRoot }
if (-not (Test-Path -LiteralPath $Cwd)) { $Cwd = $env:SystemRoot }

$shell = $env:ComSpec
if ([string]::IsNullOrEmpty($shell) -or -not (Test-Path -LiteralPath $shell)) {
    $shell = Join-Path $env:SystemRoot 'System32\cmd.exe'
}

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

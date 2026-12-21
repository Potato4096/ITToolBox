# ================================================================
#  elevate-ti.ps1 - the custom TrustedInstaller elevation script
#
#  Not an entry of the elevation layer: the TI command prompt passes this
#  file to the SYSTEM custom-program path, which starts it as SYSTEM in
#  the user's session (IT_ELEV_UI=1). The script then takes the token of
#  the TrustedInstaller service process and opens cmd.exe titled
#  TrustedInstaller on the current desktop.
#
#  Why it must run as SYSTEM first: TrustedInstaller runs on demand, its
#  process needs SeDebugPrivilege to be opened, and SYSTEM holds that
#  privilege enabled while an administrator holds it trimmed. That is why
#  the copy cannot be made in one step from the user's own account.
#
#  The token work itself is split the same way as the SYSTEM path:
#  elevate-token.ps1 gets the token (Get-ITToken -Account ti), and
#  elevate-ui.ps1 moves it to the active session and starts the console.
#
#  Encoding: pure ASCII, same rule as every other script here.
# ================================================================

$here = Split-Path -Parent $MyInvocation.MyCommand.Definition
$ui = Join-Path $here 'elevate-ui.ps1'

if (-not (Test-Path -LiteralPath $ui -PathType Leaf)) {
    Write-Output '[ti] elevate-ui.ps1 is missing'
    exit 1
}

$psExe = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
if (Test-Path -LiteralPath $psExe -PathType Leaf) {
    & $psExe -NoProfile -ExecutionPolicy Bypass -File $ui -Account ti
} else {
    & $ui -Account ti
}
exit $LASTEXITCODE

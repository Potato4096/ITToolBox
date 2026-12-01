' ================================================================
'  elevate.vbs - the administrator console, fallback route
'  Job: exactly what elevate.ps1 does - one elevated console - for the
'       machines where PowerShell is missing, blocked by policy or
'       running in Constrained Language mode. WSH has shipped since
'       Windows 98, so this route covers XP through 11 and is the reason
'       the administrator entry never needs to be marked unavailable.
'
'  Input (environment variables, set by lib\elevate.bat):
'    IT_ELEV_CWD   folder the new console starts in
'
'  Exit codes:
'     0     the console was accepted and started
'     1223  the user closed the UAC prompt
'     1     anything else
'     9009  internal error, the shell object could not be created
'
'  Why ShellExecute "runas": the verb belongs to the shell, not to WSH,
'  so it exists on every Windows that has UAC. A cancelled prompt comes
'  back as a VBScript runtime error whose HRESULT is 0x800704C7 - Win32
'  code 1223 in the low word - which is the one failure worth reporting
'  separately, because it means the user changed their mind.
' ================================================================
Option Explicit

Dim sh, fso, cwd, args, shellExe, rc

' CreateObject raises instead of returning Nothing, so the guard has to be
' Err.Number and not an Is Nothing test. Both objects ship with WSH itself,
' so this branch only fires on a deliberately broken installation.
On Error Resume Next
Set sh = CreateObject("WScript.Shell")
If Err.Number <> 0 Then WScript.Quit 9009
Err.Clear
Set fso = CreateObject("Scripting.FileSystemObject")
If Err.Number <> 0 Then WScript.Quit 9009
Err.Clear
On Error GoTo 0

' ExpandEnvironmentStrings leaves an unknown name untouched, so an empty
' result has to be detected by comparing with the literal placeholder.
cwd = sh.ExpandEnvironmentStrings("%IT_ELEV_CWD%")
If cwd = "%IT_ELEV_CWD%" Then cwd = ""
If cwd = "" Then cwd = sh.CurrentDirectory
If Not fso.FolderExists(cwd) Then cwd = sh.CurrentDirectory

shellExe = sh.ExpandEnvironmentStrings("%ComSpec%")
If shellExe = "%ComSpec%" Then shellExe = "cmd.exe"

' The /k keeps the prompt open after the initial cd, which is the whole
' point of this entry: a console the user can go on typing in.
args = "/k cd /d """ & cwd & """"

rc = 0
On Error Resume Next
sh.ShellExecute shellExe, args, cwd, "runas", 1
If Err.Number <> 0 Then
    If Err.Number = -2147023673 Then
        rc = 1223
    Else
        rc = 1
    End If
    Err.Clear
End If
On Error GoTo 0

WScript.Quit rc

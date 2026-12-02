' ================================================================
'  elevate-admin.vbs - the administrator console, method 2
'  Job: hand cmd.exe to the shell's "runas" verb, which is what puts
'       the UAC prompt on screen and starts the console with the full
'       administrator token. No password is involved: the prompt asks
'       the user to confirm, not to type anything.
'
'  Called by lib\elevate.bat after method 1 (elevate-admin.ps1) has
'  failed or been skipped. The plan arrives in the environment, so no
'  path has to survive cmd's quoting:
'    IT_ADV_CWD   directory the console should stand in
'    IT_ELEV_CONS the file the console should run there, if any - it holds
'                 the cd and, when the caller asked for one, the command
'    ComSpec      the shell to start
'
'  Exit codes:
'     0     the console was accepted and started
'     1223  the user closed the UAC prompt
'     1     anything else (policy, antivirus, no interactive session)
'     9009  internal error, a WSH object could not be created
'
'  Why ShellExecute "runas": the verb belongs to the shell, not to WSH,
'  so it exists on every Windows that has UAC. A cancelled prompt comes
'  back as a VBScript runtime error whose HRESULT is 0x800704C7 - Win32
'  code 1223 in the low word - which is the one failure worth reporting
'  separately, because it means the user changed their mind and no
'  further route should ask again.
'
'  Nothing is waited for: the console is for whoever is sitting at the
'  machine, so this returns as soon as the shell has accepted it.
'
'  Encoding: pure ASCII, same rule as every other script here.
' ================================================================
Option Explicit

Dim sh, fso, cwd, shellExe, job, arg, rc, err, hidden, mode, win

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

cwd = sh.Environment("PROCESS")("IT_ADV_CWD")
If Len(cwd) = 0 Then cwd = sh.ExpandEnvironmentStrings("%SystemRoot%")
If Not fso.FolderExists(cwd) Then cwd = sh.ExpandEnvironmentStrings("%SystemRoot%")
If Not fso.FolderExists(cwd) Then cwd = sh.CurrentDirectory

shellExe = sh.Environment("PROCESS")("ComSpec")
If Len(shellExe) = 0 Then shellExe = "cmd.exe"

' Two consoles, one callsite. With a job file the console runs it (it does
' the cd itself), without one it is the bare "cd then prompt" this entrance
' has always opened. The path is wrapped once - cmd takes a quoted single
' argument to /k as the command to run.
'
' IT_ELEV_HIDDEN=1 changes the shape, not the jump: /c instead of /k and a
' hidden window (the last ShellExecute argument is the show state, 0 hides).
' The SYSTEM route borrows a token that way for three scheduler calls and
' never puts a window on screen the user did not ask for.
job = sh.Environment("PROCESS")("IT_ELEV_CONS")
hidden = sh.Environment("PROCESS")("IT_ELEV_HIDDEN")
mode = "/k"
win = 1
If hidden = "1" Then
    mode = "/c"
    win = 0
End If
If Len(job) > 0 Then
    arg = mode & " call """ & job & """"
Else
    arg = mode & " cd /d """ & cwd & """"
End If

rc = 0
On Error Resume Next
' /k keeps the prompt open after the cd, which is the whole point
' of this entry: a console the user can go on typing in.
sh.ShellExecute shellExe, arg, cwd, "runas", win
If Err.Number <> 0 Then
    err = Err.Number
    Err.Clear
    If err = -2147023673 Then
        rc = 1223
    Else
        rc = 1
    End If
End If
On Error GoTo 0

WScript.Quit rc

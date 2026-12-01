' ================================================================
'  elevate.vbs - the administrator engines, fallback route
'  Job: exactly what elevate.ps1 does, for the machines where
'       PowerShell is missing, blocked by policy or running in
'       Constrained Language mode. WSH has shipped since Windows 98,
'       so this route covers XP through 11 and is the reason the
'       administrator entries never need to be marked unavailable.
'
'  Two modes, chosen by IT_ELEV_MODE (set by lib\elevate.bat):
'    console  one elevated console, standing in IT_ELEV_CWD
'    run      one elevated run of the prepared runner
'             (IT_SYS_CMD / IT_ADV_CWD / IT_SYS_RUN / IT_SYS_OUT / IT_SYS_RC)
'
'  Exit codes:
'     0     the process was accepted and started
'     1223  the user closed the UAC prompt
'     1     anything else
'     9009  internal error, a WSH object could not be created
'
'  Why ShellExecute "runas": the verb belongs to the shell, not to WSH,
'  so it exists on every Windows that has UAC. A cancelled prompt comes
'  back as a VBScript runtime error whose HRESULT is 0x800704C7 - Win32
'  code 1223 in the low word - which is the one failure worth reporting
'  separately, because it means the user changed their mind.
' ================================================================
Option Explicit

Dim sh, fso, env2, mode, result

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

Set env2 = sh.Environment("PROCESS")

mode = env2("IT_ELEV_MODE")
If Len(mode) = 0 Then mode = "console"

If mode = "run" Then
    result = RunElevated(sh, fso, env2)
Else
    result = OpenConsole(sh, fso, env2)
End If

WScript.Quit result

' ---------------------------------------------------------------- console
Function OpenConsole(sh, fso, env2)
    Dim cwd, shellExe, args, rc

    ' ExpandEnvironmentStrings leaves an unknown name untouched, so an
    ' empty result has to be detected by comparing with the placeholder.
    cwd = env2("IT_ELEV_CWD")
    If Len(cwd) = 0 Then cwd = sh.CurrentDirectory
    If Not fso.FolderExists(cwd) Then cwd = sh.CurrentDirectory

    shellExe = env2("ComSpec")
    If Len(shellExe) = 0 Then shellExe = "cmd.exe"

    ' The /k keeps the prompt open after the initial cd, which is the whole
    ' point of this entry: a console the user can go on typing in.
    args = "/k cd /d """ & cwd & """"

    rc = 0
    On Error Resume Next
    sh.ShellExecute shellExe, args, cwd, "runas", 1
    If Err.Number <> 0 Then rc = CancelledOrFailed()
    Err.Clear
    On Error GoTo 0
    OpenConsole = rc
End Function

' ---------------------------------------------------------------- run mode
Function RunElevated(sh, fso, env2)
    Dim cmd, cwd, run, out, rcfile, nl, q, text, rc, rcPath

    cmd = env2("IT_SYS_CMD")
    cwd = env2("IT_ADV_CWD")
    run = env2("IT_SYS_RUN")
    out = env2("IT_SYS_OUT")
    rcfile = env2("IT_SYS_RC")

    If Len(cmd) = 0 Then cmd = "whoami /user"
    If Len(run) = 0 Or Len(out) = 0 Or Len(rcfile) = 0 Then
        RunElevated = 1
        Exit Function
    End If
    If Len(cwd) = 0 Then cwd = env2("SystemRoot")
    If Len(cwd) = 0 Then cwd = "C:\Windows"
    If Not fso.FolderExists(cwd) Then cwd = "C:\Windows"

    nl = vbCrLf
    q = Chr(34)
    text = "@echo off" & nl & _
           "cd /d " & q & cwd & q & nl & _
           "(" & cmd & ") > " & q & out & q & " 2>&1" & nl & _
           ">" & q & rcfile & q & " echo %errorlevel%" & nl

    If Not WriteRunner(fso, run, text) Then
        RunElevated = 1
        Exit Function
    End If

    rcPath = q & run & q
    rc = 0
    On Error Resume Next
    ' Window style 0: the runner captures everything, so a console would only
    ' be a black flash on top of the menu.
    sh.ShellExecute "cmd.exe", "/c " & rcPath, cwd, "runas", 0
    If Err.Number <> 0 Then rc = CancelledOrFailed()
    Err.Clear
    On Error GoTo 0
    RunElevated = rc
End Function

' ---------------------------------------------------------------- helpers
Function CancelledOrFailed()
    ' 0x800704C7 is ERROR_CANCELLED (1223) seen through COM. It is the only
    ' failure that must stop the chain: asking again through another route
    ' would show a prompt the user has just dismissed.
    If Err.Number = -2147023673 Then
        CancelledOrFailed = 1223
    Else
        CancelledOrFailed = 1
    End If
End Function

' ADODB is the only built-in way to write a text file in a chosen code
' page; the file system object can only do ASCII or UTF-16, and cmd would
' read the latter as garbage. If ADODB is missing or refuses the charset,
' ASCII is still correct for every command that is not Chinese, so the
' fallback stays useful instead of failing outright.
Function WriteRunner(f, path, body)
    Dim st, tf, ok
    ok = False
    On Error Resume Next
    Set st = CreateObject("ADODB.Stream")
    If Err.Number = 0 Then
        st.Type = 2
        st.Charset = "gb2312"
        st.Open
        st.WriteText body
        st.SaveToFile path, 2
        st.Close
        If Err.Number = 0 Then ok = True
        Err.Clear
    End If
    If Not ok Then
        Err.Clear
        Set tf = f.CreateTextFile(path, True, False)
        If Err.Number = 0 Then
            tf.Write body
            tf.Close
            If Err.Number = 0 Then ok = True
            Err.Clear
        End If
    End If
    On Error GoTo 0
    WriteRunner = ok
End Function

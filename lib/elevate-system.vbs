' ================================================================
'  elevate-system.vbs - the SYSTEM console, method 2
'  Job: the same task as elevate-system.ps1, built with the tools
'       that have shipped with every Windows since XP: WSH writes a
'       two line launcher, schtasks creates and starts the task.
'
'  Why it exists: New-ScheduledTask* arrived with PowerShell 3, so
'  Windows 7 and XP cannot use method 1. schtasks /ru SYSTEM is on
'  every one of them.
'
'  Same contract as the .ps1: the plan arrives in the environment,
'  start and return, exit 0 or 1.
'
'  /it is this route's way of asking for the same interactive token
'  the .ps1 asks for with -LogonType Interactive.
'
'  Why a launcher file: schtasks has no way to set the working
'  directory of a task, so cmd.exe would open in System32. Two lines
'  in a .cmd - cd, then cmd /k - put the prompt where the user was.
'
'  Encoding: ASCII source. The launcher is written as GBK on purpose:
'  cmd reads .cmd files in the OEM code page, not as UTF-8.
' ================================================================

Option Explicit

Dim sh, fso, env2
Dim cwd, run, task, it
Dim nl, q, text, arg, short

Set sh = CreateObject("WScript.Shell")
Set fso = CreateObject("Scripting.FileSystemObject")
Set env2 = sh.Environment("PROCESS")

cwd = env2("IT_ADV_CWD")
run = env2("IT_SYS_RUN")
task = env2("IT_SYS_TASK")

If Len(task) = 0 Then task = "ITToolBox_System"
If Len(run) = 0 Then WScript.Quit 1
If Len(cwd) = 0 Then cwd = env2("SystemRoot")
If Len(cwd) = 0 Then cwd = "C:\Windows"
If Not fso.FolderExists(cwd) Then cwd = "C:\Windows"

nl = vbCrLf
q = Chr(34)

text = "@echo off" & nl & _
       "cd /d " & q & cwd & q & nl & _
       q & "%ComSpec%" & q & " /k" & nl

If Not WriteLauncher(fso, run, text) Then WScript.Quit 1

' A task left over from an earlier session may still be holding a
' console; /f then only replaces the definition, not that instance.
sh.Run "schtasks /delete /tn " & q & task & q & " /f", 0, True

' /tr takes one argument string with no room for quoting of its own,
' so a path with spaces is handed over through its short name, or
' wrapped in the single quotes the scheduler accepts.
arg = q & run & q
If InStr(run, " ") > 0 Then
    short = ShortPath(fso, run)
    If Len(short) > 0 And InStr(short, " ") = 0 Then
        arg = q & short & q
    Else
        arg = q & "'" & run & "'" & q
    End If
End If

' schtasks spells "interactive token" as /it: the task then runs only
' while that account has a session, which is what puts the console on
' the desktop the user is looking at. XP has no session isolation - a
' SYSTEM console is visible there either way - and /it would only add
' "run only when the user is logged on", which SYSTEM never is.
it = ""
If env2("IT_NT5") <> "1" Then it = " /it"

If sh.Run("schtasks /create /tn " & q & task & q & " /tr " & arg & _
          " /sc once /st 00:00 /ru SYSTEM" & it & " /f", 0, True) <> 0 Then
    ' /f only exists from Vista on; XP says "already exists" instead,
    ' and the delete above has just made sure it does not.
    If sh.Run("schtasks /create /tn " & q & task & q & " /tr " & arg & _
              " /sc once /st 00:00 /ru SYSTEM" & it, 0, True) <> 0 Then WScript.Quit 1
End If
If sh.Run("schtasks /run /tn " & q & task & q, 0, True) <> 0 Then WScript.Quit 1

WScript.Quit 0

' ---------------------------------------------------------------- helpers
' ADODB is the only built-in way to write a text file in a chosen code
' page; the file system object can only do ASCII or UTF-16, and cmd
' would read the latter as garbage. If ADODB is missing or refuses the
' charset, ASCII is still correct for every path that is not Chinese,
' so the fallback stays useful instead of failing outright.
Function WriteLauncher(f, path, body)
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
    WriteLauncher = ok
End Function

Function ShortPath(f, path)
    Dim r
    r = ""
    On Error Resume Next
    r = f.GetFile(path).ShortPath
    If Err.Number <> 0 Then r = ""
    Err.Clear
    On Error GoTo 0
    ShortPath = r
End Function

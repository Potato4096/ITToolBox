' ================================================================
'  elevate-system.vbs - the SYSTEM task, method 2
'  Job: same as elevate-system.ps1, done with the two engines that
'       have shipped with Windows since 2000 instead of PowerShell:
'       the file system object writes the runner, schtasks creates
'       and starts the task.
'
'  Why it exists: New-ScheduledTask* only arrived with Windows 8 and
'  PowerShell 3. schtasks.exe is on every machine from XP up, so this
'  is the route that keeps :RunAsSystem working on the old builds the
'  toolbox still supports.
'
'  Same contract as the .ps1: arguments through the environment, start
'  and return, exit 0 or 1. The wait belongs to lib\elevate.bat.
'
'  Encoding: ASCII source. The runner is written as GBK on purpose -
'  cmd reads .cmd files in the OEM code page, not as UTF-8.
' ================================================================

Option Explicit

Dim sh, fso, env2
Dim cmd, cwd, run, out, rc, task
Dim nl, q, text, arg, short

Set sh = CreateObject("WScript.Shell")
Set fso = CreateObject("Scripting.FileSystemObject")
Set env2 = sh.Environment("PROCESS")

cmd = env2("IT_SYS_CMD")
cwd = env2("IT_ADV_CWD")
run = env2("IT_SYS_RUN")
out = env2("IT_SYS_OUT")
rc = env2("IT_SYS_RC")
task = env2("IT_SYS_TASK")

If Len(cmd) = 0 Then cmd = "whoami /user"
If Len(task) = 0 Then task = "ITToolBox_System"
If Len(run) = 0 Or Len(out) = 0 Or Len(rc) = 0 Then WScript.Quit 1
If Len(cwd) = 0 Then cwd = env2("SystemRoot")
If Len(cwd) = 0 Then cwd = "C:\Windows"
If Not fso.FolderExists(cwd) Then cwd = "C:\Windows"

nl = vbCrLf
q = Chr(34)

' The command is wrapped in a group so that a command joined with &
' still sends every part's output to the file, not just the last one's.
text = "@echo off" & nl & _
       "cd /d " & q & cwd & q & nl & _
       "(" & cmd & ") > " & q & out & q & " 2>&1" & nl & _
       ">" & q & rc & q & " echo %errorlevel%" & nl

If Not WriteRunner(fso, run, text) Then WScript.Quit 1

' Clear the previous task first: /f alone would overwrite the
' definition, but not the state a half-finished run left behind.
sh.Run "schtasks /delete /tn " & q & task & q & " /f", 0, True

' /tr takes a path with no room for quoting of its own, so a path with
' spaces is handed over through its short name, or wrapped in the
' single quotes the scheduler accepts around an action path.
arg = q & run & q
If InStr(run, " ") > 0 Then
    short = ShortPath(fso, run)
    If Len(short) > 0 And InStr(short, " ") = 0 Then
        arg = q & short & q
    Else
        arg = q & "'" & run & "'" & q
    End If
End If

If sh.Run("schtasks /create /tn " & q & task & q & " /tr " & arg & _
          " /sc once /st 00:00 /ru SYSTEM /f", 0, True) <> 0 Then
    ' /f only exists from Vista on; XP says "already exists" instead, and
    ' the delete above has just made sure it does not.
    If sh.Run("schtasks /create /tn " & q & task & q & " /tr " & arg & _
              " /sc once /st 00:00 /ru SYSTEM", 0, True) <> 0 Then WScript.Quit 1
End If
If sh.Run("schtasks /run /tn " & q & task & q, 0, True) <> 0 Then WScript.Quit 1

WScript.Quit 0

' ---------------------------------------------------------------- helpers
' ADODB is the only built-in way to write a text file in a chosen
' code page; the file system object can only do ASCII or UTF-16, and
' cmd would read the latter as garbage. If ADODB is missing or refuses
' the charset, ASCII is still correct for every command that is not
' Chinese, so the fallback stays useful instead of failing outright.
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

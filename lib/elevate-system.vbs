' ================================================================
'  elevate-system.vbs - the SYSTEM command, method 2
'  Job: register the one-shot SYSTEM task lib\elevate.bat has described.
'       Starting it is the batch's job, so that exactly one place starts
'       it whichever method built it. Nothing is waited for and nothing is
'       read back: the batch keeps watching the result files, exactly as it
'       does for method 1.
'
'  Why it exists: it is method 1 said again through another host. cmd's
'  quoting is one layer deep and schtasks has its own ideas about an
'  argument, so the same /create that left the caller's shell in the wrong
'  state here gets a second, independent attempt from WSH, which reports
'  failure as a number instead of as a console full of text.
'
'  The plan arrives in the environment:
'    IT_SYS_TASK   task name
'    IT_SYS_TR     the whole command line the scheduler should run
'
'  Exit codes:
'     0   task created
'     1   anything else - method 3 gets its turn
'
'  No logon type is asked for: a SYSTEM task registered by schtasks runs
'  whether or not anybody is logged on, which is what a command wants.
'  The interactive token a console would need is a different entry's job.
'
'  IT_SYS_TR carries no double quote - the batch builds it that way on
'  purpose, see :SysRunner - so wrapping it once is enough and cannot be
'  split in the wrong place.
'
'  Encoding: pure ASCII, same rule as every other script here.
' ================================================================
Option Explicit

Dim sh, env2
Dim q, tr, task, arg, tryWithF, tryBare

On Error Resume Next
Set sh = CreateObject("WScript.Shell")
If Err.Number <> 0 Then WScript.Quit 1
Err.Clear
On Error GoTo 0

Set env2 = sh.Environment("PROCESS")

tr = env2("IT_SYS_TR")
task = env2("IT_SYS_TASK")
If Len(task) = 0 Then task = "ITToolBox_System"
If Len(tr) = 0 Then WScript.Quit 1

q = Chr(34)

' A task left over from an earlier run still holds its definition; /f would
' replace that, but the delete is the only form that works on XP too.
sh.Run "schtasks /delete /tn " & q & task & q & " /f", 0, True

arg = q & tr & q

tryWithF = "schtasks /create /tn " & q & task & q & " /tr " & arg & _
           " /sc once /st 00:00 /ru SYSTEM /f"
tryBare = "schtasks /create /tn " & q & task & q & " /tr " & arg & _
          " /sc once /st 00:00 /ru SYSTEM"

' /f only exists from Vista on; XP says "already exists" instead, and the
' delete above has just made sure it does not.
If sh.Run(tryWithF, 0, True) <> 0 Then
    If sh.Run(tryBare, 0, True) <> 0 Then WScript.Quit 1
End If

WScript.Quit 0

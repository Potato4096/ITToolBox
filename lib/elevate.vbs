' ================================================================
'  elevate.vbs - elevation engine
'  Job: run one command in an administrator context and hand back
'       its exit code. Contains no business logic - the command is
'       always supplied by the caller through an environment variable.
'
'  Input (environment variables, set by elevate.bat):
'    IT_ELEV_CMD   command string, several commands may be joined with &
'    IT_ELEV_OUT   file the command output is written to
'    IT_ADMIN      1 = already elevated, 0 = standard user
'    IT_ROOT       working directory (toolbox root)
'    IT_ELEV_WINDOW 1 = open an elevated console instead of running a command
'    IT_ELEV_MODE  build = write the temporary batch and stop, do not run it
'    IT_ELEV_BAT   file to write in build mode
'    IT_ELEV_DONE  done marker to write in build mode
'
'  Exit code:
'    the command's own exit code / 1223 = UAC cancelled / 9009 = internal error
'
'  How it works:
'    1) The command goes into a temporary .bat instead of being pasted
'       onto one command line. Commands carry quotes (image names,
'       paths) and nested quoting is nearly impossible to align by
'       hand; letting cmd parse a file gets it right for free.
'    2) Output redirection is attached to "call :__RUN", not to the
'       command itself, so commands joined with & all land in the same
'       file and parentheses inside the command cannot break it.
'    3) ShellExecute elevation is asynchronous and returns no exit
'       code, so the temporary bat writes %errorlevel% into a done
'       file and this script polls for it.
'    4) No PowerShell: systems older than Vista usually lack it, while
'       WSH has shipped since Windows 98 and covers XP through 11.
'    5) Build mode writes the same temporary batch for somebody else to
'       run: the SYSTEM route registers a scheduled task whose action is
'       that file. Writing it here and not in batch keeps the command
'       byte for byte - echo would treat & | < > as syntax.
'
'  Encoding: this file is deliberately pure ASCII. WSH reads .vbs as
'  ANSI, so keeping it ASCII means the code page never matters.
' ================================================================

Option Explicit

Dim fso, sh, env
Dim cmdText, outFile, doneFile, batFile, cwd, isAdmin, code
Dim winMode, shellApp, buildBat, buildDone, q

Set fso = CreateObject("Scripting.FileSystemObject")
Set sh = CreateObject("WScript.Shell")
Set env = sh.Environment("PROCESS")

cmdText = Trim(env("IT_ELEV_CMD"))
outFile = Trim(env("IT_ELEV_OUT"))
isAdmin = Trim(env("IT_ADMIN"))
cwd = Trim(env("IT_ROOT"))

If cmdText = "" Then
    WScript.Quit 9009
End If
If outFile = "" Then
    outFile = sh.ExpandEnvironmentStrings("%TEMP%") & "\itb_elev_out.txt"
End If
If cwd = "" Then
    cwd = sh.CurrentDirectory
ElseIf Not fso.FolderExists(cwd) Then
    cwd = sh.CurrentDirectory
End If

' ---------------- build mode ----------------
' Hand the temporary batch to somebody else: lib\elevate.bat uses this when
' the command has to run as SYSTEM, where the scheduler owns the process and
' only a file path can be handed to it. The text is written as it came in.
If Trim(env("IT_ELEV_MODE")) = "build" Then
    buildBat = Trim(env("IT_ELEV_BAT"))
    buildDone = Trim(env("IT_ELEV_DONE"))
    If buildBat = "" Then WScript.Quit 9009
    If buildDone = "" Then buildDone = outFile & ".done"
    BuildBat buildBat, outFile, buildDone, cmdText, cwd
    WScript.Quit 0
End If

' ---------------- window mode ----------------
' The administrator console entry uses this when PowerShell is missing or
' blocked. There is a console to open, not a command to run: ShellExecute
' returns as soon as UAC answers, so no exit code can be collected and the
' only reportable failure is the prompt being dismissed.
winMode = Trim(env("IT_ELEV_WINDOW"))
If winMode = "1" Then
    Set shellApp = CreateObject("Shell.Application")
    On Error Resume Next
    shellApp.ShellExecute "cmd.exe", "/k cd /d " & Chr(34) & cwd & Chr(34), cwd, "runas", 1
    If Err.Number <> 0 Then
        Err.Clear
        On Error Goto 0
        WScript.Quit 1
    End If
    On Error Goto 0
    WScript.Quit 0
End If

doneFile = outFile & ".done"
batFile = fso.GetParentFolderName(outFile)
If batFile = "" Then batFile = sh.ExpandEnvironmentStrings("%TEMP%")
batFile = fso.BuildPath(batFile, "itb_elev_run.bat")

' Clear leftovers from the previous run so an old exit code is never
' mistaken for this run's result.
On Error Resume Next
If fso.FileExists(outFile) Then fso.DeleteFile outFile, True
If fso.FileExists(doneFile) Then fso.DeleteFile doneFile, True
If fso.FileExists(batFile) Then fso.DeleteFile batFile, True
On Error Goto 0

' ---------------- dry run: print the command, do not execute ----------------
If Trim(env("IT_ELEV_DRYRUN")) = "1" Then
    Dim td, who
    who = "standard user"
    If isAdmin = "1" Then who = "administrator"
    Set td = fso.CreateTextFile(outFile, True, False)
    td.WriteLine "[dry-run] permission: " & who
    td.WriteLine "[dry-run] command: " & cmdText
    td.Close
    WScript.Quit 0
End If

' ---------------- build the temporary batch file ----------------
q = Chr(34)
BuildBat batFile, outFile, doneFile, cmdText, cwd

' ---------------- execute ----------------
If isAdmin = "1" Then
    ' Already elevated: run in place, no new window, no UAC, wait for it.
    code = sh.Run(q & batFile & q, 0, True)
Else
    ' Standard user: shell runas raises the UAC prompt. The call does not
    ' wait, so completion is detected through the done file.
    Dim app
    Set app = CreateObject("Shell.Application")
    On Error Resume Next
    app.ShellExecute "cmd.exe", "/s /c " & q & batFile & q, cwd, "runas", 0
    If Err.Number <> 0 Then
        Err.Clear
        On Error Goto 0
        ' User clicked No on the UAC prompt, or policy forbids elevation.
        On Error Resume Next
        fso.DeleteFile batFile, True
        On Error Goto 0
        WScript.Quit 1223
    End If
    On Error Goto 0
    code = WaitDone(doneFile)
End If

' ---------------- collect the exit code ----------------
If fso.FileExists(doneFile) Then
    Dim tsv, line
    line = ""
    On Error Resume Next
    Set tsv = fso.OpenTextFile(doneFile, 1)
    If Not tsv.AtEndOfStream Then line = Trim(tsv.ReadLine())
    tsv.Close
    On Error Goto 0
    If IsNumeric(line) Then code = CLng(line)
End If

On Error Resume Next
fso.DeleteFile batFile, True
fso.DeleteFile doneFile, True
On Error Goto 0

WScript.Quit code

' ------------------------------------------------------------ wait for child
' Look at the done marker every 200 ms, at most 600 times (about two
' minutes). Power and firewall commands finish in seconds; a timeout means
' the elevated process was blocked by the system.
Function WaitDone(path)
    Dim i
    WaitDone = 1
    For i = 1 To 600
        If fso.FileExists(path) Then
            WaitDone = 0
            Exit Function
        End If
        WScript.Sleep 200
    Next
End Function

' ------------------------------------------------------------ build batch
' Write the batch that actually runs the command:
'
'   @echo off
'   chcp 936
'   cd /d "<start folder>"          (only when one is given)
'   call :__RUN 1>"<out>" 2>&1
'   >"<done>" echo %errorlevel%
'   :__RUN
'   <the command, verbatim>
'
' Redirection is attached to the call and not to the command, so several
' commands joined with & still share one output file and parentheses inside
' the command cannot break the redirection. The command line is written as
' received: no echo, no escaping, nothing to get wrong.
Sub BuildBat(batPath, outPath, donePath, text, cdPath)
    Dim ts, qq
    qq = Chr(34)
    Set ts = fso.CreateTextFile(batPath, True, False)
    ts.WriteLine "@echo off"
    ts.WriteLine "chcp 936 >nul 2>&1"
    If cdPath <> "" Then
        If fso.FolderExists(cdPath) Then ts.WriteLine "cd /d " & qq & cdPath & qq
    End If
    ts.WriteLine "call :__RUN 1>" & qq & outPath & qq & " 2>&1"
    ts.WriteLine ">" & qq & donePath & qq & " echo %errorlevel%"
    ts.WriteLine "exit /b 0"
    ts.WriteLine ":__RUN"
    ts.WriteLine text
    ts.Close
End Sub

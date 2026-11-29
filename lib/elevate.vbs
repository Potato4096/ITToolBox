' ================================================================
'  elevate.vbs - 提权器内核
'  职责：保证一条命令在管理员上下文执行完毕，并回传它的退出码。
'        不含任何业务逻辑，命令内容全部由调用方通过环境变量传入。
'
'  输入（环境变量，由 elevate.bat 设置）：
'    IT_ELEV_CMD   要执行的命令串，可用 & 串联多条
'    IT_ELEV_OUT   命令输出写入的文件
'    IT_ADMIN      1 = 当前已是管理员，0 = 普通权限
'    IT_ROOT       工作目录（工具箱根目录）
'
'  退出码：
'    命令自身的退出码 / 1223 = 用户取消了 UAC / 9009 = 自身异常
'
'  实现要点：
'    1) 命令写进一个临时 .bat，而不是拼成一行交给 cmd。
'       命令里可能带引号（进程名、路径），拼进命令行时引号层数极难对齐；
'       写进文件后由 cmd 自己解析，天然正确。
'    2) 输出重定向挂在 call :__RUN 上，而不是挂在命令本身上。
'       这样命令里用 & 串联的多条语句会全部写进同一个文件，
'       也不会因为命令里出现括号而破坏重定向块。
'    3) ShellExecute 提权是异步的、拿不到退出码，所以让临时 bat 在最后
'       把 %errorlevel% 写进 done 文件，本脚本轮询该文件得知执行结束。
'    4) 不用 PowerShell：Vista 之前的系统通常没有 PowerShell，
'       而 WSH 从 Windows 98 起就是系统自带组件，XP 到 11 全覆盖。
'
'  注意：本文件必须保存为 ANSI/GBK，UTF-8 在旧版 WSH 里会读到乱码。
' ================================================================

Option Explicit

Dim fso, sh, env
Dim cmdText, outFile, doneFile, batFile, cwd, isAdmin, code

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

doneFile = outFile & ".done"
batFile = fso.GetParentFolderName(outFile)
If batFile = "" Then batFile = sh.ExpandEnvironmentStrings("%TEMP%")
batFile = fso.BuildPath(batFile, "itb_elev_run.bat")

' 清理上一轮的残留，避免把旧退出码当成本次结果
On Error Resume Next
If fso.FileExists(outFile) Then fso.DeleteFile outFile, True
If fso.FileExists(doneFile) Then fso.DeleteFile doneFile, True
If fso.FileExists(batFile) Then fso.DeleteFile batFile, True
On Error Goto 0

' ---------------- 试运行：只把命令写出来，不执行 ----------------
If Trim(env("IT_ELEV_DRYRUN")) = "1" Then
    Dim td, who
    who = "普通权限"
    If isAdmin = "1" Then who = "管理员"
    Set td = fso.CreateTextFile(outFile, True, False)
    td.WriteLine "[试运行] 权限：" & who
    td.WriteLine "[试运行] 命令：" & cmdText
    td.Close
    WScript.Quit 0
End If

' ---------------- 生成临时批处理 ----------------
Dim ts, q
q = Chr(34)
Set ts = fso.CreateTextFile(batFile, True, False)
ts.WriteLine "@echo off"
ts.WriteLine "chcp 936 >nul 2>&1"
ts.WriteLine "call :__RUN 1>" & q & outFile & q & " 2>&1"
ts.WriteLine ">" & q & doneFile & q & " echo %errorlevel%"
ts.WriteLine "exit /b 0"
ts.WriteLine ":__RUN"
ts.WriteLine cmdText
ts.Close

' ---------------- 执行 ----------------
If isAdmin = "1" Then
    ' 已是管理员：原地执行，不新建窗口、不弹 UAC，等它跑完
    code = sh.Run(q & batFile & q, 0, True)
Else
    ' 普通权限：借 shell 的 runas 触发 UAC；该调用不等待，靠 done 文件感知结束
    Dim app
    Set app = CreateObject("Shell.Application")
    On Error Resume Next
    app.ShellExecute "cmd.exe", "/s /c " & q & batFile & q, cwd, "runas", 0
    If Err.Number <> 0 Then
        Err.Clear
        On Error Goto 0
        ' 用户在 UAC 窗口点了"否"，或策略禁止提权
        On Error Resume Next
        fso.DeleteFile batFile, True
        On Error Goto 0
        WScript.Quit 1223
    End If
    On Error Goto 0
    code = WaitDone(doneFile)
End If

' ---------------- 取回退出码 ----------------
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

' ------------------------------------------------------------ 等待子进程
' 每 200 毫秒看一次完成标记，最多等 maxTicks 次（600 次约 2 分钟）。
' 电源、防火墙这类命令都是秒级完成，超时说明提权进程被系统拦住了。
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

@echo off
rem ================================================================
rem  elevate.bat - 通用提权器（全项目唯一的权限入口）
rem  职责：把"需要管理员才能做的事"集中到一处。业务模块不再自己判断权限、
rem        不再自己弹 UAC，只在动手前调用本文件。
rem
rem  接口：
rem    call elevate.bat :Check
rem        只检测，零弹窗。已是管理员 -> errorlevel 0；普通权限 -> errorlevel 1。
rem        同时设置 IT_ADMIN=1/0 与 IT_ADMIN_TAG=管理员/普通，供界面显示。
rem
rem    call elevate.bat :Run
rem        确保 IT_ELEV_CMD 这条命令以管理员权限执行完毕。
rem          已是管理员 -> 原地执行，不弹窗、不换窗口，菜单现场保留
rem          普通权限   -> 弹一次 UAC，在管理员上下文执行，等待完成后回显输出
rem        返回命令自身的退出码；1223 = 用户取消了提权。
rem
rem  用法：
rem    set "IT_ELEV_CMD=taskkill /F /PID 1234"
rem    call "%IT_LIB%\elevate.bat" :Run
rem    if errorlevel 1 goto :失败处理
rem
rem  三条硬性约定：
rem    1) 命令通过环境变量 IT_ELEV_CMD 传递，不要写成 call 的参数。call 在
rem       解析参数时会吃掉内部引号（实测 "Memory Compression" 会变成
rem       Compression""），环境变量则原样保留引号与 & 符号。
rem    2) 命令串里不能出现 ! 号。调用方处在延迟展开环境中，! 会被当作变量
rem       边界提前吃掉。
rem    3) 一条命令串里可以用 & 串联多条命令，它们会在同一次提权里全部执行。
rem       需要多个管理员动作时请合并，避免让用户连点几次 UAC。
rem
rem  兼容性：真正的提权动作交给 lib\elevate.vbs（WSH 从 XP 起系统自带）。
rem        XP / 2003 没有 UAC，"属于管理员组"就等于拥有完整权限，
rem        因此这两个系统上 :Check 走 net localgroup 判断，不会去调 UAC。
rem
rem  测试开关：
rem    IT_ELEVATE_DRYRUN=1      只回显将要执行的命令，不执行、不弹 UAC
rem    IT_ELEVATE_FAKE_ADMIN=1  假装已是管理员，用于验证原地执行分支
rem ================================================================

if /i "%~1"==":Check" goto :Check
if /i "%~1"==":Run"   goto :Run
exit /b 0

rem ------------------------------------------------------------ 权限检测
:Check
if not defined IT_NT5 call "%~dp0os.bat" :Init

set "IT_ADMIN=0"
set "IT_ADMIN_TAG=普通"
if "%IT_ELEVATE_FAKE_ADMIN%"=="1" goto :CheckAdmin

if "%IT_NT5%"=="1" goto :CheckNT5

rem Vista 及以上：fltmc 只有管理员才能枚举文件系统过滤驱动，成功即已提权
fltmc >nul 2>&1 && set "IT_ADMIN=1"
if "%IT_ADMIN%"=="1" goto :CheckAdmin

rem 少数精简系统删掉了 fltmc 或禁用了 Server 服务，用 net session 再试一次
net session >nul 2>&1 && set "IT_ADMIN=1"
if "%IT_ADMIN%"=="1" goto :CheckAdmin
exit /b 1

:CheckNT5
rem XP / 2003 没有 UAC：只要账户在管理员组里，执行任何命令都不会被拦，
rem 没有"未提权"这种状态，直接判定为管理员
net localgroup administrators 2>nul | findstr /i /x /c:"%USERNAME%" >nul 2>&1 && set "IT_ADMIN=1"
if "%IT_ADMIN%"=="1" goto :CheckAdmin
exit /b 1

:CheckAdmin
set "IT_ADMIN=1"
set "IT_ADMIN_TAG=管理员"
exit /b 0

rem ------------------------------------------------------------ 提权执行
:Run
if not defined IT_NT5 call "%~dp0os.bat" :Init
rem 允许用第二个参数临时给命令，但推荐用 IT_ELEV_CMD
if not "%~2"=="" set "IT_ELEV_CMD=%~2"
if not defined IT_ELEV_CMD goto :RunNoCmd

rem 调用方可能没有初始化配色（例如被外部脚本直接调用），补默认值
if not defined C_DESC set "C_DESC="
if not defined C_ERR  set "C_ERR="
if not defined C_RST  set "C_RST="

rem 输出文件放在公共目录：若用户用另一个管理员账户完成提权，%TEMP% 会指向
rem 那个账户的配置目录，原窗口读不到；C:\Users\Public 对两者都可写。
set "IT_ELEV_DIR=%PUBLIC%\ITToolBox"
if not exist "%IT_ELEV_DIR%" md "%IT_ELEV_DIR%" >nul 2>&1
if not exist "%IT_ELEV_DIR%" set "IT_ELEV_DIR=%TEMP%"
set "IT_ELEV_OUT=%IT_ELEV_DIR%\elev_out.txt"
if exist "%IT_ELEV_OUT%" del /f /q "%IT_ELEV_OUT%" >nul 2>&1
if exist "%IT_ELEV_OUT%.done" del /f /q "%IT_ELEV_OUT%.done" >nul 2>&1

rem 权限未知时先查一次，避免明明是管理员还弹提示
if not defined IT_ADMIN call "%~dp0elevate.bat" :Check
rem 测试钩子：与内核里的 FAKE_ADMIN 对齐，否则批处理先说"正在申请提权"，
rem 而内核其实原地执行，两条路径的说法自相矛盾
if "%IT_ELEVATE_FAKE_ADMIN%"=="1" set "IT_ADMIN=1"

rem 普通权限时先讲清楚将要发生什么，UAC 窗口才有上下文
if "%IT_ADMIN%"=="1" goto :RunExec
echo.
echo   %C_DESC%该操作需要管理员权限，正在申请提权，请在弹出的系统窗口中选择"是"。%C_RST%

:RunExec
if not exist "%SystemRoot%\System32\cscript.exe" goto :RunNoWsh

if "%IT_ELEVATE_DRYRUN%"=="1" set "IT_ELEV_DRYRUN=1"
cscript //nologo //B "%~dp0elevate.vbs"
set "IT_ELEV_RC=%errorlevel%"
set "IT_ELEV_DRYRUN="

rem 回显输出：临时批处理里已 chcp 936，文件本身就是 GBK，直接 type 即可
if exist "%IT_ELEV_OUT%" type "%IT_ELEV_OUT%"

rem 用完即清，避免下个动作漏赋值时误执行上一条命令
set "IT_ELEV_CMD="
if "%IT_ELEV_RC%"=="0" goto :RunOk

echo.
if "%IT_ELEV_RC%"=="1223" echo   %C_DESC%已取消提权，操作未执行。%C_RST% & exit /b 1223
echo   %C_ERR%命令执行失败（错误码 %IT_ELEV_RC%）。%C_RST%
echo   %C_DESC%若系统窗口里已选"是"，可能是命令本身报错，请看上方输出。%C_RST%
exit /b %IT_ELEV_RC%

:RunOk
exit /b 0

:RunNoWsh
echo.
echo   %C_ERR%提权器：系统缺少 cscript.exe（Windows Script Host），无法申请提权。%C_RST%
echo   %C_DESC%请右键本程序，选择"以管理员身份运行"后重试。%C_RST%
set "IT_ELEV_CMD="
exit /b 9009

:RunNoCmd
echo.
echo   %C_ERR%提权器：没有收到要执行的命令（IT_ELEV_CMD 为空）。%C_RST%
exit /b 9009

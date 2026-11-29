@echo off
rem ================================================================
rem  power.bat - 电源能力查询与睡眠/休眠执行
rem
rem  接口：
rem    call power.bat :Status       打印电源能力摘要
rem    call power.bat :Sleep        进入睡眠（唤醒后继续）
rem    call power.bat :Hibernate    进入休眠
rem
rem  兼容性（XP 到 11）：
rem    1) 电源能力：powercfg /a 是 Vista 才有的参数，XP 上不存在，
rem       这里在 XP 上改为直接列出电源方案，并说明限制。
rem    2) 关机 / 重启 / 注销：XP 的 shutdown 只认连字符参数（-s / -r / -l），
rem       新版认斜杠参数（/s /r /l），由 modules\power.bat 按版本分支调用。
rem    3) 休眠：Vista 起用 shutdown /h；XP 没有这个参数，走 powrprof 的
rem       SetSuspendState。
rem    4) 睡眠：只能用 rundll32 调 powrprof 的 SetSuspendState。
rem       这是纯命令行下唯一的办法，但有个已知副作用：在启用了休眠的机器上
rem       可能进入休眠而不是睡眠。原先用 PowerShell P/Invoke 可以精确传参，
rem       但那会牺牲 XP 兼容性，权衡后保留命令行方案并在界面上写明限制。
rem ================================================================

if /i "%~1"==":Status"    goto :Status
if /i "%~1"==":Sleep"     goto :Sleep
if /i "%~1"==":Hibernate" goto :Hibernate
exit /b 0

rem ================================================================
rem  电源能力摘要
rem ================================================================
:Status
if not defined IT_NT5 call "%~dp0os.bat" :Init
call :Firmware

echo.
echo   固件类型        %IT_FW%
if /i "%IT_FW%"=="UEFI" (
    echo                   支持重启到 BIOS 设置
) else (
    echo                   不支持重启到 BIOS，开机时请按 Del / F2 等热键
)
echo.

if "%IT_NT5%"=="1" goto :StatusXP

rem Vista 及以上：直接看系统自己怎么说，比猜测可靠
echo   %C_DESC%系统报告的睡眠状态：%C_RST%
echo.
powercfg /a
echo.
echo   %C_DESC%"待机"显示为可用才能睡眠；显示为不可用说明固件没提供 S3，%C_RST%
echo   %C_DESC%此时睡眠不会生效。笔记本多可用，台式机常见被固件关闭。%C_RST%
goto :StatusEnd

:StatusXP
echo   %C_DESC%Windows %IT_OS_NAME% 的 powercfg 没有 /a 参数，无法查询睡眠能力。%C_RST%
echo   %C_DESC%可打开"控制面板 - 电源选项 - 高级"查看本机支持的待机与休眠。%C_RST%
echo.
echo   %C_DESC%当前电源方案：%C_RST%
powercfg /query 2>nul | findstr /i /c:"电源方案" /c:"Power Scheme" /c:"GUID"
goto :StatusEnd

:StatusEnd
echo.
exit /b 0

rem ================================================================
rem  进入睡眠
rem  返回值：0 = 已从睡眠恢复；1 = 本机不支持待机，未执行
rem ================================================================
:Sleep
if not defined IT_NT5 call "%~dp0os.bat" :Init

if "%IT_NT5%"=="1" goto :SleepDo
call :SleepAvail
if errorlevel 1 exit /b 1

:SleepDo
echo.
echo   %C_DESC%正在进入睡眠，按电源键或键盘即可唤醒...%C_RST%
ping -n 2 127.0.0.1 >nul 2>&1
rundll32.exe powrprof.dll,SetSuspendState 0,1,0
exit /b 0

rem ================================================================
rem  进入休眠
rem  返回值：0 = 已下发；1 = 失败（通常是没启用休眠）
rem ================================================================
:Hibernate
if not defined IT_NT5 call "%~dp0os.bat" :Init

if "%IT_NT5%"=="1" goto :HibXP
shutdown /h >nul 2>&1
if errorlevel 1 exit /b 1
exit /b 0

:HibXP
rem XP 没有 shutdown /h，只能借 powrprof。rundll32 的参数传递不可靠，
rem 但这一分支的目标状态就是休眠，与它实际表现一致，因此可以接受。
echo.
echo   %C_DESC%正在进入休眠...%C_RST%
ping -n 2 127.0.0.1 >nul 2>&1
rundll32.exe powrprof.dll,SetSuspendState 1,1,0
exit /b 0

rem ================================================================
rem  子过程：判断本机是否真的支持待机
rem  不能直接搜"待机"两个字：powercfg /a 的"不可用"列表里同样有
rem  "待机 (S1)"这类行，会把它误判成可用。
rem  这里逐行扫描，只在"可用"段落内查找，找到才算支持。
rem  返回：0 = 支持，1 = 不支持
rem ================================================================
:SleepAvail
if not defined IT_NT5 call "%~dp0os.bat" :Init
if "%IT_NT5%"=="1" exit /b 0

set "_IN=0"
set "_OK=1"
for /f "usebackq delims=" %%l in (`powercfg /a 2^>nul`) do call :ScanLine "%%l"
exit /b %_OK%

rem 逐行判定：先识别段落边界，再在可用段落里找待机
:ScanLine
set "_L=%~1"
echo %_L% | findstr /i /c:"以下睡眠状态" /c:"sleep states are" >nul
if not errorlevel 1 set "_IN=0"
echo %_L% | findstr /i /c:"此系统上有以下睡眠状态" /c:"following sleep states are available" >nul
if not errorlevel 1 set "_IN=1"
if "%_IN%"=="1" echo %_L% | findstr /i /c:"待机" /c:"Standby" >nul
if not errorlevel 1 set "_OK=0"
exit /b 0

rem ================================================================
rem  子过程：判断固件类型
rem  firmware_type 是 Win8 起才有的只读环境变量，老系统上取不到，
rem  此时显示"未知"而不是瞎猜，避免误导用户去按错的热键
rem ================================================================
:Firmware
if not defined IT_FW set "IT_FW=%firmware_type%"
if not defined IT_FW set "IT_FW=未知（本系统不提供该信息）"
exit /b 0

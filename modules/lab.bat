@echo off
rem ================================================================
rem  modules\lab.bat - 机房维护板块
rem  面向教师机 / 机房管理员
rem  写操作统一流程：先列出将要改变的内容 -> 二次确认 -> 提权执行 -> 复查结果
rem  权限：本模块不自己判断权限。凡是需要管理员的动作，执行前调用
rem        lib\elevate.bat :Run，由提权器决定原地执行还是 UAC 提权。
rem        因此普通权限下打开本模块、浏览进程、查看防火墙状态都不受影响，
rem        只有真正动手时才弹一次提权确认。
rem
rem  防火墙的两套命令模型：
rem    Vista 及以上 —— netsh advfirewall，支持按规则名增删，可以只放行不关墙
rem    XP / 2003    —— netsh firewall，只有总开关与程序/端口例外，没有规则名
rem                    的概念，因此"一键放行"在 XP 上退化为"临时关闭防火墙"，
rem                    界面会明确说明这一点，不会假装成功
rem
rem  模块契约见 modules\system.bat 头部说明
rem ================================================================

set "IT_MENU_TITLE=机房维护"
set "IT_MENU_HINT=教学管理软件、进程与防火墙的集中处理"

set "IT_MENU_COUNT=7"

set "IT_MENU_1_NAME=结束机房管理软件"
set "IT_MENU_1_DESC=扫描极域、红蜘蛛等教学软件并批量结束"
set "IT_MENU_2_NAME=结束指定进程"
set "IT_MENU_2_DESC=按序号 / 进程名 / PID 结束，适合处理卡死的程序"
set "IT_MENU_3_NAME=一键放行防火墙"
set "IT_MENU_3_DESC=添加入站与出站放行规则，防火墙保持开启"
set "IT_MENU_4_NAME=查看防火墙状态"
set "IT_MENU_4_DESC=各档配置开关状态与放行规则"
set "IT_MENU_5_NAME=临时关闭防火墙"
set "IT_MENU_5_DESC=关闭全部档位，排障结束后请及时恢复"
set "IT_MENU_6_NAME=恢复防火墙默认"
set "IT_MENU_6_DESC=删除放行规则并重新开启防火墙"
set "IT_MENU_7_NAME=返回主菜单"
set "IT_MENU_7_DESC="

if not defined IT_NT5 call "%IT_LIB%\os.bat" :Init

:Main
call "%IT_LIB%\menu.bat" :Run
if /i "%IT_MENU_RESULT%"=="BACK" goto :EOF
set "S=%IT_MENU_SEL%"
if "%S%"=="7" goto :EOF
goto :ACT_%S%

rem ================================================================
rem  1. 结束机房管理软件
rem     扫描 -> 列出 -> 确认 -> 一次提权批量结束 -> 复查
rem     所有 PID 合成一条 taskkill，只弹一次 UAC
rem ================================================================
:ACT_1
call "%IT_LIB%\ui.bat" :Header 机房维护 / 结束机房管理软件
echo.
echo   %C_DESC%正在扫描运行中的教学管理类进程...%C_RST%

set "SCAN=%TEMP%\itb_classroom_scan.txt"
call "%IT_LIB%\lab.bat" :Scan "%IT_DATA%\classroom-apps.txt" "%SCAN%"
if errorlevel 1 goto :ACT_1_NoTasklist

set "CN=0"
if exist "%SCAN%" for /f "usebackq tokens=1,2 delims=|" %%a in ("%SCAN%") do (
    set /a CN+=1
    set "P_!CN!=%%a"
    set "N_!CN!=%%b"
)

if "!CN!"=="0" goto :ACT_1_None
echo.
echo   %C_NAME%发现 !CN! 个可能的机房管理软件进程：%C_RST%
echo.
for /l %%i in (1,1,!CN!) do echo   %%i   !N_%%i!   PID !P_%%i!
echo.
echo   %C_DESC%结果来自 data\classroom-apps.txt 的进程名匹配，可能有遗漏。%C_RST%
echo.
set "OK="
set /p "OK=  输入 Y 结束以上全部进程，直接回车取消: "
if /i not "!OK!"=="Y" goto :ACT_1_Cancel

rem 组装一条命令：taskkill /F /PID a /PID b ...，交给提权器一次性执行
set "IT_ELEV_CMD=taskkill /F"
for /l %%i in (1,1,!CN!) do set "IT_ELEV_CMD=!IT_ELEV_CMD! /PID !P_%%i!"
call "%IT_LIB%\elevate.bat" :Run
if errorlevel 1 goto :ACT_1_Abort

rem 复查：重新扫描一次，看是否还有残留
call "%IT_LIB%\lab.bat" :Scan "%IT_DATA%\classroom-apps.txt" "%SCAN%"
set "REM=0"
if exist "%SCAN%" for /f "usebackq tokens=1" %%a in ("%SCAN%") do set /a REM+=1
set /a KILLED=CN-REM

echo.
if "!REM!"=="0" goto :ACT_1_AllKilled
echo   %C_WARN%仍有 !REM! 个进程在运行（本轮结束 !KILLED! 个）。%C_RST%
echo   %C_DESC%这类软件通常由守护服务拉起，几秒内会自行重建。%C_RST%
echo   %C_DESC%需要彻底停用，请在服务管理器中停用对应服务。%C_RST%
goto :ACT_1_End

:ACT_1_AllKilled
echo   %C_OK%已结束全部 !CN! 个进程，复查无残留。%C_RST%

:ACT_1_End
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_1_Abort
echo.
echo   %C_WARN%操作未完成，进程仍在运行。%C_RST%
echo   %C_DESC%可能原因：提权申请被取消，或该进程受系统保护。%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_1_None
echo.
echo   %C_OK%未发现运行中的机房管理软件进程。%C_RST%
echo.
echo   %C_DESC%若机器上确实在运行但未被识别，可把进程名追加到：%C_RST%
echo   %C_DESC%%IT_DATA%\classroom-apps.txt%C_RST%
echo   %C_DESC%格式：进程名^|说明，例如 StudentMain.exe^|极域学生端%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_1_Cancel
echo.
echo   %C_DESC%已取消，未结束任何进程。%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_1_NoTasklist
echo.
echo   %C_WARN%本系统没有可用的 tasklist 命令，无法列举进程。%C_RST%
echo   %C_DESC%XP 家庭版不带该命令，可改用任务管理器手动结束。%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

rem ================================================================
rem  2. 结束指定进程
rem     输入序号（1-20）/ 进程名 / PID，三者自动判别
rem     列表读取不需要权限，只有最后的 taskkill 需要
rem ================================================================
:ACT_2
call "%IT_LIB%\ui.bat" :Header 机房维护 / 结束指定进程
echo.
echo   %C_DESC%当前进程（前 20 个）：%C_RST%
echo.

set "PLIST=%TEMP%\itb_plist.txt"
call "%IT_LIB%\lab.bat" :List "%PLIST%"
if errorlevel 1 goto :ACT_2_NoTasklist

set "PN=0"
if exist "%PLIST%" for /f "usebackq tokens=1,2,3 delims=|" %%a in ("%PLIST%") do (
    set /a PN+=1
    set "PN_%%a=%%b"
    set "PP_%%a=%%c"
    echo   %%a   %%b   PID %%c
)

echo.
echo   %C_DESC%输入 1-!PN! 选中列表中的进程，或直接输入进程名 / PID。%C_RST%
echo.
set "PSEL="
set /p "PSEL=  目标（直接回车返回）: "
if not defined PSEL goto :Main

set "PTMP=!PSEL!"
set "PMODE=name"
set "PDIG=1"
for /f "delims=0123456789" %%x in ("!PTMP!") do set "PDIG=0"
if "!PDIG!"=="1" set "PMODE=pid"
if "!PDIG!"=="1" if !PTMP! geq 1 if !PTMP! leq !PN! set "PMODE=idx"

if "!PMODE!"=="idx" goto :ACT_2_R_Idx
if "!PMODE!"=="pid" goto :ACT_2_R_Pid
set "PNAME=!PSEL!"
set "PDESC=进程名 !PNAME!"
goto :ACT_2_Ask

:ACT_2_R_Idx
for %%k in (!PTMP!) do set "PNAME=!PN_%%k!"
for %%k in (!PTMP!) do set "PPID=!PP_%%k!"
set "PDESC=!PNAME!   PID !PPID!"
set "PNAME=!PPID!"
goto :ACT_2_Ask

:ACT_2_R_Pid
set "PNAME=!PTMP!"
set "PDESC=PID !PTMP!"
goto :ACT_2_Ask

:ACT_2_Ask
echo.
echo   即将结束：!PDESC!
set "OK="
set /p "OK=  输入 Y 确认: "
if /i not "!OK!"=="Y" goto :ACT_2_Cancel
echo.

if /i "!PMODE!"=="name" goto :ACT_2_CmdName
set "IT_ELEV_CMD=taskkill /F /PID !PNAME!"
goto :ACT_2_Run

:ACT_2_CmdName
rem 不能写成 set "X=taskkill /F /IM "!PNAME!""：内外两层引号会互相截断，
rem 实测会变成 taskkill /F /IM Compression"。去掉外层引号即可。
set IT_ELEV_CMD=taskkill /F /IM "!PNAME!"

:ACT_2_Run
call "%IT_LIB%\elevate.bat" :Run
if errorlevel 1 goto :ACT_2_Fail
echo.
echo   %C_OK%已结束：!PDESC!%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_2_Fail
echo.
echo   %C_WARN%未能结束：!PDESC!%C_RST%
echo   %C_DESC%可能原因：提权申请被取消、名称拼写不符、进程已退出，%C_RST%
echo   %C_DESC%或该进程受系统保护。系统关键进程无法结束属于正常现象。%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_2_NoTasklist
echo.
echo   %C_WARN%本系统没有可用的 tasklist 命令，无法列举进程。%C_RST%
echo   %C_DESC%仍可直接输入进程名或 PID 结束。%C_RST%
echo.
set "PNAME="
set /p "PNAME=  进程名或 PID（直接回车返回）: "
if not defined PNAME goto :Main
set "PMODE=name"
set "PDIG=1"
for /f "delims=0123456789" %%x in ("!PNAME!") do set "PDIG=0"
if "!PDIG!"=="1" set "PMODE=pid"
set "PDESC=!PNAME!"
goto :ACT_2_Ask

:ACT_2_Cancel
echo.
echo   %C_DESC%已取消。%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

rem ================================================================
rem  防火墙命令包装
rem  用法：call :FWShow advfirewall show allprofiles state
rem        call :FWShow firewall show state
rem  netsh 的输出在 936 代码页下就是 GBK，重定向后直接 type 即可，
rem  不再需要额外的转码步骤
rem ================================================================
:FWShow
set "FWF=%TEMP%\itb_fw.txt"
if exist "%FWF%" del /f /q "%FWF%" >nul 2>&1
netsh %* > "%FWF%" 2>&1
if exist "%FWF%" type "%FWF%"
exit /b 0

rem 检查指定放行规则是否存在：存在返回 0，不存在返回 1
rem 只匹配规则名中的 ASCII 部分，不依赖系统语言
rem 用法：call :FWCheck In
:FWCheck
set "FWF=%TEMP%\itb_fwcheck.txt"
if exist "%FWF%" del /f /q "%FWF%" >nul 2>&1
netsh advfirewall firewall show rule name="ITToolBox-AllowAll-%~1" > "%FWF%" 2>&1
findstr /c:"ITToolBox-AllowAll-%~1" "%FWF%" >nul 2>&1
exit /b %errorlevel%

rem ================================================================
rem  3. 一键放行防火墙（保留防护，只加放行规则）
rem     四条 netsh 合成一条提权命令，只弹一次 UAC
rem ================================================================
:ACT_3
call "%IT_LIB%\ui.bat" :Header 机房维护 / 一键放行防火墙
echo.
if "%IT_NT5%"=="1" goto :ACT_3_XP

echo   将添加两条 Windows 防火墙规则，允许全部入站与出站连接：
echo.
echo     %C_NAME%ITToolBox-AllowAll-In%C_RST%     入站放行
echo     %C_NAME%ITToolBox-AllowAll-Out%C_RST%    出站放行
echo.
echo   %C_DESC%防火墙本身保持开启，只是不再拦截连接。规则名带 ITToolBox 前缀，%C_RST%
echo   %C_DESC%随时可用"恢复防火墙默认"一键撤销。%C_RST%
echo.
set "OK="
set /p "OK=  输入 Y 执行，直接回车取消: "
if /i not "!OK!"=="Y" goto :Main

set "IT_ELEV_CMD=netsh advfirewall firewall delete rule name=ITToolBox-AllowAll-In & netsh advfirewall firewall add rule name=ITToolBox-AllowAll-In dir=in action=allow protocol=any profile=any & netsh advfirewall firewall delete rule name=ITToolBox-AllowAll-Out & netsh advfirewall firewall add rule name=ITToolBox-AllowAll-Out dir=out action=allow protocol=any profile=any"
call "%IT_LIB%\elevate.bat" :Run
if errorlevel 1 goto :ACT_3_Fail

call :FWCheck In
set "INOK=%errorlevel%"
call :FWCheck Out
set "OUTOK=%errorlevel%"

echo.
if "%INOK%%OUTOK%"=="00" goto :ACT_3_OK
echo   %C_WARN%规则未全部生效，请查看上方命令输出，或确认是否取消了提权。%C_RST%
goto :ACT_3_Show

:ACT_3_OK
echo   %C_OK%两条放行规则均已生效。%C_RST%

:ACT_3_Show
echo.
echo   %C_DESC%当前各配置档位状态：%C_RST%
call :FWShow advfirewall show allprofiles state
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_3_XP
echo   %C_WARN%当前系统为 Windows %IT_OS_NAME%，防火墙没有"规则"这个概念。%C_RST%
echo   %C_DESC%XP 与 2003 的防火墙只有总开关和程序/端口例外，无法只放行不关墙。%C_RST%
echo   %C_DESC%如果确实需要放行内网连接，只能临时关闭防火墙。%C_RST%
echo.
set "OK="
set /p "OK=  改为临时关闭防火墙？输入 Y 执行，直接回车取消: "
if /i not "!OK!"=="Y" goto :Main
goto :ACT_5_Do

:ACT_3_Fail
echo.
echo   %C_WARN%放行未执行，防火墙规则未改动。%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

rem ================================================================
rem  4. 查看防火墙状态（只读，不需要管理员权限）
rem ================================================================
:ACT_4
call "%IT_LIB%\ui.bat" :Header 机房维护 / 查看防火墙状态
echo.
if "%IT_NT5%"=="1" goto :ACT_4_XP

echo   %C_NAME%各配置档位状态%C_RST%
call :FWShow advfirewall show allprofiles state
echo.
echo   %C_NAME%本工具添加的放行规则%C_RST%
call :FWShow advfirewall firewall show rule name="ITToolBox-AllowAll-In"
call :FWShow advfirewall firewall show rule name="ITToolBox-AllowAll-Out"
echo.
echo   %C_DESC%若提示"没有与指定标准相匹配的规则"，说明尚未放行。%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_4_XP
echo   %C_NAME%防火墙状态%C_RST%
call :FWShow firewall show state
echo.
echo   %C_DESC%XP 与 2003 没有放行规则的概念，这里只显示总开关状态。%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

rem ================================================================
rem  5. 临时关闭防火墙
rem ================================================================
:ACT_5
call "%IT_LIB%\ui.bat" :Header 机房维护 / 临时关闭防火墙
echo.
echo   %C_WARN%关闭后本机不再拦截任何入站连接，仅在排障时短暂使用。%C_RST%
echo   %C_DESC%排障结束后请用"恢复防火墙默认"重新开启。%C_RST%
echo.
set "OK="
set /p "OK=  输入 Y 关闭防火墙，直接回车取消: "
if /i not "!OK!"=="Y" goto :Main

:ACT_5_Do
set "IT_ELEV_CMD=netsh advfirewall set allprofiles state off"
if "%IT_NT5%"=="1" set "IT_ELEV_CMD=netsh firewall set opmode mode=disable"
call "%IT_LIB%\elevate.bat" :Run
if errorlevel 1 goto :ACT_5_Fail

echo.
echo   %C_OK%已下发改动，当前状态：%C_RST%
if "%IT_NT5%"=="1" (
    call :FWShow firewall show state
) else (
    call :FWShow advfirewall show allprofiles state
)
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_5_Fail
echo.
echo   %C_WARN%关闭未执行，防火墙配置未改动。%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

rem ================================================================
rem  6. 恢复防火墙默认
rem ================================================================
:ACT_6
call "%IT_LIB%\ui.bat" :Header 机房维护 / 恢复防火墙默认
echo.
if "%IT_NT5%"=="1" goto :ACT_6_XP

echo   将执行两步：
echo     1. 删除本工具添加的两条放行规则
echo     2. 重新开启全部防火墙配置
echo.
set "OK="
set /p "OK=  输入 Y 执行，直接回车取消: "
if /i not "!OK!"=="Y" goto :Main

set "IT_ELEV_CMD=netsh advfirewall firewall delete rule name=ITToolBox-AllowAll-In & netsh advfirewall firewall delete rule name=ITToolBox-AllowAll-Out & netsh advfirewall set allprofiles state on"
call "%IT_LIB%\elevate.bat" :Run
if errorlevel 1 goto :ACT_6_Fail

call :FWCheck In
set "INOK=%errorlevel%"
call :FWCheck Out
set "OUTOK=%errorlevel%"

echo.
if "%INOK%%OUTOK%"=="11" goto :ACT_6_OK
echo   %C_WARN%规则可能未完全清理，请查看下方状态确认。%C_RST%
goto :ACT_6_Show

:ACT_6_OK
echo   %C_OK%放行规则已清理。%C_RST%

:ACT_6_Show
echo.
echo   %C_DESC%当前各配置档位状态：%C_RST%
call :FWShow advfirewall show allprofiles state
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_6_XP
echo   将重新开启 Windows 防火墙总开关。
echo.
set "OK="
set /p "OK=  输入 Y 执行，直接回车取消: "
if /i not "!OK!"=="Y" goto :Main

set "IT_ELEV_CMD=netsh firewall set opmode mode=enable"
call "%IT_LIB%\elevate.bat" :Run
if errorlevel 1 goto :ACT_6_Fail

echo.
echo   %C_OK%已重新开启防火墙。%C_RST%
call :FWShow firewall show state
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_6_Fail
echo.
echo   %C_WARN%恢复未执行，防火墙配置未改动。%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

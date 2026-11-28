@echo off
rem ================================================================
rem  modules\lab.bat - 机房维护板块
rem  面向教师机 / 机房管理员
rem  写操作统一流程：先列出将要改变的内容 -> 二次确认 -> 执行 -> 报告结果
rem  所有写操作需要管理员权限，受限模式下直接拒绝并提示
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
set "IT_MENU_4_DESC=三档配置开关状态与放行规则"
set "IT_MENU_5_NAME=临时关闭防火墙"
set "IT_MENU_5_DESC=关闭全部三档配置，排障结束后请及时恢复"
set "IT_MENU_6_NAME=恢复防火墙默认"
set "IT_MENU_6_DESC=删除放行规则并重新开启防火墙"
set "IT_MENU_7_NAME=返回主菜单"
set "IT_MENU_7_DESC="

:Main
call "%IT_LIB%\menu.bat" :Run
if /i "%IT_MENU_RESULT%"=="BACK" goto :EOF
set "S=%IT_MENU_SEL%"
if "%S%"=="7" goto :EOF
goto :ACT_%S%

:NeedAdmin
echo.
echo   %C_ERR%该操作需要管理员权限，当前为受限模式。%C_RST%
echo   %C_DESC%请右键选择"以管理员身份运行"，或在启动弹窗中选"是"。%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

rem ================================================================
rem  1. 结束机房管理软件
rem     扫描 -> 列出 -> 确认 -> 逐个 taskkill -> 复查
rem ================================================================
:ACT_1
if "%IT_ADMIN%"=="0" goto :NeedAdmin
call "%IT_LIB%\ui.bat" :Header 机房维护 / 结束机房管理软件
echo.
echo   %C_DESC%正在扫描运行中的教学管理类进程...%C_RST%

set "SCAN=%TEMP%\itb_classroom_scan.txt"
if exist "%SCAN%" del /f /q "%SCAN%" >nul 2>&1
powershell -NoProfile -ExecutionPolicy Bypass -File "%IT_LIB%\lab.ps1" -Action scan -ListFile "%IT_DATA%\classroom-apps.txt" > "%SCAN%" 2>nul

set "CN=0"
if exist "%SCAN%" for /f "usebackq tokens=1,2,3 delims=|" %%a in ("%SCAN%") do (
    set /a CN+=1
    set "P_!CN!=%%a"
    set "M_!CN!=%%b"
    set "D_!CN!=%%c"
)

if "!CN!"=="0" goto :ACT_1_None
echo.
echo   %C_NAME%发现 !CN! 个可能的机房管理软件进程：%C_RST%
echo.
for /l %%i in (1,1,!CN!) do (
    echo   %%i   PID !P_%%i!   !M_%%i!   !D_%%i!
)
echo.
echo   %C_DESC%结果来自进程名清单与文件描述关键词匹配，可能存在误判。%C_RST%
echo.
set "OK="
set /p "OK=  输入 Y 结束以上全部进程，直接回车取消: "
if /i not "!OK!"=="Y" goto :ACT_1_Cancel

echo.
set "KOK=0"
set "KNG=0"
for /l %%i in (1,1,!CN!) do (
    taskkill /F /PID !P_%%i! >nul 2>&1
    if errorlevel 1 (
        set /a KNG+=1
    ) else (
        set /a KOK+=1
    )
)
echo   %C_OK%已结束 !KOK! 个进程%C_RST%
if not "!KNG!"=="0" echo   %C_ERR%有 !KNG! 个进程未能结束，可能受系统保护或已自行退出%C_RST%

rem 复查：重新扫描一次，看是否还有残留
powershell -NoProfile -ExecutionPolicy Bypass -File "%IT_LIB%\lab.ps1" -Action scan -ListFile "%IT_DATA%\classroom-apps.txt" > "%SCAN%" 2>nul
set "REM=0"
if exist "%SCAN%" for /f "usebackq tokens=1" %%a in ("%SCAN%") do set /a REM+=1
echo.
if "!REM!"=="0" (
    echo   %C_OK%复查通过：已无匹配进程。%C_RST%
) else (
    echo   %C_WARN%复查发现仍有 !REM! 个进程在运行。%C_RST%
    echo   %C_DESC%这类软件通常由守护服务拉起，几秒内会自行重建。%C_RST%
    echo   %C_DESC%需要彻底停用，请在服务管理器中停用对应服务。%C_RST%
)
echo.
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

rem ================================================================
rem  2. 结束指定进程
rem     输入序号（1-20）/ 进程名 / PID，三者自动判别
rem ================================================================
:ACT_2
if "%IT_ADMIN%"=="0" goto :NeedAdmin
call "%IT_LIB%\ui.bat" :Header 机房维护 / 结束指定进程
echo.
echo   %C_DESC%按内存占用排序的前 20 个进程：%C_RST%
echo.

set "PLIST=%TEMP%\itb_plist.txt"
if exist "%PLIST%" del /f /q "%PLIST%" >nul 2>&1
powershell -NoProfile -ExecutionPolicy Bypass -File "%IT_LIB%\lab.ps1" -Action list -Top 20 > "%PLIST%" 2>nul

set "PN=0"
if exist "%PLIST%" for /f "usebackq tokens=1,2,3 delims=|" %%a in ("%PLIST%") do (
    set /a PN+=1
    set "PN_!PN!=%%b"
    set "PP_!PN!=%%a"
    echo   !PN!   %%b   %%c MB   PID %%a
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
set "PHOW=/IM"
set "PDESC=进程名 !PNAME!"
goto :ACT_2_Ask

:ACT_2_R_Idx
for %%k in (!PTMP!) do set "PNAME=!PN_%%k!"
for %%k in (!PTMP!) do set "PPID=!PP_%%k!"
set "PHOW=/PID"
set "PDESC=!PNAME!   PID !PPID!"
set "PNAME=!PPID!"
goto :ACT_2_Ask

:ACT_2_R_Pid
set "PHOW=/PID"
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
taskkill /F !PHOW! "!PNAME!" >nul 2>&1
if errorlevel 1 goto :ACT_2_Fail
echo   %C_OK%已结束：!PDESC!%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_2_Fail
echo   %C_ERR%未能结束：!PDESC!%C_RST%
echo   %C_DESC%常见原因：名称拼写不符、进程已退出、或该进程受系统保护。%C_RST%
echo   %C_DESC%系统关键进程无法结束属于正常现象，请勿强行处理。%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_2_Cancel
echo.
echo   %C_DESC%已取消。%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

rem ================================================================
rem  防火墙命令包装：netsh 重定向时输出 UTF-8，需转码后回显
rem  用法：call :FWShow show allprofiles state
rem ================================================================
:FWShow
set "FWF=%TEMP%\itb_fw.txt"
if exist "%FWF%" del /f /q "%FWF%" >nul 2>&1
netsh advfirewall %* > "%FWF%" 2>&1
if exist "%FWF%" powershell -NoProfile -ExecutionPolicy Bypass -File "%IT_LIB%\show.ps1" -File "%FWF%"
exit /b 0

rem ================================================================
rem  3. 一键放行防火墙（保留防护，只加放行规则）
rem ================================================================
:ACT_3
if "%IT_ADMIN%"=="0" goto :NeedAdmin
call "%IT_LIB%\ui.bat" :Header 机房维护 / 一键放行防火墙
echo.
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

echo.
netsh advfirewall firewall delete rule name="ITToolBox-AllowAll-In" >nul 2>&1
netsh advfirewall firewall add rule name="ITToolBox-AllowAll-In" dir=in action=allow protocol=any profile=any >nul 2>&1
if errorlevel 1 (echo   %C_ERR%入站规则添加失败%C_RST%) else (echo   %C_OK%入站规则已添加%C_RST%)

netsh advfirewall firewall delete rule name="ITToolBox-AllowAll-Out" >nul 2>&1
netsh advfirewall firewall add rule name="ITToolBox-AllowAll-Out" dir=out action=allow protocol=any profile=any >nul 2>&1
if errorlevel 1 (echo   %C_ERR%出站规则添加失败%C_RST%) else (echo   %C_OK%出站规则已添加%C_RST%)

echo.
echo   %C_DESC%当前三档配置状态：%C_RST%
call :FWShow show allprofiles state
call "%IT_LIB%\core.bat" :Wait
goto :Main

rem ================================================================
rem  4. 查看防火墙状态（只读，不需要管理员权限）
rem ================================================================
:ACT_4
call "%IT_LIB%\ui.bat" :Header 机房维护 / 查看防火墙状态
echo.
echo   %C_NAME%三档配置状态%C_RST%
call :FWShow show allprofiles state
echo.
echo   %C_NAME%本工具添加的放行规则%C_RST%
call :FWShow firewall show rule name="ITToolBox-AllowAll-In"
call :FWShow firewall show rule name="ITToolBox-AllowAll-Out"
echo.
echo   %C_DESC%若提示"没有与指定标准相匹配的规则"，说明尚未放行。%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

rem ================================================================
rem  5. 临时关闭防火墙
rem ================================================================
:ACT_5
if "%IT_ADMIN%"=="0" goto :NeedAdmin
call "%IT_LIB%\ui.bat" :Header 机房维护 / 临时关闭防火墙
echo.
echo   %C_WARN%关闭后本机不再拦截任何入站连接，仅在排障时短暂使用。%C_RST%
echo   %C_DESC%排障结束后请用"恢复防火墙默认"重新开启。%C_RST%
echo.
set "OK="
set /p "OK=  输入 Y 关闭全部三档配置，直接回车取消: "
if /i not "!OK!"=="Y" goto :Main

echo.
netsh advfirewall set allprofiles state off >nul 2>&1
if errorlevel 1 (echo   %C_ERR%设置失败，请确认是否以管理员身份运行%C_RST%) else (echo   %C_OK%已关闭全部三档配置%C_RST%)
echo.
call :FWShow show allprofiles state
call "%IT_LIB%\core.bat" :Wait
goto :Main

rem ================================================================
rem  6. 恢复防火墙默认
rem ================================================================
:ACT_6
if "%IT_ADMIN%"=="0" goto :NeedAdmin
call "%IT_LIB%\ui.bat" :Header 机房维护 / 恢复防火墙默认
echo.
echo   将执行两步：
echo     1. 删除本工具添加的两条放行规则
echo     2. 重新开启全部三档防火墙配置
echo.
set "OK="
set /p "OK=  输入 Y 执行，直接回车取消: "
if /i not "!OK!"=="Y" goto :Main

echo.
netsh advfirewall firewall delete rule name="ITToolBox-AllowAll-In" >nul 2>&1
netsh advfirewall firewall delete rule name="ITToolBox-AllowAll-Out" >nul 2>&1
echo   %C_OK%放行规则已清理%C_RST%

netsh advfirewall set allprofiles state on >nul 2>&1
if errorlevel 1 (echo   %C_ERR%开启防火墙失败%C_RST%) else (echo   %C_OK%防火墙已开启%C_RST%)
echo.
call :FWShow show allprofiles state
call "%IT_LIB%\core.bat" :Wait
goto :Main

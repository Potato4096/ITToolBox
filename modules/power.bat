@echo off
rem ================================================================
rem  modules\power.bat - 电源管理板块
rem
rem  设计前提：这台机器可能正在上课，误触关机就是课堂事故。
rem  因此这里的规矩是"默认不做"——所有不可逆动作都用 choice 询问，
rem  超时默认取消，必须显式按 Y 才执行；锁定与查看能力这类无害动作才
rem  直接执行。关机、重启还额外留出 3 秒缓冲，可立刻用 shutdown /a 撤回。
rem
rem  权限：关机 / 重启 / 注销 / 锁定 / 睡眠都不需要管理员，一律原地执行，
rem        保证课堂上不会因为弹 UAC 卡住。只有"重启到 BIOS"必须管理员，
rem        以及"启用休眠"需要管理员，这两处才调用 lib\elevate.bat :Run。
rem
rem  版本差异（详见 lib\power.bat 头部）：
rem    XP / 2003   shutdown 只认 -s -r -l，没有 /h，也没有 /a
rem    Vista 及以上 shutdown 认 /s /r /l /h，powercfg 有 /a
rem    Win10 1703+  才有 shutdown /r /fw（重启到固件设置）
rem
rem  模块契约见 modules\system.bat 头部说明
rem ================================================================

set "IT_MENU_TITLE=电源管理"
set "IT_MENU_HINT=关机、重启、睡眠与固件设置；所有动作都可取消"

set "IT_MENU_COUNT=9"

set "IT_MENU_1_NAME=关机"
set "IT_MENU_1_DESC=关闭这台计算机，执行前需确认"
set "IT_MENU_2_NAME=重启"
set "IT_MENU_2_DESC=重新启动计算机，执行前需确认"
set "IT_MENU_3_NAME=睡眠"
set "IT_MENU_3_DESC=进入低功耗待机，按电源键或键盘唤醒"
set "IT_MENU_4_NAME=休眠"
set "IT_MENU_4_DESC=内存写入磁盘后断电，开机恢复当前桌面"
set "IT_MENU_5_NAME=重启到 BIOS"
set "IT_MENU_5_DESC=重启并进入 UEFI 固件设置，需 Win10 1703 以上"
set "IT_MENU_6_NAME=注销当前用户"
set "IT_MENU_6_DESC=退出登录回到登录界面，未保存的内容会丢失"
set "IT_MENU_7_NAME=锁定屏幕"
set "IT_MENU_7_DESC=保留当前会话，需密码才能回到桌面"
set "IT_MENU_8_NAME=电源与睡眠能力"
set "IT_MENU_8_DESC=查看本机支持的睡眠状态与休眠开关"
set "IT_MENU_9_NAME=返回主菜单"
set "IT_MENU_9_DESC="

rem 固件类型由 Windows 维护在环境变量 firmware_type 中（Win8 起才有）。
rem 该变量在部分系统上是只读的（脚本内 set 无效），因此先转存到模块自己的
rem 变量再判断：既统一了缺省值，也让这条分支可以在测试时覆盖。
if not defined IT_NT5 call "%IT_LIB%\os.bat" :Init
if not defined IT_FW set "IT_FW=%firmware_type%"
if not defined IT_FW set "IT_FW=Unknown"

:Main
call "%IT_LIB%\menu.bat" :Run
if /i "%IT_MENU_RESULT%"=="BACK" goto :EOF
set "S=%IT_MENU_SEL%"
if "%S%"=="9" goto :EOF
goto :ACT_%S%

rem ================================================================
rem  确认子过程
rem  用法：call :Ask "提示"   返回 0 = 确认执行，1 = 取消
rem
rem  用 choice 而不是 set /p：
rem    - set /p 必须回车，且输入重定向到文件时会把整行吃掉
rem    - choice 支持超时默认值，用户不去管它也会自己走，不会卡住
rem  默认值固定为 N（取消），超时即放弃，符合"误触不生效"的要求。
rem
rem  两种超时写法：XP 是 /t:默认键,秒数，Vista 起是 /t 秒数 /d 默认键。
rem  写错会导致 XP 上直接报错退出，所以必须按版本分开。
rem
rem  测试钩子：预先设置 IT_POWER_ANSWER=Y 或 N 可跳过交互，供无人值守
rem  回归使用。未设置时不影响任何正常流程。
rem ================================================================
:Ask
if defined IT_POWER_ANSWER if /i "%IT_POWER_ANSWER%"=="Y" exit /b 0
if defined IT_POWER_ANSWER exit /b 1
echo.
if "%IT_NT5%"=="1" (
    choice /c NY /n /t:N,15 /m "  %~1 按 Y 执行，N 或等待 15 秒则取消: "
) else (
    choice /c NY /n /t 15 /d N /m "  %~1 按 Y 执行，N 或等待 15 秒则取消: "
)
if errorlevel 2 exit /b 0
exit /b 1

rem ================================================================
rem  延时子过程
rem  不用 timeout：timeout 是 Vista 才有的命令，而且一旦检测到标准输入
rem  被重定向就立刻返回，自动化回归时会退化成 0 秒。
rem  ping 回环只依赖协议栈，任何环境下都能稳定等待约 5 秒。
rem ================================================================
:Hold
ping -n 6 127.0.0.1 >nul 2>&1
exit /b 0

rem ================================================================
rem  1. 关机
rem     即时下发 shutdown，留 3 秒给"反悔"
rem ================================================================
:ACT_1
call "%IT_LIB%\ui.bat" :Header 电源管理 / 关机
echo.
echo   %C_WARN%即将关闭这台计算机。%C_RST%
echo   %C_DESC%请先确认所有文档已保存，关机过程中未保存的内容会丢失。%C_RST%
call :Ask "确认关闭计算机？"
if errorlevel 1 goto :Canceled

if "%IT_NT5%"=="1" (
    shutdown -s -t 3 -f >nul 2>&1
) else (
    shutdown /s /t 3 >nul 2>&1
)
if errorlevel 1 goto :NeedElev

echo.
echo   %C_OK%已下发关机命令，系统将在 3 秒内关闭。%C_RST%
if "%IT_NT5%"=="0" echo   %C_DESC%若需立即中止，请在本窗口执行：shutdown /a%C_RST%
echo   %C_DESC%本窗口即将随系统一起关闭。%C_RST%
rem 不再返回菜单：系统马上关机，回菜单没有意义，反而会让人以为没执行
call :Hold
goto :EOF

:NeedElev
echo.
echo   %C_WARN%系统拒绝了关机命令。%C_RST%
echo   %C_DESC%通常是组策略限制了本账户的关机权限，需要管理员身份。%C_RST%
call :Ask "改用管理员权限重试？"
if errorlevel 1 goto :Canceled
set "IT_ELEV_CMD=shutdown /s /t 3"
if "%IT_NT5%"=="1" set "IT_ELEV_CMD=shutdown -s -t 3 -f"
call "%IT_LIB%\elevate.bat" :Run
if errorlevel 1 goto :Failed
echo.
echo   %C_OK%已下发关机命令，系统将在数秒内关闭。%C_RST%
call :Hold
goto :EOF

rem ================================================================
rem  2. 重启
rem ================================================================
:ACT_2
call "%IT_LIB%\ui.bat" :Header 电源管理 / 重启
echo.
echo   %C_WARN%即将重新启动这台计算机。%C_RST%
echo   %C_DESC%请先确认所有文档已保存，重启过程中未保存的内容会丢失。%C_RST%
call :Ask "确认重新启动？"
if errorlevel 1 goto :Canceled

if "%IT_NT5%"=="1" (
    shutdown -r -t 3 -f >nul 2>&1
) else (
    shutdown /r /t 3 >nul 2>&1
)
if errorlevel 1 goto :NeedElev2

echo.
echo   %C_OK%已下发重启命令，系统将在 3 秒内重启。%C_RST%
if "%IT_NT5%"=="0" echo   %C_DESC%若需立即中止，请在本窗口执行：shutdown /a%C_RST%
call :Hold
goto :EOF

:NeedElev2
echo.
echo   %C_WARN%系统拒绝了重启命令。%C_RST%
call :Ask "改用管理员权限重试？"
if errorlevel 1 goto :Canceled
set "IT_ELEV_CMD=shutdown /r /t 3"
if "%IT_NT5%"=="1" set "IT_ELEV_CMD=shutdown -r -t 3 -f"
call "%IT_LIB%\elevate.bat" :Run
if errorlevel 1 goto :Failed
echo.
echo   %C_OK%已下发重启命令，系统将在数秒内重启。%C_RST%
call :Hold
goto :EOF

rem ================================================================
rem  3. 睡眠
rem     执行细节与限制说明见 lib\power.bat
rem ================================================================
:ACT_3
call "%IT_LIB%\ui.bat" :Header 电源管理 / 睡眠
echo.
echo   计算机将进入低功耗待机，内存持续供电，唤醒后回到当前桌面。
echo   %C_WARN%注意：若本机启用了休眠，系统可能改为休眠（把内存写入磁盘后断电）。%C_RST%
echo   %C_DESC%此时唤醒会从磁盘恢复，速度慢一些，但数据不会丢。%C_RST%
call :Ask "确认进入睡眠？"
if errorlevel 1 goto :Canceled

call "%IT_LIB%\power.bat" :Sleep
if errorlevel 1 goto :ACT_3_Fail

echo.
echo   %C_OK%已唤醒，系统已从睡眠恢复。%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_3_Fail
echo.
echo   %C_WARN%本机没有可用的待机状态，未执行睡眠。%C_RST%
echo   %C_DESC%可到"电源与睡眠能力"页查看系统报告的状态。%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

rem ================================================================
rem  4. 休眠
rem     要求系统已启用休眠；未启用时可当场提权开启，不是让用户自己去敲命令
rem ================================================================
:ACT_4
call "%IT_LIB%\ui.bat" :Header 电源管理 / 休眠
echo.
echo   计算机将把内存内容写入磁盘后完全断电，开机后回到当前桌面。
echo   %C_DESC%与睡眠的区别：待机耗电，休眠不耗电；休眠恢复比开机快。%C_RST%
call :Ask "确认进入休眠？"
if errorlevel 1 goto :Canceled

call "%IT_LIB%\power.bat" :Hibernate
if errorlevel 1 goto :ACT_4_NoHib

echo.
echo   %C_OK%已下发休眠命令，系统将在数秒内断电。%C_RST%
call :Hold
goto :EOF

:ACT_4_NoHib
echo.
echo   %C_WARN%休眠未能执行。%C_RST%
echo   %C_DESC%最常见的原因是系统未启用休眠（powercfg /hibernate off）。%C_RST%
echo   %C_DESC%启用后会在系统盘生成 hiberfil.sys，占用与内存等量的空间。%C_RST%
echo.
call :Ask "现在以管理员身份启用休眠？"
if errorlevel 1 goto :Canceled

set "IT_ELEV_CMD=powercfg /hibernate on"
call "%IT_LIB%\elevate.bat" :Run
if errorlevel 1 goto :Failed

echo.
echo   %C_OK%休眠已启用，请返回本菜单重新选择"休眠"。%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

rem ================================================================
rem  5. 重启到 BIOS
rem     三项硬条件：Win10 1703 以上、UEFI 启动、管理员权限
rem ================================================================
:ACT_5
call "%IT_LIB%\ui.bat" :Header 电源管理 / 重启到 BIOS
echo.

if "%IT_NT5%"=="1" goto :ACT_5_Old
if %IT_OS_MAJOR% lss 10 goto :ACT_5_Old
if %IT_OS_BUILD% lss 15063 goto :ACT_5_Old
if /i not "%IT_FW%"=="UEFI" goto :ACT_5_Legacy

echo   计算机将重启并直接进入 UEFI 固件设置界面。
echo   %C_DESC%需要管理员权限；执行后不再回到 Windows，请在固件界面里手动退出。%C_RST%
echo   %C_DESC%少数主板未实现该接口，会退化为普通重启，属正常现象。%C_RST%
call :Ask "确认重启到 BIOS 设置？"
if errorlevel 1 goto :Canceled

set "IT_ELEV_CMD=shutdown /r /fw /t 3"
call "%IT_LIB%\elevate.bat" :Run
if errorlevel 1 goto :Failed

echo.
echo   %C_OK%已下发命令，系统将重启并进入固件设置。%C_RST%
call :Hold
goto :EOF

:ACT_5_Old
echo   %C_WARN%本系统（Windows %IT_OS_NAME%）不支持重启到固件设置。%C_RST%
echo   %C_DESC%该功能需要 Windows 10 1703 及以上版本。%C_RST%
echo   %C_DESC%请在开机时按 Del / F2 / F10 等热键进入设置。%C_RST%
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_5_Legacy
echo   %C_WARN%本机不是 UEFI 启动（当前：%IT_FW%），不支持重启到固件设置。%C_RST%
echo   %C_DESC%传统 BIOS 机器请开机时按 Del / F2 / F10 等热键进入设置。%C_RST%
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main

rem ================================================================
rem  6. 注销当前用户
rem     shutdown -l / /l 立即执行、无法延时，因此确认环节要讲清楚
rem ================================================================
:ACT_6
call "%IT_LIB%\ui.bat" :Header 电源管理 / 注销当前用户
echo.
echo   %C_WARN%将立即退出当前登录，回到登录界面，不会关闭计算机。%C_RST%
echo   %C_DESC%所有未保存的文档会丢失；本工具箱也会随之关闭。%C_RST%
call :Ask "确认注销当前用户？"
if errorlevel 1 goto :Canceled

if "%IT_NT5%"=="1" (
    shutdown -l >nul 2>&1
) else (
    shutdown /l >nul 2>&1
)
if errorlevel 1 goto :ACT_6_Fail

echo.
echo   %C_OK%已下发注销命令。%C_RST%
call :Hold
goto :EOF

:ACT_6_Fail
echo.
echo   %C_WARN%注销未能执行，本账户可能被限制注销。%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

rem ================================================================
rem  7. 锁定屏幕（无害，无需确认）
rem ================================================================
:ACT_7
call "%IT_LIB%\ui.bat" :Header 电源管理 / 锁定屏幕
echo.
echo   正在锁定屏幕，输入当前账户密码即可回到桌面。
echo   %C_DESC%当前会话与正在运行的程序都会保留，不会中断任何操作。%C_RST%
echo   %C_WARN%若不知道当前账户密码，请不要使用本项，锁屏后必须凭密码才能返回。%C_RST%
echo.
rundll32.exe user32.dll,LockWorkStation
if errorlevel 1 goto :ACT_7_Fail

echo   %C_OK%已锁定。%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_7_Fail
echo   %C_WARN%锁定未能执行。%C_RST%
echo   %C_DESC%也可直接按 Win + L 锁定。%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

rem ================================================================
rem  8. 电源与睡眠能力（只读）
rem ================================================================
:ACT_8
call "%IT_LIB%\ui.bat" :Header 电源管理 / 电源与睡眠能力
call "%IT_LIB%\power.bat" :Status
call "%IT_LIB%\core.bat" :Wait
goto :Main

rem ================================================================
rem  公共收尾
rem ================================================================
:Canceled
echo.
echo   %C_DESC%已取消，未执行任何操作。%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

:Failed
echo.
echo   %C_WARN%操作未完成，请查看上方输出。%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

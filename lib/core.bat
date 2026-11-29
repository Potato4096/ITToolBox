@echo off
rem ================================================================
rem  core.bat - 核心库
rem  职责：终端能力探测、配色变量、通用输出/暂停
rem  接口：call core.bat :Init      初始化（生成 ESC 与配色变量）
rem        call core.bat :Cleanup   退出收尾
rem        call core.bat :Wait      暂停并等待任意键
rem        call core.bat :Title 文本  打印一行小标题
rem        call core.bat :NotReady  输出"功能待实现"提示
rem  说明：配色全部通过 C_* 变量下发；终端不支持 ANSI 时变量为空，
rem        界面自动退化为纯文本，不会输出转义字符残码。
rem        可用 set IT_VT_FORCE=0/1 强制关闭或开启配色。
rem
rem  兼容性：不调用 PowerShell。Windows 10 之前（XP / 7 / 8.1）的
rem        cmd 不解析 ANSI 转义序列，直接输出颜色码会显示成一串乱码，
rem        因此只在 Windows 10 build 10586 及以上、或已知支持 ANSI 的
rem        终端（Windows Terminal、ConEmu）里启用配色。
rem ================================================================

if /i "%~1"==":Init"     goto :Init
if /i "%~1"==":Cleanup"  goto :Cleanup
if /i "%~1"==":Wait"     goto :Wait
if /i "%~1"==":Title"    goto :Title
if /i "%~1"==":NotReady" goto :NotReady
exit /b 0

:Init
rem 版本信息是配色判断的前提；被独立调用时先补一次探测（重复调用无副作用）
if not defined IT_WIN10 call "%~dp0os.bat" :Init

set "IT_VT=0"
rem Windows 10 1511（build 10586）起的 conhost 默认解析 ANSI 转义
if "%IT_WIN10%"=="1" if %IT_OS_BUILD% geq 10586 set "IT_VT=1"
rem Windows Terminal 与 ConEmu 自带 VT 解析，7/8.1 上也能安全启用
if defined WT_SESSION set "IT_VT=1"
if defined ConEmuPID set "IT_VT=1"
rem 手动覆盖优先
if defined IT_VT_FORCE set "IT_VT=%IT_VT_FORCE%"

rem ESC 只在确实要用的时候生成：XP 的 cmd 不认 $E，会原样输出 "$E"
set "ESC="
if "%IT_VT%"=="1" for /f %%a in ('echo prompt $E ^| cmd') do set "ESC=%%a"

set "C_RST="
set "C_TITLE="
set "C_NAME="
set "C_SELN="
set "C_MARK="
set "C_DESC="
set "C_OK="
set "C_WARN="
set "C_ERR="

if "%IT_VT%"=="1" (
    set "C_RST=%ESC%[0m"
    set "C_TITLE=%ESC%[1;36m"
    set "C_NAME=%ESC%[1;37m"
    set "C_SELN=%ESC%[1;36m"
    set "C_MARK=%ESC%[96m"
    set "C_DESC=%ESC%[90m"
    set "C_OK=%ESC%[32m"
    set "C_WARN=%ESC%[33m"
    set "C_ERR=%ESC%[31m"
)
exit /b 0

:Cleanup
echo.
echo   %C_DESC%已退出 ITToolBox，感谢使用。%C_RST%
echo.
exit /b 0

:Wait
echo.
echo   %C_DESC%按任意键继续...%C_RST%
pause >nul
exit /b 0

:Title
echo.
echo   %C_TITLE%%~2%C_RST%
echo   %C_DESC%------------------------------------------------------------%C_RST%
exit /b 0

:NotReady
echo.
echo   %C_WARN%该功能尚未实现，将在后续版本补充。%C_RST%
call "%~dp0core.bat" :Wait
exit /b 0

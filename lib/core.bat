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
rem ================================================================

if /i "%~1"==":Init"     goto :Init
if /i "%~1"==":Cleanup"  goto :Cleanup
if /i "%~1"==":Wait"     goto :Wait
if /i "%~1"==":Title"    goto :Title
if /i "%~1"==":NotReady" goto :NotReady
exit /b 0

:Init
rem 生成 ESC 控制字符（Windows 10 及以上通用写法）
for /f %%a in ('echo prompt $E ^| cmd') do set "ESC=%%a"

rem 探测终端是否解析 ANSI 转义序列
rem 快路径：Windows Terminal 会设置 WT_SESSION
set "IT_VT=0"
if defined WT_SESSION set "IT_VT=1"
rem 慢路径：询问 PowerShell 宿主能力（输出被重定向时自然返回否）
if "%IT_VT%"=="0" (
    for /f "usebackq delims=" %%v in (`powershell -NoProfile -Command "if($Host.UI.SupportsVirtualTerminal){'1'}else{'0'}" 2^>nul`) do set "IT_VT=%%v"
)
rem 手动覆盖
if defined IT_VT_FORCE set "IT_VT=%IT_VT_FORCE%"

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

@echo off
rem ================================================================
rem  input.bat - 输入层
rem  职责：读取一次按键，归一化为统一的键码，屏蔽底层实现差异
rem  接口：call input.bat :Read
rem  输出：IT_KEY = UP / DOWN / LEFT / RIGHT / ENTER / ESC / HOME / END
rem                 / D0-D9 / QUIT / OTHER / FALLBACK
rem
rem  三套引擎（由入口按环境选择，可用 IT_KEYMODE / IT_KEYMODE_FORCE 指定）：
rem    keys      方向键引擎。每次按键派生一次 readkey.ps1，支持上下移动。
rem              需要系统里有 PowerShell（Vista 起自带），XP 上通常没有。
rem    choice    单键直选引擎。调用系统自带的 choice.exe（XP 起就已内置），
rem              按数字立即选中，0 返回。零外部依赖，XP 到 11 全通用。
rem    fallback  兜底引擎。choice 也不可用时（标准输入被重定向、无控制台），
rem              退化为"输入编号后回车"，由 menu.bat 负责解析。
rem
rem  引擎降级是单向的：一旦发现 choice 不可用，本次运行内不再重试，
rem  避免每次按键都刷一条 choice 的报错。
rem
rem  choice 与 keys 返回的键码完全一致（D1-D9 / ESC），
rem  因此 menu.bat 不需要为不同引擎写多套逻辑。
rem
rem  测试：用 IT_INPUT_SCRIPT 注入按键序列（u=上 d=下 e=回车 b=返回
rem        0=返回 1-9=数字），注入时自动回写剩余串，不占用真实键盘。
rem ================================================================

if /i not "%~1"==":Read" exit /b 0

setlocal enabledelayedexpansion
set "K="

if defined IT_INPUT_SCRIPT goto :Injected
if /i "%IT_KEYMODE%"=="keys" goto :Keys
if /i "%IT_KEYMODE%"=="fallback" goto :Fallback
goto :Choice

rem ------------------------------------------------------------ 方向键引擎
:Keys
for /f "usebackq delims=" %%K in (`powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0readkey.ps1" 2^>nul`) do (
    if not defined K set "K=%%K"
)
if defined K endlocal & set "IT_KEY=%K%" & exit /b 0

rem 取键失败：可能是 PowerShell 被禁用、脚本缺失或没有控制台。
rem 本次运行起永久切换到单键直选，让菜单继续可用。
endlocal & set "IT_KEYMODE=choice" & set "IT_KEY=OTHER" & exit /b 0

rem ------------------------------------------------------------ 单键直选引擎
:Choice
set "_CN=%IT_MENU_COUNT%"
if not defined _CN set "_CN=9"

rem 只把真实存在的菜单项和 0 放进选择集，范围外的数字键会被 choice 忽略，
rem 不会出现"按了 7 却没反应"的困惑
set "_SET="
for /l %%i in (1,1,%_CN%) do set "_SET=!_SET!%%i"
set "_SET=!_SET!0"

choice /c !_SET! /n /m "  按数字键直接进入，0 返回上一级："
set "RC=!errorlevel!"

rem 255 = choice 自身报错（多见于标准输入被重定向），交给兜底引擎
if !RC! geq 255 goto :Fallback
rem 0 = 用户按了 Ctrl+C
if !RC! equ 0 goto :ChoiceBack

if !RC! leq %_CN% (
    set "K=D!RC!"
    goto :Emit
)
:ChoiceBack
set "K=ESC"
:Emit
endlocal & set "IT_KEY=%K%" & exit /b 0

rem ------------------------------------------------------------ 兜底引擎
:Fallback
endlocal & set "IT_KEYMODE=fallback" & set "IT_KEY=FALLBACK" & exit /b 0

rem ------------------------------------------------------------ 注入模式
:Injected
set "S=!IT_INPUT_SCRIPT!"
set "C=!S:~0,1!"
set "R=!S:~1!"
set "K=OTHER"
if "!C!"=="u" set "K=UP"
if "!C!"=="d" set "K=DOWN"
if "!C!"=="e" set "K=ENTER"
if "!C!"=="b" set "K=ESC"
if "!C!"=="q" set "K=QUIT"
if "!C!"=="0" set "K=ESC"
if "!C!" geq "1" if "!C!" leq "9" set "K=D!C!"
endlocal & set "IT_INPUT_SCRIPT=%R%" & set "IT_KEY=%K%" & exit /b 0

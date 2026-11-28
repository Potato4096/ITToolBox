@echo off
rem ================================================================
rem  input.bat - 输入库
rem  职责：读取单个按键，抽象为统一标记
rem  接口：call input.bat :Read
rem  输出：IT_KEY = UP / DOWN / LEFT / RIGHT / ENTER / ESC / HOME / END
rem                 / D0-D9 / QUIT / OTHER / FALLBACK
rem  说明：FALLBACK 表示当前环境无法读取原始按键（例如标准输入被重定向、
rem        或 PowerShell 不可用），此时由调用方退化为行输入（输入编号）。
rem        这是保证脚本在非交互场景下仍可运行的关键。
rem  测试：设置 IT_INPUT_SCRIPT 可注入按键序列（u=上 d=下 e=回车 b=返回
rem        1-9=数字），用于自动化回归，不占用真实键盘。
rem  注意：返回值必须写在括号块之外的行上。括号块内的 %VAR% 会在块解析
rem        阶段就展开，而 endlocal 之后的 !VAR! 又已失去延迟展开，两者
rem        都会取到空值。故本文件用 goto 组织分支，保证逐行解析。
rem ================================================================

if /i not "%~1"==":Read" exit /b 0

setlocal enabledelayedexpansion
set "K="

if defined IT_INPUT_SCRIPT goto :Injected

:Console
for /f "usebackq delims=" %%K in (`powershell -NoProfile -ExecutionPolicy Bypass -File "%IT_LIB%\readkey.ps1" 2^>nul`) do (
    if not defined K set "K=%%K"
)
if not defined K set "K=FALLBACK"
endlocal & set "IT_KEY=%K%" & exit /b 0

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
if "!C!" geq "1" if "!C!" leq "9" set "K=D!C!"
endlocal & set "IT_INPUT_SCRIPT=%R%" & set "IT_KEY=%K%" & exit /b 0

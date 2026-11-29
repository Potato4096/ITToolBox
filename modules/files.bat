@echo off
rem ================================================================
rem  modules\files.bat - 文件工具板块
rem  模块契约见 modules\system.bat 头部说明
rem ================================================================

set "IT_MENU_TITLE=文件工具"
set "IT_MENU_HINT=针对当前工作目录的批量操作"
set "IT_MENU_COUNT=4"

set "IT_MENU_1_NAME=当前目录文件列表"
set "IT_MENU_1_DESC=仅显示名称，便于快速确认目标目录"
set "IT_MENU_2_NAME=目录体积统计"
set "IT_MENU_2_DESC=递归统计文件数与总大小"
set "IT_MENU_3_NAME=批量重命名"
set "IT_MENU_3_DESC=按规则批量替换文件名"
set "IT_MENU_4_NAME=返回主菜单"
set "IT_MENU_4_DESC="

:Main
call "%IT_LIB%\menu.bat" :Run
if /i "%IT_MENU_RESULT%"=="BACK" goto :EOF
set "S=%IT_MENU_SEL%"
if "%S%"=="4" goto :EOF
goto :ACT_%S%

:ACT_1
call "%IT_LIB%\ui.bat" :Header 文件工具 / 当前目录文件列表
echo.
echo   目录  %CD%
echo.
dir /b
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_2
call "%IT_LIB%\ui.bat" :Header 文件工具 / 目录体积统计
echo.
echo   目录  %CD%
echo.
echo   %C_DESC%正在递归统计，目录越大耗时越久，请稍候...%C_RST%
echo.

rem dir /s 会在每个子目录后面各打印一次汇总，只取最后一组才是全目录合计。
rem 先把结果落到临时文件，再用 for /f 循环取"最后一个匹配行"。
set "DR=%TEMP%\itb_dirsum.txt"
dir /s /-c > "%DR%" 2>nul
set "_FS="
set "_DS="
if exist "%DR%" for /f "usebackq delims=" %%a in (`findstr /i /c:"个文件" /c:"File(s)" "%DR%"`) do set "_FS=%%a"
if exist "%DR%" for /f "usebackq delims=" %%a in (`findstr /i /c:"个目录" /c:"Dir(s)" "%DR%"`) do set "_DS=%%a"
if exist "%DR%" del /f /q "%DR%" >nul 2>&1

if defined _FS echo %_FS%
if defined _DS echo %_DS%
if not defined _FS echo   统计失败，可能是当前目录不可读
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_3
call "%IT_LIB%\ui.bat" :Header 文件工具 / 批量重命名
call "%IT_LIB%\core.bat" :NotReady
goto :Main

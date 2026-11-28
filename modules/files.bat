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
set "IT_MENU_2_DESC=统计当前目录的文件数与总大小"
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
powershell -NoProfile -Command "$f=Get-ChildItem -File -Recurse -ErrorAction SilentlyContinue; $s=($f | Measure-Object -Property Length -Sum).Sum; Write-Host ('   文件数  ' + $f.Count); Write-Host ('   总大小  ' + [math]::Round($s/1MB,2) + ' MB')"
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_3
call "%IT_LIB%\ui.bat" :Header 文件工具 / 批量重命名
call "%IT_LIB%\core.bat" :NotReady
goto :Main

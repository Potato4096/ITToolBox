@echo off
rem ================================================================
rem  modules\system.bat - 系统信息板块
rem  模块契约（所有板块统一遵守）：
rem    1) 声明 IT_MENU_COUNT 与 IT_MENU_n_NAME / IT_MENU_n_DESC
rem    2) :Main 循环调用 menu.bat :Run 取得选择
rem    3) 按序号 goto :ACT_n 执行动作，动作结束后 goto :Main
rem    4) 最后一项固定为"返回主菜单"，不设 IT_TARGET
rem ================================================================

set "IT_MENU_TITLE=系统信息"
set "IT_MENU_HINT=查看本机系统版本、账户与运行环境"

set "IT_MENU_COUNT=4"

set "IT_MENU_1_NAME=系统版本"
set "IT_MENU_1_DESC=Windows 版本 / 安装时间 / 开机时长"
set "IT_MENU_2_NAME=计算机与账户"
set "IT_MENU_2_DESC=计算机名 / 工作组或域 / 登录用户 / 权限"
set "IT_MENU_3_NAME=环境变量"
set "IT_MENU_3_DESC=常用路径与 PATH 条目"
set "IT_MENU_4_NAME=返回主菜单"
set "IT_MENU_4_DESC="

:Main
call "%IT_LIB%\menu.bat" :Run
if /i "%IT_MENU_RESULT%"=="BACK" goto :EOF
set "S=%IT_MENU_SEL%"
if "%S%"=="4" goto :EOF
goto :ACT_%S%

:ACT_1
call "%IT_LIB%\ui.bat" :Header 系统信息 / 系统版本
powershell -NoProfile -ExecutionPolicy Bypass -File "%IT_LIB%\info.ps1" -Section os
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_2
call "%IT_LIB%\ui.bat" :Header 系统信息 / 计算机与账户
powershell -NoProfile -ExecutionPolicy Bypass -File "%IT_LIB%\info.ps1" -Section account
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_3
call "%IT_LIB%\ui.bat" :Header 系统信息 / 环境变量
echo.
echo   用户目录     %USERPROFILE%
echo   临时目录     %TEMP%
echo   系统目录     %SystemRoot%
echo   命令行       %COMSPEC%
echo   处理器架构   %PROCESSOR_ARCHITECTURE%
echo.
echo   %C_DESC%PATH 条目数：%C_RST%
powershell -NoProfile -Command "('   ' + ($env:PATH -split ';' | Where-Object { $_ }).Count)"
echo.
echo   %C_DESC%需要完整 PATH 时，可在命令行执行 set PATH 查看%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

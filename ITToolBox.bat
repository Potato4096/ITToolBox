@echo off
rem 先记录原始代码页，退出时恢复，避免污染调用者的终端
for /f "tokens=2 delims=:" %%a in ('chcp') do set "_CP=%%a"
set "_CP=%_CP: =%"

rem 统一运行时编码为 GBK（936）：本项目的 .bat 文件以 GBK 保存，
rem 与 cmd 解析器使用的代码页保持一致，避免多字节字符导致的行解析错位
chcp 936 >nul 2>&1
setlocal enabledelayedexpansion

rem ================================================================
rem  ITToolBox - 信息技术工具箱
rem  入口脚本：初始化运行环境 -> 载入板块注册表 -> 主菜单循环
rem  架构说明见 README.md
rem ================================================================

rem 路径约定：所有子脚本均通过 IT_ROOT / IT_LIB / IT_MOD 定位资源
set "IT_ROOT=%~dp0"
if "%IT_ROOT:~-1%"=="\" set "IT_ROOT=%IT_ROOT:~0,-1%"
set "IT_LIB=%IT_ROOT%\lib"
set "IT_MOD=%IT_ROOT%\modules"
set "IT_VERSION=0.1.0"

call "%IT_LIB%\core.bat" :Init

:MainMenu
call "%IT_LIB%\registry.bat" :Load
set "IT_MENU_TITLE=主菜单"
set "IT_MENU_HINT=选择板块进入"

:MenuLoop
call "%IT_LIB%\menu.bat" :Run
if /i "%IT_MENU_RESULT%"=="BACK" goto :Quit

rem 间接取值：%TN% 在解析期展开为 IT_TARGET_n，再按延迟展开取到值
set "SEL=%IT_MENU_SEL%"
set "TN=IT_TARGET_%SEL%"
set "TARGET=!%TN%!"
if not defined TARGET goto :MainMenu
if /i "!TARGET!"==":Quit" goto :Quit

set "SPATH="
set "SPATH=%IT_ROOT%\!TARGET!"
if exist "!SPATH!" call "!SPATH!"
goto :MainMenu

:Quit
call "%IT_LIB%\core.bat" :Cleanup
if defined _CP chcp %_CP% >nul 2>&1
endlocal
exit /b 0

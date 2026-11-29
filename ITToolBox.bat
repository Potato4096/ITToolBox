@echo off
rem ================================================================
rem  ITToolBox - 信息技术工具箱
rem  入口脚本：权限检测 -> 环境初始化 -> 载入注册表 -> 主菜单循环
rem
rem  权限策略：
rem    启动时只"检测"权限，不申请提权，因此双击即开、不会每次弹 UAC。
rem    真正需要管理员的动作（结束进程、改防火墙）由 lib\elevate.bat
rem    在执行前单独申请提权；已用管理员身份启动时则原地执行、不再弹窗。
rem  架构说明见 README.md
rem ================================================================

rem 记录原始代码页，退出时恢复，避免污染调用者的终端
for /f "tokens=2 delims=:" %%a in ('chcp') do set "_CP=%%a"
set "_CP=%_CP: =%"

rem 统一运行时编码为 GBK（936），与项目内 .bat 的保存编码一致
rem 注意：只有在代码页不对时才切换。chcp 会重置控制台输入缓冲，一旦执行过，
rem "脚本 < 应答文件" 这种重定向输入就会被丢掉，后续 set /p 全部读空。
rem 中文版 Windows 默认就是 936，因此这条分支通常不会触发。
if not "%_CP%"=="936" chcp 936 >nul 2>&1
setlocal enabledelayedexpansion

rem 路径约定：所有子脚本均通过 IT_ROOT / IT_LIB / IT_MOD / IT_DATA 定位资源
set "IT_ROOT=%~dp0"
if "%IT_ROOT:~-1%"=="\" set "IT_ROOT=%IT_ROOT:~0,-1%"
set "IT_LIB=%IT_ROOT%\lib"
set "IT_MOD=%IT_ROOT%\modules"
set "IT_DATA=%IT_ROOT%\data"
set "IT_VERSION=0.4.0"

call "%IT_LIB%\core.bat" :Init

rem ---------------- 权限检测（不弹窗） ----------------
call "%IT_LIB%\elevate.bat" :Check
set "IT_MENU_NOTICE=普通权限：需要管理员的操作会在执行前单独申请提权"
if "%IT_ADMIN%"=="1" set "IT_MENU_NOTICE="

rem ---------------- 主菜单循环 ----------------
:MainMenu
call "%IT_LIB%\registry.bat" :Load
set "IT_MENU_TITLE=主菜单"
set "IT_MENU_HINT=信息技术课与机房维护常用功能"
set "IT_MENU_MAIN=1"

:MenuLoop
call "%IT_LIB%\menu.bat" :Run
if /i "%IT_MENU_RESULT%"=="BACK" goto :Quit

rem 二次间接取值：%TN% 先展开为 IT_TARGET_n，再由 !..! 取出该变量值
set "SEL=%IT_MENU_SEL%"
set "TN=IT_TARGET_%SEL%"
set "TARGET=!%TN%!"
if not defined TARGET goto :MainMenu
if /i "!TARGET!"==":Quit" goto :Quit

set "SPATH=%IT_ROOT%\!TARGET!"
set "IT_MENU_MAIN="
if exist "!SPATH!" call "!SPATH!"
goto :MainMenu

:Quit
call "%IT_LIB%\core.bat" :Cleanup
rem 只有当初真正切换过代码页才需要还原，否则不必再动控制台
if not "%_CP%"=="936" if defined _CP chcp %_CP% >nul 2>&1
endlocal
exit /b 0

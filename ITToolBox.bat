@echo off
rem ================================================================
rem  ITToolBox - 信息技术工具箱
rem  入口脚本：权限检查 -> 环境初始化 -> 载入注册表 -> 主菜单循环
rem
rem  权限策略：
rem    启动即检测管理员权限；不是管理员时尝试自动提权（UAC），
rem    用户拒绝则进入"受限模式"继续运行只读功能，不会中断。
rem    自动化测试可设置 IT_NO_ELEVATE=1 跳过提权。
rem  架构说明见 README.md
rem ================================================================

rem 记录原始代码页，退出时恢复，避免污染调用者的终端
for /f "tokens=2 delims=:" %%a in ('chcp') do set "_CP=%%a"
set "_CP=%_CP: =%"

rem 统一运行时编码为 GBK（936），与项目内 .bat 的保存编码一致
chcp 936 >nul 2>&1
setlocal enabledelayedexpansion

rem 路径约定：所有子脚本均通过 IT_ROOT / IT_LIB / IT_MOD / IT_DATA 定位资源
set "IT_ROOT=%~dp0"
if "%IT_ROOT:~-1%"=="\" set "IT_ROOT=%IT_ROOT:~0,-1%"
set "IT_LIB=%IT_ROOT%\lib"
set "IT_MOD=%IT_ROOT%\modules"
set "IT_DATA=%IT_ROOT%\data"
set "IT_VERSION=0.2.0"

call "%IT_LIB%\core.bat" :Init

rem ---------------- 管理员权限检测 ----------------
rem net session 在没有管理员权限时必然失败；部分系统的 Server 服务被禁用，
rem 所以再用 fltmc 兜底（该命令同样要求管理员权限）。
set "IT_ADMIN=0"
net session >nul 2>&1
if not errorlevel 1 set "IT_ADMIN=1"
if "!IT_ADMIN!"=="0" (
    fltmc >nul 2>&1
    if not errorlevel 1 set "IT_ADMIN=1"
)

if "!IT_ADMIN!"=="1" goto :Granted
if /i "%~1"=="/elevated" goto :Limited
if defined IT_NO_ELEVATE goto :Limited

rem ---------------- 自动提权 ----------------
cls
echo.
echo   %C_TITLE%ITToolBox%C_RST%  %C_DESC%正在申请管理员权限%C_RST%
echo   %C_DESC%============================================================%C_RST%
echo.
echo   %C_DESC%"机房维护"中的结束进程、放行防火墙等操作需要管理员权限。%C_RST%
echo   %C_DESC%请在系统弹窗中选择"是"，工具箱会在新窗口中继续运行。%C_RST%
echo.
echo   %C_DESC%若选择"否"，系统信息、硬件配置、网络工具等只读功能仍可使用。%C_RST%
echo.
powershell -NoProfile -ExecutionPolicy Bypass -Command "Start-Process -FilePath '!IT_ROOT!\ITToolBox.bat' -ArgumentList '/elevated' -WorkingDirectory '!IT_ROOT!' -Verb RunAs" >nul 2>&1
if errorlevel 1 goto :Limited

rem 提权实例已在独立窗口启动，本窗口收尾退出
endlocal
if defined _CP chcp %_CP% >nul 2>&1
exit /b 0

:Granted
set "IT_ADMIN=1"
set "IT_ADMIN_TAG=管理员"
set "IT_MENU_NOTICE="
goto :MainMenu

:Limited
set "IT_ADMIN=0"
set "IT_ADMIN_TAG=受限"
set "IT_MENU_NOTICE=未取得管理员权限，机房维护中的写操作将被拒绝"
goto :MainMenu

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
if defined _CP chcp %_CP% >nul 2>&1
endlocal
exit /b 0

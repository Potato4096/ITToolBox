@echo off
rem ================================================================
rem  ITToolBox - 信息技术工具箱
rem  入口脚本：权限检测 -> 环境初始化 -> 加载注册表 -> 主菜单循环
rem
rem  权限策略：
rem    启动时只"检查"权限，不申请提权、不弹 UAC。
rem    需要在管理员下完成的操作，由各模块在动手前调用 lib\elevate.bat，
rem    已是管理员就原地执行（不换窗口、不丢菜单位置），否则弹一次 UAC。
rem
rem  兼容性：
rem    XP 到 Windows 11 全系列。除"方向键"这一项可选能力会用到
rem    PowerShell 外，其余功能只用系统自带命令，XP 上也能完整运行。
rem    详见 README.md 的"兼容性"一节。
rem ================================================================

rem 记录原始代码页，退出时恢复，避免污染调用者的终端
for /f "tokens=2 delims=:" %%a in ('chcp') do set "_CP=%%a"
set "_CP=%_CP: =%"

rem 统一运行时编码为 GBK（936），与本项目 .bat 文本编码保持一致。
rem 注意：只在代码页不同时才切换——chcp 会清空控制台输入缓冲，一旦执行过，
rem "脚本 < 应答文件" 这类重定向输入就会被吞掉，后面的 set /p 全部收不到。
rem 中文版 Windows 默认就是 936，绝大多数情况下不会触发。
if not "%_CP%"=="936" chcp 936 >nul 2>&1
setlocal enabledelayedexpansion

rem 路径约定：所有子脚本通过以下变量定位资源，不依赖当前目录
set "IT_ROOT=%~dp0"
if "%IT_ROOT:~-1%"=="\" set "IT_ROOT=%IT_ROOT:~0,-1%"
set "IT_LIB=%IT_ROOT%\lib"
set "IT_MOD=%IT_ROOT%\modules"
set "IT_DATA=%IT_ROOT%\data"
set "IT_VERSION=0.5.0"

rem ---------------- 版本探测 ----------------
rem 必须先于 core.bat：配色是否可用取决于系统版本
call "%IT_LIB%\os.bat" :Init
call "%IT_LIB%\core.bat" :Init

rem ---------------- 输入引擎选择 ----------------
rem keys   ：方向键 + 回车，需要 PowerShell（Vista 起自带，XP 通常没有）
rem choice ：单键数字直选，用系统自带的 choice.exe，XP 到 11 全都有
rem 默认按系统能力自动选择；想强制指定可设置 IT_KEYMODE_FORCE
set "IT_KEYMODE=choice"
if exist "%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" set "IT_KEYMODE=keys"
if defined IT_KEYMODE_FORCE set "IT_KEYMODE=%IT_KEYMODE_FORCE%"

rem ---------------- 权限检测（零弹窗） ----------------
call "%IT_LIB%\elevate.bat" :Check
set "IT_MENU_NOTICE=普通权限，需要管理员的操作会在执行前单独申请提权"
if "%IT_ADMIN%"=="1" set "IT_MENU_NOTICE="

rem ---------------- 主菜单循环 ----------------
:MainMenu
call "%IT_LIB%\registry.bat" :Load
set "IT_MENU_TITLE=主菜单"
set "IT_MENU_HINT=信息技术课与机房日常维护"
set "IT_MENU_MAIN=1"

:MenuLoop
call "%IT_LIB%\menu.bat" :Run
if /i "%IT_MENU_RESULT%"=="BACK" goto :Quit

rem 两次间接取值：%TN% 展开为 IT_TARGET_n，再用 !..! 取出变量值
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
rem 只有进来时切过代码页才需要恢复，否则不必多敲一次命令
if not "%_CP%"=="936" if defined _CP chcp %_CP% >nul 2>&1
endlocal
exit /b 0

@echo off
rem ================================================================
rem  ui.bat - 界面库
rem  职责：统一所有界面的排版，菜单渲染 / 标题 / 分隔线
rem  接口：call ui.bat :Draw 选中序号   渲染当前菜单（读 IT_MENU_* 数组）
rem        选中序号为 0 表示不高亮任何一项（单键直选引擎使用）
rem        call ui.bat :Header 标题    渲染模块页面顶部
rem        call ui.bat :Bar            打印一条分隔线
rem  说明：菜单项从 IT_MENU_n_NAME / IT_MENU_n_DESC 派生，界面层不认识
rem        任何具体业务，新增板块无需改动本文件。
rem        IT_MENU_NOTICE 非空时在标题下显示一行警示（用于受限模式）。
rem        页脚按输入引擎切换：方向键引擎讲上下移动，单键引擎讲数字直选。
rem        注意：本文件开启了延迟展开，echo 文本中不要出现裸 "!" 号。
rem ================================================================

if /i "%~1"==":Draw"   goto :Draw
if /i "%~1"==":Header" goto :Header
if /i "%~1"==":Bar"    goto :Bar
exit /b 0

:Draw
setlocal enabledelayedexpansion
set "S=%~2"
cls
echo.
echo   %C_TITLE%ITToolBox%C_RST%  %C_DESC%信息技术工具箱  v%IT_VERSION%%C_RST%
echo   %C_DESC%============================================================%C_RST%
echo.
if defined IT_MENU_TITLE echo   %C_TITLE%[ %IT_MENU_TITLE% ]%C_RST%
if defined IT_MENU_HINT  echo   %C_DESC%%IT_MENU_HINT%%C_RST%
if defined IT_MENU_MAIN if defined IT_MENU_NOTICE echo   %C_WARN%- %IT_MENU_NOTICE%%C_RST%
echo.
for /l %%i in (1,1,%IT_MENU_COUNT%) do (
    set "NM=!IT_MENU_%%i_NAME!"
    set "DS=!IT_MENU_%%i_DESC!"
    if "%%i"=="!S!" (
        echo(  %C_MARK%^>%C_RST% %C_SELN%%%i. !NM!%C_RST%   %C_DESC%!DS!%C_RST%
    ) else (
        echo(    %%i. !NM!   %C_DESC%!DS!%C_RST%
    )
)
echo.
echo   %C_DESC%------------------------------------------------------------%C_RST%
if /i "!IT_KEYMODE!"=="keys" (
    echo   %C_DESC%上下键移动    Enter 确认    Esc 返回    数字键直选     权限：!IT_ADMIN_TAG!%C_RST%
) else (
    echo   %C_DESC%按数字键直接进入    0 返回上一级     权限：!IT_ADMIN_TAG!%C_RST%
)
endlocal
exit /b 0

:Header
setlocal enabledelayedexpansion
cls
echo.
echo   %C_TITLE%ITToolBox%C_RST%  %C_DESC%%~2%C_RST%
echo   %C_DESC%============================================================%C_RST%
endlocal
exit /b 0

:Bar
echo   %C_DESC%------------------------------------------------------------%C_RST%
exit /b 0

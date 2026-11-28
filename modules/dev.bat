@echo off
rem ================================================================
rem  modules\dev.bat - 开发辅助板块
rem  模块契约见 modules\system.bat 头部说明
rem ================================================================

set "IT_MENU_TITLE=开发辅助"
set "IT_MENU_HINT=编码排查与常用命令参考"
set "IT_MENU_COUNT=3"

set "IT_MENU_1_NAME=代码页与编码"
set "IT_MENU_1_DESC=显示当前控制台代码页"
set "IT_MENU_2_NAME=常用命令速查"
set "IT_MENU_2_DESC=批处理与命令行常用片段"
set "IT_MENU_3_NAME=返回主菜单"
set "IT_MENU_3_DESC="

:Main
call "%IT_LIB%\menu.bat" :Run
if /i "%IT_MENU_RESULT%"=="BACK" goto :EOF
set "S=%IT_MENU_SEL%"
if "%S%"=="3" goto :EOF
goto :ACT_%S%

:ACT_1
call "%IT_LIB%\ui.bat" :Header 开发辅助 / 代码页与编码
echo.
echo   %C_DESC%当前控制台代码页：%C_RST%
chcp
echo.
echo   %C_DESC%本工具箱运行期间统一切换为 936（GBK），与脚本文件的%C_RST%
echo   %C_DESC%保存编码保持一致；退出时自动恢复进入前的代码页。%C_RST%
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_2
call "%IT_LIB%\ui.bat" :Header 开发辅助 / 常用命令速查
echo.
echo   %C_NAME%代码页%C_RST%
echo     chcp                    查看当前代码页
echo     chcp 936                切换为 GBK
echo.
echo   %C_NAME%进程与端口%C_RST%
echo     tasklist                列出进程
echo     netstat -ano            端口占用（含 PID）
echo     taskkill /PID 1234 /F   按 PID 结束进程
echo.
echo   %C_NAME%批处理要点%C_RST%
echo     call 调用子脚本          setlocal 隔离变量作用域
echo     set "V=值"              赋值推荐加引号，避免尾部空格
echo     延迟展开                 括号块内取运行时的值必须用延迟展开
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main

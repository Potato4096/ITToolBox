@echo off
rem ================================================================
rem  modules\network.bat - 网络工具板块
rem  模块契约见 modules\system.bat 头部说明
rem ================================================================

set "IT_MENU_TITLE=网络工具"
set "IT_MENU_HINT=查看本机网络配置并做连通性测试"

set "IT_MENU_COUNT=4"

set "IT_MENU_1_NAME=本机 IP 配置"
set "IT_MENU_1_DESC=各网卡的 IPv4 地址、网关与 MAC 地址"
set "IT_MENU_2_NAME=连通性测试"
set "IT_MENU_2_DESC=对指定主机执行 4 次 Ping"
set "IT_MENU_3_NAME=端口探测"
set "IT_MENU_3_DESC=检测目标主机的端口是否开放"
set "IT_MENU_4_NAME=返回主菜单"
set "IT_MENU_4_DESC="

:Main
call "%IT_LIB%\menu.bat" :Run
if /i "%IT_MENU_RESULT%"=="BACK" goto :EOF
set "S=%IT_MENU_SEL%"
if "%S%"=="4" goto :EOF
goto :ACT_%S%

:ACT_1
call "%IT_LIB%\ui.bat" :Header 网络工具 / 本机 IP 配置
echo.
echo   %C_NAME%IPv4 与网关%C_RST%
echo.
for /f "tokens=*" %%l in ('ipconfig ^| findstr /i "IPv4 默认网关 Default Gateway"') do echo   %%l
echo.
echo   %C_NAME%MAC 地址%C_RST%
echo.
getmac /nh /fo table
echo.
echo   %C_DESC%多网卡时，请按网卡名称对应上方地址填写登记信息%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_2
call "%IT_LIB%\ui.bat" :Header 网络工具 / 连通性测试
echo.
echo   %C_DESC%常用目标：网关地址、学校服务器 IP、或者 www.baidu.com%C_RST%
echo.
set "HOST="
set /p "HOST=  请输入主机名或 IP（直接回车取消）: "
if not defined HOST goto :Main
echo.
ping -n 4 %HOST%
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_3
call "%IT_LIB%\ui.bat" :Header 网络工具 / 端口探测
call "%IT_LIB%\core.bat" :NotReady
goto :Main

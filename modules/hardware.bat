@echo off
rem ================================================================
rem  modules\hardware.bat - 硬件配置板块
rem  数据来源：lib\info.ps1（CIM 查询），本文件只负责菜单与调度
rem  模块契约见 modules\system.bat 头部说明
rem ================================================================

set "IT_MENU_TITLE=硬件配置"
set "IT_MENU_HINT=配置清单可直接抄进机房设备登记表"

set "IT_MENU_COUNT=6"

set "IT_MENU_1_NAME=整机概览"
set "IT_MENU_1_DESC=品牌型号 / 序列号 / 系统 / 核心配置一屏看完"
set "IT_MENU_2_NAME=处理器"
set "IT_MENU_2_DESC=型号 / 核心线程 / 频率 / 缓存"
set "IT_MENU_3_NAME=内存"
set "IT_MENU_3_DESC=总容量 / 使用率 / 每根内存条明细"
set "IT_MENU_4_NAME=硬盘"
set "IT_MENU_4_DESC=各分区容量占用 / 固态或机械"
set "IT_MENU_5_NAME=显卡与显示器"
set "IT_MENU_5_DESC=适配器型号 / 显存 / 驱动 / 当前分辨率"
set "IT_MENU_6_NAME=返回主菜单"
set "IT_MENU_6_DESC="

:Main
call "%IT_LIB%\menu.bat" :Run
if /i "%IT_MENU_RESULT%"=="BACK" goto :EOF
set "S=%IT_MENU_SEL%"
if "%S%"=="6" goto :EOF
goto :ACT_%S%

:ACT_1
call "%IT_LIB%\ui.bat" :Header 硬件配置 / 整机概览
powershell -NoProfile -ExecutionPolicy Bypass -File "%IT_LIB%\info.ps1" -Section overview
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_2
call "%IT_LIB%\ui.bat" :Header 硬件配置 / 处理器
powershell -NoProfile -ExecutionPolicy Bypass -File "%IT_LIB%\info.ps1" -Section cpu
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_3
call "%IT_LIB%\ui.bat" :Header 硬件配置 / 内存
powershell -NoProfile -ExecutionPolicy Bypass -File "%IT_LIB%\info.ps1" -Section memory
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_4
call "%IT_LIB%\ui.bat" :Header 硬件配置 / 硬盘
powershell -NoProfile -ExecutionPolicy Bypass -File "%IT_LIB%\info.ps1" -Section disk
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_5
call "%IT_LIB%\ui.bat" :Header 硬件配置 / 显卡与显示器
powershell -NoProfile -ExecutionPolicy Bypass -File "%IT_LIB%\info.ps1" -Section gpu
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main

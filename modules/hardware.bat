@echo off
rem ================================================================
rem  modules\hardware.bat - 硬件配置板块
rem  数据来源：lib\info.bat（注册表 + systeminfo），本文件只负责菜单与调度
rem  模块契约见 modules\system.bat 头部说明
rem ================================================================

set "IT_MENU_TITLE=硬件配置"
set "IT_MENU_HINT=配置清单可直接抄进机房设备登记表"

set "IT_MENU_COUNT=6"

set "IT_MENU_1_NAME=整机概览"
set "IT_MENU_1_DESC=品牌型号 / 序列号 / 系统 / 核心配置一屏看完"
set "IT_MENU_2_NAME=处理器"
set "IT_MENU_2_DESC=型号 / 架构 / 逻辑处理器数 / 标称频率"
set "IT_MENU_3_NAME=内存"
set "IT_MENU_3_DESC=总容量与当前可用量"
set "IT_MENU_4_NAME=硬盘"
set "IT_MENU_4_DESC=各分区可用空间"
set "IT_MENU_5_NAME=显卡"
set "IT_MENU_5_DESC=显示适配器型号与驱动版本"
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
call "%IT_LIB%\info.bat" :Overview
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_2
call "%IT_LIB%\ui.bat" :Header 硬件配置 / 处理器
call "%IT_LIB%\info.bat" :Cpu
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_3
call "%IT_LIB%\ui.bat" :Header 硬件配置 / 内存
call "%IT_LIB%\info.bat" :Memory
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_4
call "%IT_LIB%\ui.bat" :Header 硬件配置 / 硬盘
call "%IT_LIB%\info.bat" :Disk
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_5
call "%IT_LIB%\ui.bat" :Header 硬件配置 / 显卡
call "%IT_LIB%\info.bat" :Gpu
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main

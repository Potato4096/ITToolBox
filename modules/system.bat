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
set "IT_MENU_HINT=查看本机软硬件与环境配置"
set "IT_MENU_COUNT=4"

set "IT_MENU_1_NAME=系统版本"
set "IT_MENU_1_DESC=Windows 版本 / 计算机名 / 登录用户"
set "IT_MENU_2_NAME=硬件概况"
set "IT_MENU_2_DESC=CPU / 内存 / 磁盘容量"
set "IT_MENU_3_NAME=环境变量"
set "IT_MENU_3_DESC=常用路径与运行环境"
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
echo.
echo   计算机名   %COMPUTERNAME%
echo   登录用户   %USERNAME%
echo   处理器架构 %PROCESSOR_ARCHITECTURE%
for /f "tokens=*" %%v in ('ver') do echo   %%v
echo.
echo   %C_DESC%命令行解释器  %COMSPEC%%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_2
call "%IT_LIB%\ui.bat" :Header 系统信息 / 硬件概况
echo.
powershell -NoProfile -Command "$c=Get-CimInstance Win32_Processor | Select-Object -First 1; $m=(Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory/1GB; Write-Host ('   CPU        ' + $c.Name.Trim()); Write-Host ('   逻辑核心   ' + (Get-CimInstance Win32_Processor | Measure-Object -Property NumberOfLogicalProcessors -Sum).Sum); Write-Host ('   内存       ' + [math]::Round($m,1) + ' GB'); Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' | ForEach-Object { Write-Host ('   磁盘 ' + $_.DeviceID + '   ' + [math]::Round($_.Size/1GB,1) + ' GB 可用 ' + [math]::Round($_.FreeSpace/1GB,1) + ' GB') }"
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_3
call "%IT_LIB%\ui.bat" :Header 系统信息 / 环境变量
echo.
echo   USERPROFILE  %USERPROFILE%
echo   TEMP         %TEMP%
echo   SystemRoot   %SystemRoot%
echo.
echo   %C_DESC%PATH 条目数：%C_RST%
powershell -NoProfile -Command "('   ' + ($env:PATH -split ';' | Where-Object { $_ }).Count)"
echo.
echo   %C_DESC%完整路径可在命令行执行 set PATH 查看%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

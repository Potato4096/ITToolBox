@echo off
rem ================================================================
rem  modules\hardware.bat - hardware section
rem  Data comes from lib\info.bat (registry + systeminfo).
rem  This file only owns the menu and the dispatch.
rem  Module contract: see the header of modules\system.bat.
rem
rem  Must stay pure ASCII: see the encoding note in ITToolBox.bat.
rem ================================================================

set "IT_MENU_TITLE=%L_HW_TITLE%"
set "IT_MENU_HINT=%L_HW_HINT%"

set "IT_MENU_COUNT=6"

set "IT_MENU_1_NAME=%L_HW_1N%"
set "IT_MENU_1_DESC=%L_HW_1D%"
set "IT_MENU_2_NAME=%L_HW_2N%"
set "IT_MENU_2_DESC=%L_HW_2D%"
set "IT_MENU_3_NAME=%L_HW_3N%"
set "IT_MENU_3_DESC=%L_HW_3D%"
set "IT_MENU_4_NAME=%L_HW_4N%"
set "IT_MENU_4_DESC=%L_HW_4D%"
set "IT_MENU_5_NAME=%L_HW_5N%"
set "IT_MENU_5_DESC=%L_HW_5D%"
set "IT_MENU_6_NAME=%L_MAIN%"
set "IT_MENU_6_KEY=B"
set "IT_MENU_6_DESC="

:Main
call "%IT_LIB%\menu.bat" :Run
if /i "%IT_MENU_RESULT%"=="BACK" goto :EOF
set "S=%IT_MENU_SEL%"
if "%S%"=="6" goto :EOF
goto :ACT_%S%

:ACT_1
call "%IT_LIB%\ui.bat" :Header "%L_HW_TITLE% / %L_HW_1N%"
call "%IT_LIB%\info.bat" :Overview
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_2
call "%IT_LIB%\ui.bat" :Header "%L_HW_TITLE% / %L_HW_2N%"
call "%IT_LIB%\info.bat" :Cpu
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_3
call "%IT_LIB%\ui.bat" :Header "%L_HW_TITLE% / %L_HW_3N%"
call "%IT_LIB%\info.bat" :Memory
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_4
call "%IT_LIB%\ui.bat" :Header "%L_HW_TITLE% / %L_HW_4N%"
call "%IT_LIB%\info.bat" :Disk
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_5
call "%IT_LIB%\ui.bat" :Header "%L_HW_TITLE% / %L_HW_5N%"
call "%IT_LIB%\info.bat" :Gpu
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main

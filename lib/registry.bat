@echo off
rem ================================================================
rem  registry.bat - section registry (the only data source of the main menu)
rem  Interface: call registry.bat :Load
rem
rem  Each entry is described by five variables:
rem    IT_MENU_n_NAME    display name (from the language pack, L_R*)
rem    IT_MENU_n_DESC    one line description
rem    IT_MENU_n_KEY     the key that picks it: 1-8 digits, letters for tools
rem    IT_MENU_n_GROUP   1 = sections, 2 = tools; controls the separator
rem    IT_TARGET_n       jump target; empty = do nothing, :Quit = exit
rem
rem  Letters are used for the tools group because the sections already fill
rem  1-8 and single key selection only accepts one character.
rem
rem  To add a section: append the variables here and drop a script into
rem  modules\. Neither the interface library nor the menu engine changes.
rem
rem  Must stay pure ASCII: see the encoding note in ITToolBox.bat.
rem ================================================================

if /i not "%~1"==":Load" exit /b 0

set "IT_MENU_COUNT=11"

set "IT_MENU_1_NAME=%L_R1N%"
set "IT_MENU_1_DESC=%L_R1D%"
set "IT_MENU_1_KEY=1"
set "IT_MENU_1_GROUP=1"
set "IT_TARGET_1=modules\system.bat"

set "IT_MENU_2_NAME=%L_R2N%"
set "IT_MENU_2_DESC=%L_R2D%"
set "IT_MENU_2_KEY=2"
set "IT_MENU_2_GROUP=1"
set "IT_TARGET_2=modules\lab.bat"

set "IT_MENU_3_NAME=%L_R3N%"
set "IT_MENU_3_DESC=%L_R3D%"
set "IT_MENU_3_KEY=3"
set "IT_MENU_3_GROUP=1"
set "IT_TARGET_3=modules\network.bat"

set "IT_MENU_4_NAME=%L_R4N%"
set "IT_MENU_4_DESC=%L_R4D%"
set "IT_MENU_4_KEY=4"
set "IT_MENU_4_GROUP=1"
set "IT_TARGET_4=modules\files.bat"

set "IT_MENU_5_NAME=%L_R5N%"
set "IT_MENU_5_DESC=%L_R5D%"
set "IT_MENU_5_KEY=5"
set "IT_MENU_5_GROUP=1"
set "IT_TARGET_5=modules\power.bat"

rem  L_R6/L_R7/L_R8 are ids, not positions: settings sits last on purpose,
rem  so the tool keys keep their ordering and slot 8 closes the list.
set "IT_MENU_6_NAME=%L_R7N%"
set "IT_MENU_6_DESC=%L_R7D%"
set "IT_MENU_6_KEY=6"
set "IT_MENU_6_GROUP=1"
set "IT_TARGET_6=modules\quick.bat"

set "IT_MENU_7_NAME=%L_R8N%"
set "IT_MENU_7_DESC=%L_R8D%"
set "IT_MENU_7_KEY=7"
set "IT_MENU_7_GROUP=1"
set "IT_TARGET_7=modules\admin.bat"

set "IT_MENU_8_NAME=%L_R6N%"
set "IT_MENU_8_DESC=%L_R6D%"
set "IT_MENU_8_KEY=8"
set "IT_MENU_8_GROUP=1"
set "IT_TARGET_8=modules\settings.bat"

set "IT_MENU_9_NAME=%L_R9N%"
set "IT_MENU_9_DESC=%L_R9D%"
set "IT_MENU_9_KEY=L"
set "IT_MENU_9_GROUP=2"
set "IT_TARGET_9=modules\language.bat"

set "IT_MENU_10_NAME=%L_R10N%"
set "IT_MENU_10_DESC=%L_R10D%"
set "IT_MENU_10_KEY=H"
set "IT_MENU_10_GROUP=2"
set "IT_TARGET_10=modules\help.bat"

set "IT_MENU_11_NAME=%L_R11N%"
set "IT_MENU_11_DESC=%L_R11D%"
set "IT_MENU_11_KEY=Q"
set "IT_MENU_11_GROUP=2"
set "IT_TARGET_11=:Quit"

exit /b 0

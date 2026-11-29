@echo off
rem ================================================================
rem  modules\system.bat - system information section
rem  Module contract (shared by every section):
rem    1) declare IT_MENU_COUNT and IT_MENU_n_NAME / IT_MENU_n_DESC
rem    2) :Main loops on menu.bat :Run to obtain the selection
rem    3) dispatch with goto :ACT_n, every action ends with goto :Main
rem    4) the last item is always L_MAIN (back to the main menu)
rem
rem  Data comes from lib\info.bat (registry + environment + systeminfo).
rem  This file only owns the menu and the dispatch.
rem
rem  Must stay pure ASCII: see the encoding note in ITToolBox.bat.
rem ================================================================

set "IT_MENU_TITLE=%L_SYS_TITLE%"
set "IT_MENU_HINT=%L_SYS_HINT%"

set "IT_MENU_COUNT=4"

set "IT_MENU_1_NAME=%L_SYS_1N%"
set "IT_MENU_1_DESC=%L_SYS_1D%"
set "IT_MENU_2_NAME=%L_SYS_2N%"
set "IT_MENU_2_DESC=%L_SYS_2D%"
set "IT_MENU_3_NAME=%L_SYS_3N%"
set "IT_MENU_3_DESC=%L_SYS_3D%"
set "IT_MENU_4_NAME=%L_MAIN%"
set "IT_MENU_4_KEY=B"
set "IT_MENU_4_DESC="

:Main
call "%IT_LIB%\menu.bat" :Run
if /i "%IT_MENU_RESULT%"=="BACK" goto :EOF
set "S=%IT_MENU_SEL%"
if "%S%"=="4" goto :EOF
goto :ACT_%S%

:ACT_1
call "%IT_LIB%\ui.bat" :Header "%L_SYS_TITLE% / %L_SYS_1N%"
call "%IT_LIB%\info.bat" :Os
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_2
call "%IT_LIB%\ui.bat" :Header "%L_SYS_TITLE% / %L_SYS_2N%"
call "%IT_LIB%\info.bat" :Account
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_3
call "%IT_LIB%\ui.bat" :Header "%L_SYS_TITLE% / %L_SYS_3N%"
echo.
echo   %L_SYS_E_USER%	%USERPROFILE%
echo   %L_SYS_E_TEMP%	%TEMP%
echo   %L_SYS_E_ROOT%	%SystemRoot%
echo   %L_SYS_E_CMD%	%COMSPEC%
echo   %L_SYS_E_ARCH%	%PROCESSOR_ARCHITECTURE%
echo   %L_SYS_E_CPU%	%NUMBER_OF_PROCESSORS%%L_SYS_UNIT_CPU%
echo.
rem Count PATH entries: replace the separator with quoted gaps, then let
rem for count them. No external program, identical from XP to 11.
set "_P=%PATH%"
set "_PN=0"
for %%a in ("%_P:;=" "%") do set /a _PN+=1
echo   %C_DESC%%L_SYS_E_PATHN%%_PN%%C_RST%
echo.
echo   %C_DESC%%L_SYS_E_NOTE%%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

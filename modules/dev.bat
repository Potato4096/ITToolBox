@echo off
rem ================================================================
rem  modules\dev.bat - developer tools section
rem  Module contract: see the header of modules\system.bat.
rem  Must stay pure ASCII: see the encoding note in ITToolBox.bat.
rem ================================================================

set "IT_MENU_TITLE=%L_DV_TITLE%"
set "IT_MENU_HINT=%L_DV_HINT%"
set "IT_MENU_COUNT=3"

set "IT_MENU_1_NAME=%L_DV_1N%"
set "IT_MENU_1_DESC=%L_DV_1D%"
set "IT_MENU_2_NAME=%L_DV_2N%"
set "IT_MENU_2_DESC=%L_DV_2D%"
set "IT_MENU_3_NAME=%L_MAIN%"
set "IT_MENU_3_KEY=B"
set "IT_MENU_3_DESC="

:Main
call "%IT_LIB%\menu.bat" :Run
if /i "%IT_MENU_RESULT%"=="BACK" goto :EOF
set "S=%IT_MENU_SEL%"
if "%S%"=="3" goto :EOF
goto :ACT_%S%

:ACT_1
call "%IT_LIB%\ui.bat" :Header "%L_DV_TITLE% / %L_DV_1N%"
echo.
echo   %C_DESC%%L_DV_CP%%C_RST%
chcp
echo.
echo   %C_DESC%%L_DV_NOTE1%%C_RST%
echo   %C_DESC%%L_DV_NOTE2%%C_RST%
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_2
call "%IT_LIB%\ui.bat" :Header "%L_DV_TITLE% / %L_DV_2N%"
echo.
echo   %C_NAME%%L_DV_T1%%C_RST%
echo     %L_DV_C1%
echo     %L_DV_C2%
echo.
echo   %C_NAME%%L_DV_T2%%C_RST%
echo     %L_DV_C3%
echo     %L_DV_C4%
echo     %L_DV_C5%
echo.
echo   %C_NAME%%L_DV_T3%%C_RST%
echo     %L_DV_C6%
echo     %L_DV_C7%
echo     %L_DV_C8%
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main

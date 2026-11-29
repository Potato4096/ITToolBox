@echo off
rem ================================================================
rem  modules\network.bat - network tools section
rem  Module contract: see the header of modules\system.bat.
rem
rem  Parsing note: the runtime code page is 65001 and findstr cannot match
rem  non ASCII patterns there, so only ASCII markers are used. The IPv4
rem  lines are found by the literal "IPv4" that ipconfig prints in every
rem  language, and the default gateway is taken from the "0.0.0.0 0.0.0.0"
rem  row of route print, which is also language independent.
rem ================================================================

set "IT_MENU_TITLE=%L_NW_TITLE%"
set "IT_MENU_HINT=%L_NW_HINT%"

set "IT_MENU_COUNT=4"

set "IT_MENU_1_NAME=%L_NW_1N%"
set "IT_MENU_1_DESC=%L_NW_1D%"
set "IT_MENU_2_NAME=%L_NW_2N%"
set "IT_MENU_2_DESC=%L_NW_2D%"
set "IT_MENU_3_NAME=%L_NW_3N%"
set "IT_MENU_3_DESC=%L_NW_3D%"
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
call "%IT_LIB%\ui.bat" :Header "%L_NW_TITLE% / %L_NW_1N%"
echo.
echo   %C_NAME%%L_NW_IP4%%C_RST%
echo.
for /f "tokens=*" %%l in ('ipconfig ^| findstr /c:"IPv4"') do echo   %%l
echo.
echo   %C_NAME%%L_NW_GW%%C_RST%
echo.
call :Gateway
echo.
echo   %C_NAME%%L_NW_MAC%%C_RST%
echo.
getmac /nh /fo table
echo.
echo   %C_DESC%%L_NW_NOTE%%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

rem ------------------------------------------------------------ gateway
rem The default route row of route print is always
rem    0.0.0.0  0.0.0.0  <gateway>  <iface>  <metric>
rem which is pure ASCII and identical on every language.
:Gateway
set "_GW=0"
for /f "tokens=1,2,3" %%a in ('route print 2^>nul') do if "%%a"=="0.0.0.0" if "%%b"=="0.0.0.0" call :GatewayHit "%%c"
if "%_GW%"=="0" echo   %L_NA%
exit /b 0

:GatewayHit
echo   %~1
set "_GW=1"
exit /b 0

:ACT_2
call "%IT_LIB%\ui.bat" :Header "%L_NW_TITLE% / %L_NW_2N%"
echo.
echo   %C_DESC%%L_NW_HOSTT%%C_RST%
echo.
set "HOST="
set /p "HOST=  %L_NW_HOST%"
if not defined HOST goto :Main
echo.
ping -n 4 %HOST%
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_3
call "%IT_LIB%\ui.bat" :Header "%L_NW_TITLE% / %L_NW_3N%"
call "%IT_LIB%\core.bat" :NotReady
goto :Main

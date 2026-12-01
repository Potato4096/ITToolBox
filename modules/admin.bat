@echo off
rem ================================================================
rem  modules\admin.bat - advanced section
rem  Module contract: see the header of modules\system.bat.
rem
rem  What lives here: the entrances to a higher identity - a console for the
rem  administrator, one command for SYSTEM and for TrustedInstaller - plus
rem  the page that shows what this machine can actually do.
rem  The section deliberately holds no elevation logic of its own - every
rem  entrance is one call into lib\elevate.bat, which consults lib\env.bat
rem  and picks the method. Changing a method therefore never touches the
rem  interface.
rem
rem  Availability is not hidden: an entry that cannot work on this machine
rem  still appears, and explains itself when opened. Hiding it would leave
rem  a teacher wondering whether the toolbox is broken or the machine is.
rem
rem  Return codes used by the entrants:
rem    0 opened   1 failed or cancelled   2 not available here
rem
rem  Must stay pure ASCII: see the encoding note in ITToolBox.bat.
rem ================================================================

set "IT_MENU_TITLE=%L_AD_TITLE%"
set "IT_MENU_HINT=%L_AD_HINT%"

set "IT_MENU_COUNT=5"

set "IT_MENU_1_NAME=%L_AD_1N%"
set "IT_MENU_1_DESC=%L_AD_1D%"
set "IT_MENU_2_NAME=%L_AD_2N%"
set "IT_MENU_2_DESC=%L_AD_2D%"
set "IT_MENU_3_NAME=%L_AD_3N%"
set "IT_MENU_3_DESC=%L_AD_3D%"
set "IT_MENU_4_NAME=%L_AD_4N%"
set "IT_MENU_4_DESC=%L_AD_4D%"
set "IT_MENU_5_NAME=%L_MAIN%"
set "IT_MENU_5_KEY=B"
set "IT_MENU_5_GROUP=1"
set "IT_MENU_5_DESC="

if not defined IT_NT5 call "%IT_LIB%\os.bat" :Init
call "%IT_LIB%\env.bat" :Init
call "%IT_LIB%\env.bat" :Probe
call "%IT_LIB%\env.bat" :Pick

:Main
call "%IT_LIB%\menu.bat" :Run
if /i "%IT_MENU_RESULT%"=="BACK" goto :EOF
set "S=%IT_MENU_SEL%"
if "%S%"=="5" goto :EOF
goto :ACT_%S%

rem ================================================================ 1
:ACT_1
call "%IT_LIB%\ui.bat" :Header "%L_AD_TITLE% / %L_AD_1N%"
echo.
call "%IT_LIB%\elevate.bat" :RunAsAdmin
if errorlevel 2 goto :NoWay
if errorlevel 1 goto :Fail
echo   %C_OK%%L_AD_OPEN%%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

rem ================================================================ 2-3
:ACT_2
call "%IT_LIB%\ui.bat" :Header "%L_AD_TITLE% / %L_AD_2N%"
echo.
echo   %C_DESC%%L_AD_2D%%C_RST%
if not defined IT_ADV_CWD set "IT_ADV_CWD=%CD%"
echo.
echo   %C_NAME%%L_AD_CMD_DIR%%C_RST% %IT_ADV_CWD%
echo   %C_DESC%%L_AD_CMD_TIP%%C_RST%
echo.
set "IT_L_CMD="
set /p "IT_L_CMD=  > "
if not defined IT_L_CMD set "IT_L_CMD=whoami /user"
set "IT_ELEV_CMD=%IT_L_CMD%"
echo.
call "%IT_LIB%\elevate.bat" :RunAsSystem
if errorlevel 2 goto :NoWay
if errorlevel 1 goto :Fail
echo.
echo   %C_OK%%L_AD_DONE%%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_3
call "%IT_LIB%\ui.bat" :Header "%L_AD_TITLE% / %L_AD_3N%"
echo.
call "%IT_LIB%\elevate.bat" :RunAsTI
if errorlevel 2 goto :NoWay
if errorlevel 1 goto :Fail
echo   %C_OK%%L_AD_OPEN%%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

rem ================================================================ 4
:ACT_4
call "%IT_LIB%\ui.bat" :Header "%L_AD_TITLE% / %L_AD_4N%"
echo.
echo   %C_NAME%%L_AD_E_OS%%C_RST%
echo     Windows %IT_OS_NAME%  (%IT_OS_VER% ^| %IT_OS_MAJOR%.%IT_OS_MINOR%.%IT_OS_BUILD%)
echo.
echo   %C_NAME%%L_AD_E_ME%%C_RST%
echo     %IT_ADMIN_TAG%
echo.
echo   %C_NAME%%L_AD_E_PS%%C_RST%
if "%IT_ENV_PSOK%"=="1" echo     %IT_ENV_PSVER%  ^|  %L_AD_E_LM% %IT_ENV_PSLANG%
if not "%IT_ENV_PSOK%"=="1" echo     %L_AD_V_NO%
echo.
echo   %C_NAME%%L_AD_E_TI%%C_RST%
if "%IT_ENV_TI%"=="1" echo     %L_AD_V_YES%
if not "%IT_ENV_TI%"=="1" echo     %L_AD_V_NO%
echo.
call "%IT_LIB%\ui.bat" :Bar
echo.
echo   %C_DESC%%L_AD_E_ADM%%C_RST%
if "%IT_ENV_ADM%"=="ps" echo     %L_AD_M_PS%
if not "%IT_ENV_ADM%"=="ps" echo     %L_AD_M_VBS%
echo.
echo   %C_DESC%%L_AD_E_SYS%%C_RST%
if "%IT_ENV_SYS%"=="schtasks" echo     %L_AD_M_SCH%
if "%IT_ENV_SYS%"=="at" echo     %L_AD_M_AT%
if "%IT_ENV_SYS%"=="none" echo     %L_AD_M_NONE%
echo.
echo   %C_DESC%%L_AD_E_TIM%%C_RST%
if "%IT_ENV_TIM%"=="ps" echo     %L_AD_M_TI%
if "%IT_ENV_TIM%"=="none" echo     %L_AD_M_NONE%
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main

rem ---------------------------------------------------------------- pages
rem "Not available" is a different answer from "it failed", and for the
rem TrustedInstaller entry the reason matters: a machine older than Vista
rem has no such service at all, while a locked down machine has one but
rem forbids the route to it.
:NoWay
call "%IT_LIB%\ui.bat" :Header "%L_AD_TITLE%"
echo.
if not "%S%"=="3" goto :NoWaySys
if "%IT_ENV_TI%"=="1" goto :NoWayPS
echo   %C_ERR%%L_AD_NOTI%%C_RST%
goto :NoWayEnd
:NoWayPS
echo   %C_ERR%%L_AD_NOP%%C_RST%
goto :NoWayEnd
:NoWaySys
echo   %C_ERR%%L_AD_NOSYS%%C_RST%
:NoWayEnd
call "%IT_LIB%\core.bat" :Wait
goto :Main

:Fail
echo.
echo   %C_ERR%%L_AD_FAIL%%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

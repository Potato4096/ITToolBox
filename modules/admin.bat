@echo off
rem ================================================================
rem  modules\admin.bat - advanced section
rem  Module contract: see the header of modules\system.bat.
rem
rem  What lives here: the entrances to a higher identity plus a page that
rem  shows what this machine has. The section holds no elevation logic of
rem  its own - every entrance is one call into lib\elevate.bat, which owns
rem  the whole jump. That is why the elevation layer could be emptied
rem  without touching this file's structure: only the TrustedInstaller
rem  entry left, because it lived entirely inside the removed engines.
rem
rem  Return codes used by the entrants:
rem    0 opened   1 failed or cancelled   2 not available here
rem
rem  Must stay pure ASCII: see the encoding note in ITToolBox.bat.
rem ================================================================

set "IT_MENU_TITLE=%L_AD_TITLE%"
set "IT_MENU_HINT=%L_AD_HINT%"

set "IT_MENU_COUNT=4"

set "IT_MENU_1_NAME=%L_AD_1N%"
set "IT_MENU_1_DESC=%L_AD_1D%"
set "IT_MENU_2_NAME=%L_AD_2N%"
set "IT_MENU_2_DESC=%L_AD_2D%"
set "IT_MENU_3_NAME=%L_AD_3N%"
set "IT_MENU_3_DESC=%L_AD_3D%"
set "IT_MENU_4_NAME=%L_MAIN%"
set "IT_MENU_4_KEY=B"
set "IT_MENU_4_GROUP=1"
set "IT_MENU_4_DESC="

if not defined IT_NT5 call "%IT_LIB%\os.bat" :Init
call "%IT_LIB%\env.bat" :Init
call "%IT_LIB%\env.bat" :Probe

:Main
call "%IT_LIB%\menu.bat" :Run
if /i "%IT_MENU_RESULT%"=="BACK" goto :EOF
set "S=%IT_MENU_SEL%"
if "%S%"=="4" goto :EOF
goto :ACT_%S%

rem ================================================================ 1
:ACT_1
call "%IT_LIB%\ui.bat" :Header "%L_AD_TITLE% / %L_AD_1N%"
echo.
call "%IT_LIB%\elevate.bat" :RunAsAdmin
rem 1223 first: "if errorlevel N" means "N or more", so the cancelled case
rem would otherwise be caught by the 2 below and be reported as a machine
rem that cannot elevate at all.
if errorlevel 1223 goto :Cancel
if errorlevel 2 goto :NoWay
if errorlevel 1 goto :Fail
echo   %C_OK%%L_AD_OPEN%%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

rem ================================================================ 2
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
echo   %C_DESC%%L_AD_SYS_RUN%%C_RST%
call "%IT_LIB%\elevate.bat" :RunAsSystem
if errorlevel 2 goto :NoWay
if errorlevel 1 goto :Fail
echo.
rem No exit code means the task outlived the wait and the elevation layer
rem has already said so; printing "finished" here would contradict it.
if defined IT_SYS_CODE echo   %C_OK%%L_AD_DONE%%C_RST%   %L_AD_RC% %IT_SYS_CODE%
call "%IT_LIB%\core.bat" :Wait
goto :Main

rem ================================================================ 3
:ACT_3
call "%IT_LIB%\ui.bat" :Header "%L_AD_TITLE% / %L_AD_3N%"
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
call "%IT_LIB%\core.bat" :Wait
goto :Main

rem ---------------------------------------------------------------- pages
rem "Not available" is a different answer from "it failed": one says this
rem machine cannot do it at all, the other says the attempt was refused.
:NoWay
call "%IT_LIB%\ui.bat" :Header "%L_AD_TITLE%"
echo.
echo   %C_ERR%%L_AD_NOSYS%%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

:Fail
echo.
echo   %C_ERR%%L_AD_FAIL%%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

:Cancel
echo.
echo   %C_WARN%%L_EL_CANCEL%%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

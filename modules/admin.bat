@echo off
rem ================================================================
rem  modules\admin.bat - advanced section
rem  Module contract: see the header of modules\system.bat.
rem
rem  What lives here: the entrances to higher identities plus a page that
rem  shows what this machine has. There is no elevation logic in this file:
rem  every entrance is one call into lib\elevate.bat, which owns the jump.
rem
rem  The two basic methods in lib\elevate.bat are "run a command as
rem  administrator" and "run a command as SYSTEM". This menu wraps them:
rem
rem    1  administrator command prompt  :RunAsAdmin, UI=1, cmd.exe
rem    2  SYSTEM command prompt         :SysCustom with cmd.exe
rem    3  SYSTEM custom program         :SysCustom with the typed program
rem    4  TrustedInstaller prompt       TI notice, then :SysCustom with
rem                                     lib\elevate-ti.ps1 as the script
rem    5  elevation self-check
rem
rem  :SysCustom is the "SYSTEM custom program" flow: it calls :RunAsSystem
rem  with IT_ELEV_UI=1, so the custom command runs under SYSTEM and its
rem  interface is pulled onto the current user's desktop. Entries 2 and 4
rem  reuse it with a preset command - entry 2 passes cmd.exe, entry 4
rem  passes the custom TI elevation script. TrustedInstaller is therefore
rem  not a separate elevation entry: only its first warning page stays in
rem  lib\elevate.bat (:TIConfirm), because the SYSTEM warning follows it
rem  inside :RunAsSystem.
rem
rem  Return codes used by the entrants:
rem    0 opened   1 failed   2 not available here   1223 the user cancelled
rem 1223 is handled first and separately: a dismissed prompt is not a
rem machine that cannot elevate, it is an answer.
rem
rem  Must stay pure ASCII: see the encoding note in ITToolBox.bat.
rem ================================================================

set "IT_MENU_TITLE=%L_AD_TITLE%"
set "IT_MENU_HINT=%L_AD_HINT%"

set "IT_MENU_COUNT=6"

set "IT_MENU_1_NAME=%L_AD_1N%"
set "IT_MENU_1_DESC=%L_AD_1D%"
set "IT_MENU_2_NAME=%L_AD_2N%"
set "IT_MENU_2_DESC=%L_AD_2D%"
set "IT_MENU_3_NAME=%L_AD_3N%"
set "IT_MENU_3_DESC=%L_AD_3D%"
set "IT_MENU_4_NAME=%L_AD_4N%"
set "IT_MENU_4_DESC=%L_AD_4D%"
set "IT_MENU_5_NAME=%L_AD_5N%"
set "IT_MENU_5_DESC=%L_AD_5D%"
set "IT_MENU_6_NAME=%L_MAIN%"
set "IT_MENU_6_KEY=B"
set "IT_MENU_6_GROUP=1"
set "IT_MENU_6_DESC="

if not defined IT_NT5 call "%IT_LIB%\os.bat" :Init
call "%IT_LIB%\env.bat" :Init
call "%IT_LIB%\env.bat" :Probe

:Main
call "%IT_LIB%\menu.bat" :Run
if /i "%IT_MENU_RESULT%"=="BACK" goto :EOF
set "S=%IT_MENU_SEL%"
if "%S%"=="6" goto :EOF
goto :ACT_%S%

rem ================================================================ 1
rem Administrator command prompt: the admin method with the interface
rem option on, command cmd.exe.
:ACT_1
call "%IT_LIB%\ui.bat" :Header "%L_AD_TITLE% / %L_AD_1N%"
echo.
echo   %C_DESC%%L_AD_1D%%C_RST%
if not "%IT_ADMIN%"=="1" echo   %C_WARN%%L_AD_WILLELEV%%C_RST%
echo.
set "IT_ELEV_CMD=cmd.exe"
set "IT_ELEV_UI=1"
call "%IT_LIB%\elevate.bat" :RunAsAdmin
set "RC=%errorlevel%"
set "IT_ELEV_UI="
set "IT_ELEV_CMD="
if "%RC%"=="1223" goto :Cancel
if "%RC%"=="2" goto :NoWay
if not "%RC%"=="0" goto :Fail
echo   %C_OK%%L_AD_OPEN%%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

rem ================================================================ 2
rem SYSTEM command prompt: the SYSTEM custom-program flow, preset to cmd.
:ACT_2
call "%IT_LIB%\ui.bat" :Header "%L_AD_TITLE% / %L_AD_2N%"
echo.
if "%IT_ENV_SAFE%"=="1" goto :SafeMode
if not "%IT_ENV_PS%"=="1" goto :NoPs
if not exist "%IT_LIB%\elevate-ui.ps1" goto :NoPs
echo   %C_DESC%%L_AD_2D%%C_RST%
if not "%IT_ADMIN%"=="1" echo   %C_WARN%%L_AD_WILLELEV%%C_RST%
echo.
set "IT_AD_APP=cmd.exe"
call :SysCustom
set "RC=%errorlevel%"
if "%RC%"=="1223" goto :Cancel
if "%RC%"=="2" goto :NoWay
if "%RC%"=="3" goto :BadApp
if not "%RC%"=="0" goto :Fail
echo.
echo   %C_OK%%L_AD_DESK_OK%%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

rem ================================================================ 3
rem SYSTEM custom program: ask for a program (or script) and run it with
rem SYSTEM through the UI path.
:ACT_3
call "%IT_LIB%\ui.bat" :Header "%L_AD_TITLE% / %L_AD_3N%"
echo.
if "%IT_ENV_SAFE%"=="1" goto :SafeMode
if not "%IT_ENV_PS%"=="1" goto :NoPs
if not exist "%IT_LIB%\elevate-ui.ps1" goto :NoPs
echo   %C_DESC%%L_AD_3D%%C_RST%
if not "%IT_ADMIN%"=="1" echo   %C_WARN%%L_AD_WILLELEV%%C_RST%
set "IT_DESK_APP="
if defined IT_AD_APPIN set "IT_DESK_APP=!IT_AD_APPIN!"
if not defined IT_DESK_APP goto :ACT_3_Ask
goto :ACT_3_Go
:ACT_3_Ask
echo.
<nul set /p "=%L_AD_3PROG% "
set /p "IT_DESK_APP="
:ACT_3_Go
if not defined IT_DESK_APP set "IT_DESK_APP=cmd.exe"
set "IT_AD_APP=!IT_DESK_APP!"
call :SysCustom
set "RC=%errorlevel%"
if "%RC%"=="1223" goto :Cancel
if "%RC%"=="2" goto :NoWay
if "%RC%"=="3" goto :BadApp
if not "%RC%"=="0" goto :Fail
echo.
echo   %C_OK%%L_AD_DESK_OK%%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

rem ================================================================ 4
rem TrustedInstaller prompt: its own notice first, then the SAME SYSTEM
rem custom-program flow with lib\elevate-ti.ps1 as the script to start
rem (UI mode, like entry 3). The SYSTEM warning follows inside
rem :RunAsSystem - two accounts, two pages, two answers.
:ACT_4
call "%IT_LIB%\ui.bat" :Header "%L_AD_TITLE% / %L_AD_4N%"
echo.
if "%IT_ENV_SAFE%"=="1" goto :SafeMode
echo   %C_DESC%%L_AD_4D%%C_RST%
if not "%IT_ADMIN%"=="1" echo   %C_WARN%%L_AD_WILLELEV%%C_RST%
if "%IT_NT5%"=="1" goto :NoTI
if not "%IT_ENV_TI%"=="1" goto :NoTI
if not "%IT_ENV_PS%"=="1" goto :NoPs
if not exist "%IT_LIB%\elevate-ui.ps1" goto :NoPs
if not exist "%IT_LIB%\elevate-ti.ps1" goto :NoPs
set "IT_AD_APP=%IT_LIB%\elevate-ti.ps1"
set "IT_ELEV_CMD=%IT_AD_APP%"
call "%IT_LIB%\elevate.bat" :TIConfirm
set "RC=%errorlevel%"
if not "%RC%"=="0" goto :Cancel
call :SysCustom
set "RC=%errorlevel%"
if "%RC%"=="1223" goto :Cancel
if "%RC%"=="2" goto :NoWay
if "%RC%"=="3" goto :BadApp
if not "%RC%"=="0" goto :Fail
echo.
echo   %C_OK%%L_AD_TI_OK%%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

rem ================================================================ 5
:ACT_5
call "%IT_LIB%\ui.bat" :Header "%L_AD_TITLE% / %L_AD_5N%"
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

rem ---------------------------------------------------------------- shared
rem SYSTEM custom program: hand IT_AD_APP to the SYSTEM method with the
rem interface option, so the command runs as SYSTEM and its window lands on
rem the current user's desktop. Shared by entries 2, 3 and 4.
rem
rem The program text is checked for shell syntax characters first: double
rem quote, bang, percent, ampersand, pipe, angle brackets and caret. Spaces,
rem parentheses and non-ASCII path names are fine. PowerShell reads the
rem value from the environment, so cmd never parses it; elevate-ui.ps1
rem repeats the same test.
rem
rem Answers: 0 ok, 1 failed, 2 not available (no PowerShell/launcher),
rem 3 bad program text, 1223 cancelled by the SYSTEM notice.
:SysCustom
if not "%IT_ENV_PS%"=="1" exit /b 2
if not exist "%IT_LIB%\elevate-ui.ps1" exit /b 2
if not defined IT_AD_APP set "IT_AD_APP=cmd.exe"
set "IT_ELEV_CMD=!IT_AD_APP!"
"%IT_ENV_PSX%" -NoProfile -ExecutionPolicy Bypass -Command "if ($env:IT_ELEV_CMD.IndexOfAny([char[]](34,33,37,38,124,60,62,94)) -ge 0) { exit 1 }" >nul 2>&1
if errorlevel 1 goto :SysCustomBad
set "IT_ELEV_UI=1"
call "%IT_LIB%\elevate.bat" :RunAsSystem
set "RC=%errorlevel%"
set "IT_ELEV_UI="
set "IT_ELEV_CMD="
exit /b %RC%

:SysCustomBad
set "IT_ELEV_CMD="
exit /b 3

rem Safe mode: the scheduler is not running, so SYSTEM and TrustedInstaller
rem cannot be reached at all. Say that here, before any warning or prompt.
:SafeMode
echo.
echo   %C_WARN%%L_AD_SAFE1%%C_RST%
echo   %L_AD_SAFE2%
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

:NoPs
echo.
echo   %C_ERR%%L_AD_NOPS%%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

:BadApp
echo.
echo   %C_ERR%%L_AD_3BAD%%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

rem Two shapes of "cannot do it", and the difference matters: on 5.x the
rem account does not exist in Windows at all, on a newer machine the
rem component was stripped out of the image.
:NoTI
call "%IT_LIB%\ui.bat" :Header "%L_AD_TITLE%"
echo.
if "%IT_NT5%"=="1" echo   %C_ERR%%L_AD_TI_NT5%%C_RST%
if not "%IT_NT5%"=="1" echo   %C_ERR%%L_AD_TI_NOSVC%%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

:Cancel
echo.
echo   %C_WARN%%L_EL_CANCEL%%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

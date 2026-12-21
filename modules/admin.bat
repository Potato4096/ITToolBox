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
rem  entry left, because it lived entirely inside the removed engines. It
rem  is back now as an entry of its own - the account it names, the answer
rem  XP needs and the warning it deserves all live beside the jump.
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
:ACT_1
call "%IT_LIB%\ui.bat" :Header "%L_AD_TITLE% / %L_AD_1N%"
echo.
rem A console with nothing to run in it. :RunAsSystem sets IT_ELEV_JOB when
rem it has to borrow this entrance, and a value left behind here would open
rem the new console straight into the advanced section.
set "IT_ELEV_JOB="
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
if "%IT_ENV_SAFE%"=="1" goto :SafeMode
echo   %C_DESC%%L_AD_2D%%C_RST%
if not "%IT_ADMIN%"=="1" echo   %C_WARN%%L_AD_WILLELEV%%C_RST%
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
rem 1223 first, then 4, then the ordinary failures: "if errorlevel N" means
rem "N or more", so each of the specific answers has to be caught before the
rem generic one below it can swallow it.
if errorlevel 1223 goto :Cancel
if errorlevel 2 goto :NoWay
if errorlevel 1 goto :Fail
echo.
echo   %C_OK%%L_AD_DONE%%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

rem ================================================================ 3
:ACT_3
call "%IT_LIB%\ui.bat" :Header "%L_AD_TITLE% / %L_AD_3N%"
echo.
if "%IT_ENV_SAFE%"=="1" goto :SafeMode
echo   %C_DESC%%L_AD_3D%%C_RST%
if not "%IT_ADMIN%"=="1" echo   %C_WARN%%L_AD_WILLELEV%%C_RST%
rem A program as SYSTEM on this desktop: the same jump as entry 2, and the
rem only thing that differs is the command. A task hands out the SYSTEM
rem token but runs it in session 0, where nothing has a screen, so the
rem command is lib\elevate-desktop.ps1: it asks lib\elevate-token.ps1 for
rem this process's token, then moves a copy of it onto the user's session.
rem
rem The program is asked for here; direct Enter keeps cmd.exe, and the
rem script decides how to start it (path with spaces, name on PATH, or a
rem command with arguments). Both paths are quoted: the command travels as
rem one line inside the runner file, where a quote costs nothing. Nothing
rem here has to survive /tr's parse any more, so a project folder with a
rem space in it is not a case to refuse - it just works.
set "IT_DESK_FILE=%IT_LIB%\elevate-desktop.ps1"
if not "%IT_ENV_PS%"=="1" goto :NoPs
if not exist "%IT_DESK_FILE%" goto :NoPs

rem The answer is about to travel inside a quoted PowerShell argument and
rem then inside the runner file, so shell syntax characters cannot come
rem along: double quote, bang, percent, ampersand, pipe, angle brackets
rem and caret. Spaces, parentheses and non-ASCII path names are fine.
rem PowerShell does the check and reads the answer from the environment,
rem so cmd never parses the answer; the script repeats the same test.
set "IT_DESK_APP="
if defined IT_AD_APPIN set "IT_DESK_APP=!IT_AD_APPIN!"
if not defined IT_DESK_APP goto :ACT_3_Ask
goto :ACT_3_Check
:ACT_3_Ask
echo.
<nul set /p "=%L_AD_3PROG% "
set /p "IT_DESK_APP="
:ACT_3_Check
if not defined IT_DESK_APP set "IT_DESK_APP=cmd.exe"
"%IT_ENV_PSX%" -NoProfile -ExecutionPolicy Bypass -Command "if ($env:IT_DESK_APP.IndexOfAny([char[]](34,33,37,38,124,60,62,94)) -ge 0) { exit 1 }" >nul 2>&1
if errorlevel 1 goto :BadApp
echo.
rem Delayed expansion pastes the answer in after the line has been parsed:
rem a space or parenthesis inside it is text, not syntax.
set "IT_ELEV_CMD="!IT_ENV_PSX!" -NoProfile -ExecutionPolicy Bypass -File "!IT_DESK_FILE!" -Account self -App "!IT_DESK_APP!""
call "%IT_LIB%\elevate.bat" :RunAsSystem
if errorlevel 1223 goto :Cancel
if errorlevel 2 goto :NoWay
if errorlevel 1 goto :Fail
echo.
echo   %C_OK%%L_AD_DESK_OK%%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

rem ================================================================ 4
:ACT_4
call "%IT_LIB%\ui.bat" :Header "%L_AD_TITLE% / %L_AD_4N%"
echo.
if "%IT_ENV_SAFE%"=="1" goto :SafeMode
echo   %C_DESC%%L_AD_4D%%C_RST%
if not "%IT_ADMIN%"=="1" echo   %C_WARN%%L_AD_WILLELEV%%C_RST%
echo.
rem Nothing to type here: this entry opens a console, it does not run a
rem command, so unlike entries 2 and 3 there is no command line to build.
rem Everything else - the two warnings in a row, the answers for XP and for a
rem machine without the component, the script that copies the token - is
rem lib\elevate.bat :RunAsTrustedInstaller's.
call "%IT_LIB%\elevate.bat" :RunAsTrustedInstaller
if errorlevel 1223 goto :Cancel
if errorlevel 2 goto :NoTI
if errorlevel 1 goto :Fail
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

rem Safe mode: the scheduler is not running, so SYSTEM and TrustedInstaller
rem cannot be reached at all. Say that here, before any warning or prompt,
rem instead of letting schtasks fail with its RPC 1707 wording ("the network
rem address is invalid"), which reads like the tool wants a network.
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
rem component was stripped out of the image. Saying the wrong one sends the
rem reader looking for a service that was never there.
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

@echo off
rem ================================================================
rem  modules\quick.bat - quick launch section
rem  Module contract: see the header of modules\system.bat.
rem
rem  Entries a teacher reaches for constantly, one key each: Explorer,
rem  Task Manager, a command prompt already sitting in the current folder,
rem  Control Panel, Notepad, Paint, Calculator, plus a free path field for
rem  anything else. The last entry is the emergency one: it takes the
rem  machine down with a real bugcheck.
rem
rem  Every launch is written out in full instead of going through a shared
rem  subroutine. A "call :label" here was measured to fail on the second
rem  call in a row with "batch label not found", and a jump table is not
rem  worth that risk for eight one line actions.
rem
rem  Bluescreen mechanics: ending a critical process makes the kernel
rem  crash at once - wininit on Vista and later, smss on XP. Nothing is
rem  written to the registry, so the machine boots normally afterwards,
rem  which is why this is preferred over the CrashOnCtrlScroll key: that
rem  one needs a reboot before it arms itself and only fires on a PS/2
rem  style keyboard.
rem
rem  A bugcheck discards unsaved work, so the page asks first, then waits
rem  three seconds while announcing it; Ctrl+C still cancels.
rem
rem  Test hooks (never set in normal use):
rem    IT_QUICK_DRYRUN=1   print what would be launched, launch nothing
rem    IT_QUICK_CONFIRM=Y  answer the bluescreen question for the harness
rem    IT_QUICK_PATH=...   answer the path prompt for the harness
rem
rem  Must stay pure ASCII: see the encoding note in ITToolBox.bat.
rem ================================================================

set "IT_MENU_TITLE=%L_QA_TITLE%"
set "IT_MENU_HINT=%L_QA_HINT%"

set "IT_MENU_COUNT=10"

set "IT_MENU_1_NAME=%L_QA_1N%"
set "IT_MENU_1_DESC=%L_QA_1D%"
set "IT_MENU_2_NAME=%L_QA_2N%"
set "IT_MENU_2_DESC=%L_QA_2D%"
set "IT_MENU_3_NAME=%L_QA_3N%"
set "IT_MENU_3_DESC=%L_QA_3D%"
set "IT_MENU_4_NAME=%L_QA_4N%"
set "IT_MENU_4_DESC=%L_QA_4D%"
set "IT_MENU_5_NAME=%L_QA_5N%"
set "IT_MENU_5_DESC=%L_QA_5D%"
set "IT_MENU_6_NAME=%L_QA_6N%"
set "IT_MENU_6_DESC=%L_QA_6D%"
set "IT_MENU_7_NAME=%L_QA_7N%"
set "IT_MENU_7_DESC=%L_QA_7D%"
set "IT_MENU_8_NAME=%L_QA_8N%"
set "IT_MENU_8_DESC=%L_QA_8D%"
set "IT_MENU_9_NAME=%L_QA_9N%"
set "IT_MENU_9_DESC=%L_QA_9D%"
set "IT_MENU_10_NAME=%L_MAIN%"
set "IT_MENU_10_KEY=B"
set "IT_MENU_10_GROUP=1"
set "IT_MENU_10_DESC="

if not defined IT_NT5 call "%IT_LIB%\os.bat" :Init

:Main
call "%IT_LIB%\menu.bat" :Run
if /i "%IT_MENU_RESULT%"=="BACK" goto :EOF
set "S=%IT_MENU_SEL%"
if "%S%"=="10" goto :EOF
goto :ACT_%S%

rem ================================================================ 1-7
rem Plain launches, one block each. No confirmation and no return page:
rem the program is already running, so the menu just comes back.
rem The dry run line comes first in every block and is skipped in a
rem normal run, which keeps the switch out of the way of the real path.

:ACT_1
if defined IT_QUICK_DRYRUN echo   start "" explorer.exe "%CD%"
if defined IT_QUICK_DRYRUN goto :Main
start "" explorer.exe "%CD%"
goto :Main

:ACT_2
if defined IT_QUICK_DRYRUN echo   start "" taskmgr.exe
if defined IT_QUICK_DRYRUN goto :Main
start "" taskmgr.exe
goto :Main

:ACT_3
rem /k keeps the window open and cd /d makes it land in the folder the
rem toolbox was started from, which is where the files being worked on are.
if defined IT_QUICK_DRYRUN echo   start "" cmd.exe /k cd /d "%CD%"
if defined IT_QUICK_DRYRUN goto :Main
start "" cmd.exe /k cd /d "%CD%"
goto :Main

:ACT_4
if defined IT_QUICK_DRYRUN echo   start "" control.exe
if defined IT_QUICK_DRYRUN goto :Main
start "" control.exe
goto :Main

:ACT_5
if defined IT_QUICK_DRYRUN echo   start "" notepad.exe
if defined IT_QUICK_DRYRUN goto :Main
start "" notepad.exe
goto :Main

:ACT_6
if defined IT_QUICK_DRYRUN echo   start "" mspaint.exe
if defined IT_QUICK_DRYRUN goto :Main
start "" mspaint.exe
goto :Main

:ACT_7
if defined IT_QUICK_DRYRUN echo   start "" calc.exe
if defined IT_QUICK_DRYRUN goto :Main
start "" calc.exe
goto :Main

rem ================================================================ 8
rem Free path field. Whatever is typed is started as one program, so a
rem path with spaces works; surrounding quotes are stripped because a
rem path copied from Explorer's address bar arrives with them.

:ACT_8
call "%IT_LIB%\ui.bat" :Header "%L_QA_TITLE% / %L_QA_8N%"
echo.
echo   %C_DESC%%L_QA_APP_ASK%%C_RST%
echo.
set "APP="
if defined IT_QUICK_PATH set "APP=!IT_QUICK_PATH!"
if not defined IT_QUICK_PATH set /p "APP=  > "
if not defined APP goto :Main
set "APP=!APP:"=!"
if not defined APP goto :Main
echo.
echo   %C_OK%%L_QA_APP_RUN% !APP!%C_RST%
if defined IT_QUICK_DRYRUN echo   start "" "!APP!"
if defined IT_QUICK_DRYRUN goto :Main
start "" "!APP!"
goto :Main

rem ================================================================ 9
rem Bluescreen. The confirmation is typed, not a single key: this is the
rem only action in the toolbox that cannot be undone.

:ACT_9
call "%IT_LIB%\ui.bat" :Header "%L_QA_TITLE% / %L_QA_9N%"
echo.
echo   %C_ERR%%L_QA_BS_W1%%C_RST%
echo   %C_DESC%%L_QA_BS_W2%%C_RST%
echo.
set "OK="
if defined IT_QUICK_CONFIRM set "OK=%IT_QUICK_CONFIRM%"
if not defined IT_QUICK_CONFIRM set /p "OK=  %L_QA_BS_ASK%: "
if /i not "!OK!"=="Y" goto :ACT_9_Cancel

echo.
echo   %C_WARN%%L_QA_BS_NOW%%C_RST%

rem smss exists on every NT version, wininit only from Vista on. The two
rem are joined so a locked down wininit still falls through to smss.
if "%IT_NT5%"=="1" goto :ACT_9_XP
set "IT_ELEV_CMD=taskkill /F /IM wininit.exe & taskkill /F /IM smss.exe"
goto :ACT_9_Go
:ACT_9_XP
set "IT_ELEV_CMD=taskkill /F /IM smss.exe"

:ACT_9_Go
if defined IT_QUICK_DRYRUN goto :ACT_9_Dry
rem Three seconds of local pings: no dependency on timeout.exe (absent on
rem XP) and Ctrl+C still interrupts it.
ping -n 4 127.0.0.1 >nul 2>&1
call "%IT_LIB%\elevate.bat" :RunElevated
if errorlevel 1 goto :ACT_9_Fail
rem Reaching this line means the kernel did not bugcheck.
goto :ACT_9_Fail

:ACT_9_Dry
rem Delayed expansion on purpose: the command holds a "&", and %VAR% would
rem let cmd split the echoed line into a second command that really runs.
echo   !IT_ELEV_CMD!
goto :Main

:ACT_9_Fail
echo.
echo   %C_WARN%%L_QA_BS_FAIL%%C_RST%
echo   %C_DESC%%L_QA_BS_FAIL2%%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_9_Cancel
echo.
echo   %C_DESC%%L_CANCELED%%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

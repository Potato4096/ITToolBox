@echo off
rem ================================================================
rem  modules\power.bat - power management section
rem
rem  Design premise: this machine may be in the middle of a lesson, so a
rem  stray shutdown is a classroom accident. Hence the rule here is
rem  "do nothing by default": every irreversible action is asked through
rem  choice, the timeout cancels, and only an explicit Y runs it. Harmless
rem  actions such as locking the screen or reading capabilities run directly.
rem  Shutdown and restart additionally get a 3 second delay, so shutdown /a
rem  can still take them back.
rem
rem  Privileges: shutdown / restart / log off / lock / sleep need no admin
rem  and always run in place, so a lesson never stalls on a UAC prompt. Only
rem  "restart into firmware settings" and "enable hibernation" need admin,
rem  and only those two call lib\elevate.bat :RunElevated.
rem
rem  Version differences (see the header of lib\power.bat):
rem    XP / 2003     shutdown knows only -s -r -l, no /h and no /a
rem    Vista and up  shutdown knows /s /r /l /h, powercfg has /a
rem    Win10 1703+   adds shutdown /r /fw (restart into firmware settings)
rem
rem  Module contract: see the header of modules\system.bat.
rem ================================================================

set "IT_MENU_TITLE=%L_PW_TITLE%"
set "IT_MENU_HINT=%L_PW_HINT%"

set "IT_MENU_COUNT=9"

set "IT_MENU_1_NAME=%L_PW_1N%"
set "IT_MENU_1_DESC=%L_PW_1D%"
set "IT_MENU_2_NAME=%L_PW_2N%"
set "IT_MENU_2_DESC=%L_PW_2D%"
set "IT_MENU_3_NAME=%L_PW_3N%"
set "IT_MENU_3_DESC=%L_PW_3D%"
set "IT_MENU_4_NAME=%L_PW_4N%"
set "IT_MENU_4_DESC=%L_PW_4D%"
set "IT_MENU_5_NAME=%L_PW_5N%"
set "IT_MENU_5_DESC=%L_PW_5D%"
set "IT_MENU_6_NAME=%L_PW_6N%"
set "IT_MENU_6_DESC=%L_PW_6D%"
set "IT_MENU_7_NAME=%L_PW_7N%"
set "IT_MENU_7_DESC=%L_PW_7D%"
set "IT_MENU_8_NAME=%L_PW_8N%"
set "IT_MENU_8_DESC=%L_PW_8D%"
set "IT_MENU_9_NAME=%L_MAIN%"
set "IT_MENU_9_KEY=B"
set "IT_MENU_9_DESC="

rem Windows keeps the firmware type in the environment variable
rem firmware_type, which exists from Win8 on. On some systems it is read
rem only (a set inside a script does not stick), so it is copied into an own
rem variable before the test: that normalises the default and lets the
rem branch be overridden during testing.
if not defined IT_NT5 call "%IT_LIB%\os.bat" :Init
if not defined IT_FW set "IT_FW=%firmware_type%"
if not defined IT_FW set "IT_FW=Unknown"

:Main
call "%IT_LIB%\menu.bat" :Run
if /i "%IT_MENU_RESULT%"=="BACK" goto :EOF
set "S=%IT_MENU_SEL%"
if "%S%"=="9" goto :EOF
goto :ACT_%S%

rem ================================================================
rem  confirmation helper
rem  usage: call :Ask "prompt"   0 = confirmed, 1 = cancelled
rem
rem  choice instead of set /p:
rem    - set /p needs Enter, and eats a whole line when stdin is a file
rem    - choice has a timeout default, so it never blocks a lesson
rem  The default is always N, so a timeout means cancel, which is exactly
rem  what "a stray key does nothing" requires.
rem
rem  Two timeout syntaxes: XP takes /t:<default key>,<seconds>, Vista and
rem  later take /t <seconds> /d <default key>. Mixing them up makes XP exit
rem  with an error, so the two branches must stay apart.
rem
rem  Test hook: presetting IT_POWER_ANSWER to Y or N skips the prompt, for
rem  the unattended regression run. Leaving it unset changes nothing.
rem ================================================================
:Ask
if defined IT_POWER_ANSWER if /i "%IT_POWER_ANSWER%"=="Y" exit /b 0
if defined IT_POWER_ANSWER exit /b 1
echo.
if "%IT_NT5%"=="1" (
    choice /c NY /n /t:N,15 /m "  %~1 %L_ASK_YN%: "
) else (
    choice /c NY /n /t 15 /d N /m "  %~1 %L_ASK_YN%: "
)
rem 255 = choice itself failed (stdin closed, no console). A plain
rem "errorlevel 2" test is also true for it, which would silently turn a
rem failed read into a YES - the one answer a destructive action must
rem never guess.
if errorlevel 255 exit /b 1
if errorlevel 2 exit /b 0
exit /b 1

rem ================================================================
rem  delay helper
rem  timeout is not used: it only exists from Vista on, and it returns at
rem  once when stdin is redirected, so during automated runs it would fall
rem  back to zero seconds. Pinging the loopback only needs the TCP stack and
rem  waits about 5 seconds everywhere.
rem ================================================================
:Hold
ping -n 6 127.0.0.1 >nul 2>&1
exit /b 0

rem ================================================================
rem  1. Shut down
rem     Issue shutdown at once, leaving 3 seconds to change your mind.
rem ================================================================
:ACT_1
call "%IT_LIB%\ui.bat" :Header "%L_PW_TITLE% / %L_PW_1N%"
echo.
echo   %C_WARN%%L_PW_SHUT_W%%C_RST%
echo   %C_DESC%%L_PW_SHUT_N%%C_RST%
call :Ask "%L_PW_ASK_SHUT%"
if errorlevel 1 goto :Canceled

if "%IT_NT5%"=="1" (
    shutdown -s -t 3 -f >nul 2>&1
) else (
    shutdown /s /t 3 >nul 2>&1
)
if errorlevel 1 goto :NeedElev

echo.
echo   %C_OK%%L_PW_SHUT_OK%%C_RST%
if "%IT_NT5%"=="0" echo   %C_DESC%%L_PW_ABORT%%C_RST%
echo   %C_DESC%%L_PW_CLOSING%%C_RST%
rem No trip back to the menu: the machine is going down anyway, and a
rem redrawn menu would look like the command never ran.
call :Hold
goto :EOF

:NeedElev
echo.
echo   %C_WARN%%L_PW_DENIED%%C_RST%
echo   %C_DESC%%L_PW_DENIED2%%C_RST%
rem The action was already confirmed above. Asking again here only repeats
rem the same question with a different noun; the UAC prompt that follows is
rem the real confirmation, and it cannot be answered by accident.
echo   %C_DESC%%L_PW_ELEV_NOW%%C_RST%
set "IT_ELEV_CMD=shutdown /s /t 3"
if "%IT_NT5%"=="1" set "IT_ELEV_CMD=shutdown -s -t 3 -f"
call "%IT_LIB%\elevate.bat" :RunElevated
if errorlevel 1 goto :Failed
echo.
echo   %C_OK%%L_PW_SHUT_OK2%%C_RST%
call :Hold
goto :EOF

rem ================================================================
rem  2. Restart
rem ================================================================
:ACT_2
call "%IT_LIB%\ui.bat" :Header "%L_PW_TITLE% / %L_PW_2N%"
echo.
echo   %C_WARN%%L_PW_RB_W%%C_RST%
echo   %C_DESC%%L_PW_RB_N%%C_RST%
call :Ask "%L_PW_ASK_RB%"
if errorlevel 1 goto :Canceled

if "%IT_NT5%"=="1" (
    shutdown -r -t 3 -f >nul 2>&1
) else (
    shutdown /r /t 3 >nul 2>&1
)
if errorlevel 1 goto :NeedElev2

echo.
echo   %C_OK%%L_PW_RB_OK%%C_RST%
if "%IT_NT5%"=="0" echo   %C_DESC%%L_PW_ABORT%%C_RST%
call :Hold
goto :EOF

:NeedElev2
echo.
echo   %C_WARN%%L_PW_RB_DENIED%%C_RST%
rem Same as the shutdown path: confirmed once already, so this asks the
rem system for the rights instead of asking the user the same question twice.
echo   %C_DESC%%L_PW_ELEV_NOW%%C_RST%
set "IT_ELEV_CMD=shutdown /r /t 3"
if "%IT_NT5%"=="1" set "IT_ELEV_CMD=shutdown -r -t 3 -f"
call "%IT_LIB%\elevate.bat" :RunElevated
if errorlevel 1 goto :Failed
echo.
echo   %C_OK%%L_PW_RB_OK2%%C_RST%
call :Hold
goto :EOF

rem ================================================================
rem  3. Sleep
rem     Implementation limits: see lib\power.bat.
rem ================================================================
:ACT_3
call "%IT_LIB%\ui.bat" :Header "%L_PW_TITLE% / %L_PW_3N%"
echo.
echo   %L_PW_SL_T%
echo   %C_WARN%%L_PW_SL_W%%C_RST%
echo   %C_DESC%%L_PW_SL_N%%C_RST%
call :Ask "%L_PW_ASK_SL%"
if errorlevel 1 goto :Canceled

call "%IT_LIB%\power.bat" :Sleep
if errorlevel 1 goto :ACT_3_Fail

echo.
echo   %C_OK%%L_PW_SL_OK%%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_3_Fail
echo.
echo   %C_WARN%%L_PW_SL_FAIL%%C_RST%
echo   %C_DESC%%L_PW_SL_FAIL2%%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

rem ================================================================
rem  4. Hibernate
rem     Needs hibernation enabled. If it is off it can be turned on from
rem     here with one elevation instead of telling the user to type it.
rem ================================================================
:ACT_4
call "%IT_LIB%\ui.bat" :Header "%L_PW_TITLE% / %L_PW_4N%"
echo.
echo   %L_PW_HB_T%
echo   %C_DESC%%L_PW_HB_N%%C_RST%
call :Ask "%L_PW_ASK_HB%"
if errorlevel 1 goto :Canceled

call "%IT_LIB%\power.bat" :Hibernate
if errorlevel 1 goto :ACT_4_NoHib

echo.
echo   %C_OK%%L_PW_HB_OK%%C_RST%
call :Hold
goto :EOF

:ACT_4_NoHib
echo.
echo   %C_WARN%%L_PW_HB_FAIL%%C_RST%
echo   %C_DESC%%L_PW_HB_FAIL2%%C_RST%
echo   %C_DESC%%L_PW_HB_FAIL3%%C_RST%
echo.
call :Ask "%L_PW_ASK_HBON%"
if errorlevel 1 goto :Canceled

set "IT_ELEV_CMD=powercfg /hibernate on"
call "%IT_LIB%\elevate.bat" :RunElevated
if errorlevel 1 goto :Failed

echo.
echo   %C_OK%%L_PW_HBON_OK%%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

rem ================================================================
rem  5. Restart into firmware settings
rem     Three hard conditions: Win10 1703 or newer, UEFI boot, admin rights.
rem ================================================================
:ACT_5
call "%IT_LIB%\ui.bat" :Header "%L_PW_TITLE% / %L_PW_5N%"
echo.

if "%IT_NT5%"=="1" goto :ACT_5_Old
if %IT_OS_MAJOR% lss 10 goto :ACT_5_Old
if %IT_OS_BUILD% lss 15063 goto :ACT_5_Old
if /i not "%IT_FW%"=="UEFI" goto :ACT_5_Legacy

echo   %L_PW_BIOS_T%
echo   %C_DESC%%L_PW_BIOS_N%%C_RST%
echo   %C_DESC%%L_PW_BIOS_N2%%C_RST%
call :Ask "%L_PW_ASK_BIOS%"
if errorlevel 1 goto :Canceled

set "IT_ELEV_CMD=shutdown /r /fw /t 3"
call "%IT_LIB%\elevate.bat" :RunElevated
if errorlevel 1 goto :Failed

echo.
echo   %C_OK%%L_PW_BIOS_OK%%C_RST%
call :Hold
goto :EOF

:ACT_5_Old
echo   %C_WARN%%L_PW_BIOS_OLD1%%C_RST%
echo   %C_DESC%%L_PW_BIOS_OLD2%%C_RST%
echo   %C_DESC%%L_PW_BIOS_HOTKEY%%C_RST%
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_5_Legacy
echo   %C_WARN%%L_PW_BIOS_LEG1%%IT_FW%%L_PW_BIOS_LEG2%%C_RST%
echo   %C_DESC%%L_PW_BIOS_HOTKEY%%C_RST%
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main

rem ================================================================
rem  6. Log off the current user
rem     shutdown -l runs at once and cannot be delayed, so the prompt has
rem     to spell that out.
rem ================================================================
:ACT_6
call "%IT_LIB%\ui.bat" :Header "%L_PW_TITLE% / %L_PW_6N%"
echo.
echo   %C_WARN%%L_PW_LO_W%%C_RST%
echo   %C_DESC%%L_PW_LO_N%%C_RST%
call :Ask "%L_PW_ASK_LO%"
if errorlevel 1 goto :Canceled

if "%IT_NT5%"=="1" (
    shutdown -l >nul 2>&1
) else (
    shutdown /l >nul 2>&1
)
if errorlevel 1 goto :ACT_6_Fail

echo.
echo   %C_OK%%L_PW_LO_OK%%C_RST%
call :Hold
goto :EOF

:ACT_6_Fail
echo.
echo   %C_WARN%%L_PW_LO_FAIL%%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

rem ================================================================
rem  7. Lock the screen (harmless, no confirmation)
rem ================================================================
:ACT_7
call "%IT_LIB%\ui.bat" :Header "%L_PW_TITLE% / %L_PW_7N%"
echo.
echo   %L_PW_LK_T%
echo   %C_DESC%%L_PW_LK_N%%C_RST%
echo   %C_WARN%%L_PW_LK_W%%C_RST%
echo.
rundll32.exe user32.dll,LockWorkStation
if errorlevel 1 goto :ACT_7_Fail

echo   %C_OK%%L_PW_LK_OK%%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_7_Fail
echo   %C_WARN%%L_PW_LK_FAIL%%C_RST%
echo   %C_DESC%%L_PW_LK_FAIL2%%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

rem ================================================================
rem  8. Power and sleep capabilities (read only)
rem ================================================================
:ACT_8
call "%IT_LIB%\ui.bat" :Header "%L_PW_TITLE% / %L_PW_8N%"
call "%IT_LIB%\power.bat" :Status
call "%IT_LIB%\core.bat" :Wait
goto :Main

rem ================================================================
rem  shared endings
rem ================================================================
:Canceled
echo.
echo   %C_DESC%%L_CANCELED%%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

:Failed
echo.
echo   %C_WARN%%L_PW_FAILED%%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

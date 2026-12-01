@echo off
rem ================================================================
rem  modules\lab.bat - classroom maintenance section
rem  Aimed at the teacher machine / lab administrator.
rem
rem  Every write action follows the same flow:
rem    list what will change -> ask again -> elevate and run -> verify
rem
rem  Elevation: this module never checks privileges itself. Any action that
rem  needs admin calls lib\elevate.bat :RunElevated, which runs the command in
rem  place when already elevated and asks for one UAC prompt otherwise. So
rem  browsing processes or reading the firewall state works as a normal user;
rem  only the real change asks once, and the result comes back here.
rem
rem  Two firewall command models:
rem    Vista and later - netsh advfirewall, rules are addressable by name, so
rem                      we can add an allow rule without turning the wall off
rem    XP / 2003       - netsh firewall, only a global switch plus program and
rem                      port exceptions, no rule names. The "allow all" action
rem                      therefore degrades to "turn the firewall off" on XP,
rem                      and the screen says so instead of pretending success.
rem
rem  Module contract: see the header of modules\system.bat.
rem ================================================================

set "IT_MENU_TITLE=%L_LB_TITLE%"
set "IT_MENU_HINT=%L_LB_HINT%"

set "IT_MENU_COUNT=7"

set "IT_MENU_1_NAME=%L_LB_1N%"
set "IT_MENU_1_DESC=%L_LB_1D%"
set "IT_MENU_2_NAME=%L_LB_2N%"
set "IT_MENU_2_DESC=%L_LB_2D%"
set "IT_MENU_3_NAME=%L_LB_3N%"
set "IT_MENU_3_DESC=%L_LB_3D%"
set "IT_MENU_4_NAME=%L_LB_4N%"
set "IT_MENU_4_DESC=%L_LB_4D%"
set "IT_MENU_5_NAME=%L_LB_5N%"
set "IT_MENU_5_DESC=%L_LB_5D%"
set "IT_MENU_6_NAME=%L_LB_6N%"
set "IT_MENU_6_DESC=%L_LB_6D%"
set "IT_MENU_7_NAME=%L_MAIN%"
set "IT_MENU_7_KEY=B"
set "IT_MENU_7_DESC="

if not defined IT_NT5 call "%IT_LIB%\os.bat" :Init

:Main
call "%IT_LIB%\menu.bat" :Run
if /i "%IT_MENU_RESULT%"=="BACK" goto :EOF
set "S=%IT_MENU_SEL%"
if "%S%"=="7" goto :EOF
goto :ACT_%S%

rem ================================================================
rem  1. Stop the classroom management software
rem     scan -> list -> confirm -> one elevation for all PIDs -> verify
rem     Every PID goes into a single taskkill so UAC prompts only once.
rem ================================================================
:ACT_1
call "%IT_LIB%\ui.bat" :Header "%L_LB_TITLE% / %L_LB_1N%"
echo.
echo   %C_DESC%%L_LB_SCAN%%C_RST%

set "SCAN=%TEMP%\itb_classroom_scan.txt"
call "%IT_LIB%\lab.bat" :Scan "%IT_DATA%\classroom-apps.txt" "%SCAN%"
if errorlevel 1 goto :ACT_1_NoTasklist

set "CN=0"
if exist "%SCAN%" for /f "usebackq tokens=1,2 delims=|" %%a in ("%SCAN%") do (
    set /a CN+=1
    set "P_!CN!=%%a"
    set "N_!CN!=%%b"
)

if "!CN!"=="0" goto :ACT_1_None
echo.
echo   %C_NAME%%L_LB_FOUND% !CN! %L_LB_FOUND2%%C_RST%
echo.
for /l %%i in (1,1,!CN!) do echo   %%i   !N_%%i!   PID !P_%%i!
echo.
echo   %C_DESC%%L_LB_SRC%%C_RST%
echo.
set "OK="
set /p "OK=  %L_LB_PROMPT%"
if /i not "!OK!"=="Y" goto :ACT_1_Cancel

rem Build one command line: taskkill /F /PID a /PID b ... and hand it to the
rem elevator so it runs a single time.
set "IT_ELEV_CMD=taskkill /F"
for /l %%i in (1,1,!CN!) do set "IT_ELEV_CMD=!IT_ELEV_CMD! /PID !P_%%i!"
call "%IT_LIB%\elevate.bat" :RunElevated
if errorlevel 1 goto :ACT_1_Abort

rem Verify: scan again and look for leftovers.
call "%IT_LIB%\lab.bat" :Scan "%IT_DATA%\classroom-apps.txt" "%SCAN%"
set "REM=0"
if exist "%SCAN%" for /f "usebackq tokens=1" %%a in ("%SCAN%") do set /a REM+=1
set /a KILLED=CN-REM

echo.
if "!REM!"=="0" goto :ACT_1_AllKilled
echo   %C_WARN%%L_LB_LEFT% !REM! %L_LB_LEFT2% !KILLED! %L_LB_LEFT3%%C_RST%
echo   %C_DESC%%L_LB_LEFT4%%C_RST%
echo   %C_DESC%%L_LB_LEFT5%%C_RST%
goto :ACT_1_End

:ACT_1_AllKilled
echo   %C_OK%%L_LB_ALLDONE1% !CN! %L_LB_ALLDONE2%%C_RST%

:ACT_1_End
echo.
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_1_Abort
echo.
echo   %C_WARN%%L_LB_ABORT%%C_RST%
echo   %C_DESC%%L_LB_ABORT2%%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_1_None
echo.
echo   %C_OK%%L_LB_NONE%%C_RST%
echo.
echo   %C_DESC%%L_LB_NONE2%%C_RST%
echo   %C_DESC%%IT_DATA%\classroom-apps.txt%C_RST%
echo   %C_DESC%%L_LB_NONE3%%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_1_Cancel
echo.
echo   %C_DESC%%L_LB_CANCEL%%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_1_NoTasklist
echo.
echo   %C_WARN%%L_LB_NOTL%%C_RST%
echo   %C_DESC%%L_LB_NOTL2%%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

rem ================================================================
rem  2. Stop a given process
rem     Accepts a list index (1-20), a process name, or a PID.
rem     Reading the list needs no privilege, only taskkill does.
rem ================================================================
:ACT_2
call "%IT_LIB%\ui.bat" :Header "%L_LB_TITLE% / %L_LB_2N%"
echo.
echo   %C_DESC%%L_LB_LIST%%C_RST%
echo.

set "PLIST=%TEMP%\itb_plist.txt"
call "%IT_LIB%\lab.bat" :List "%PLIST%"
if errorlevel 1 goto :ACT_2_NoTasklist

set "PN=0"
if exist "%PLIST%" for /f "usebackq tokens=1,2,3 delims=|" %%a in ("%PLIST%") do (
    set /a PN+=1
    set "PN_%%a=%%b"
    set "PP_%%a=%%c"
    echo   %%a   %%b   PID %%c
)

echo.
echo   %C_DESC%%L_LB_PICK1%!PN!%L_LB_PICK2%%C_RST%
echo.
set "PSEL="
set /p "PSEL=  %L_LB_TARGET%"
if not defined PSEL goto :Main

set "PTMP=!PSEL!"
set "PMODE=name"
set "PDIG=1"
for /f "delims=0123456789" %%x in ("!PTMP!") do set "PDIG=0"
if "!PDIG!"=="1" set "PMODE=pid"
if "!PDIG!"=="1" if !PTMP! geq 1 if !PTMP! leq !PN! set "PMODE=idx"

if "!PMODE!"=="idx" goto :ACT_2_R_Idx
if "!PMODE!"=="pid" goto :ACT_2_R_Pid
set "PNAME=!PSEL!"
set "PDESC=%L_LB_BYNAME% !PNAME!"
goto :ACT_2_Ask

:ACT_2_R_Idx
for %%k in (!PTMP!) do set "PNAME=!PN_%%k!"
for %%k in (!PTMP!) do set "PPID=!PP_%%k!"
set "PDESC=!PNAME!   PID !PPID!"
set "PNAME=!PPID!"
goto :ACT_2_Ask

:ACT_2_R_Pid
set "PNAME=!PTMP!"
set "PDESC=PID !PTMP!"
goto :ACT_2_Ask

:ACT_2_Ask
echo.
echo   %L_LB_KILL% !PDESC!
set "OK="
set /p "OK=  %L_LB_CONFIRM%"
if /i not "!OK!"=="Y" goto :ACT_2_Cancel
echo.

if /i "!PMODE!"=="name" goto :ACT_2_CmdName
set "IT_ELEV_CMD=taskkill /F /PID !PNAME!"
goto :ACT_2_Run

:ACT_2_CmdName
rem Do not wrap this in set "X=..." quotes: the inner and outer pairs cancel
rem each other and the command loses a fragment (tested: the name gets cut).
rem Leaving the outer pair off keeps the whole line intact.
set IT_ELEV_CMD=taskkill /F /IM "!PNAME!"

:ACT_2_Run
call "%IT_LIB%\elevate.bat" :RunElevated
if errorlevel 1 goto :ACT_2_Fail
echo.
echo   %C_OK%%L_LB_KILLED% !PDESC!%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_2_Fail
echo.
echo   %C_WARN%%L_LB_KFAIL% !PDESC!%C_RST%
echo   %C_DESC%%L_LB_KFAIL2%%C_RST%
echo   %C_DESC%%L_LB_KFAIL3%%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_2_NoTasklist
echo.
echo   %C_WARN%%L_LB_NOTL%%C_RST%
echo   %C_DESC%%L_LB_NOTL3%%C_RST%
echo.
set "PNAME="
set /p "PNAME=  %L_LB_TARGET%"
if not defined PNAME goto :Main
set "PMODE=name"
set "PDIG=1"
for /f "delims=0123456789" %%x in ("!PNAME!") do set "PDIG=0"
if "!PDIG!"=="1" set "PMODE=pid"
set "PDESC=!PNAME!"
goto :ACT_2_Ask

:ACT_2_Cancel
echo.
echo   %C_DESC%%L_LB_CANCELED%%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

rem ================================================================
rem  Firewall command wrappers
rem  usage: call :FWShow advfirewall show allprofiles state
rem         call :FWShow firewall show state
rem  netsh writes in the console code page, so a redirected file can be
rem  dumped with type and stays readable.
rem ================================================================
:FWShow
set "FWF=%TEMP%\itb_fw.txt"
if exist "%FWF%" del /f /q "%FWF%" >nul 2>&1
netsh %* > "%FWF%" 2>&1
if exist "%FWF%" type "%FWF%"
exit /b 0

rem Test whether one of our rules exists: exists -> 0, missing -> 1.
rem Only the ASCII part of the rule name is matched, so this does not depend
rem on the system language.
rem usage: call :FWCheck In
:FWCheck
set "FWF=%TEMP%\itb_fwcheck.txt"
if exist "%FWF%" del /f /q "%FWF%" >nul 2>&1
netsh advfirewall firewall show rule name="ITToolBox-AllowAll-%~1" > "%FWF%" 2>&1
findstr /c:"ITToolBox-AllowAll-%~1" "%FWF%" >nul 2>&1
exit /b %errorlevel%

rem ================================================================
rem  3. Allow everything through the firewall (protection stays on)
rem     Four netsh calls are joined into one elevated command.
rem ================================================================
:ACT_3
call "%IT_LIB%\ui.bat" :Header "%L_LB_TITLE% / %L_LB_3N%"
echo.
if "%IT_NT5%"=="1" goto :ACT_3_XP

echo   %L_LB_FW_ADD%
echo.
echo     %C_NAME%ITToolBox-AllowAll-In%C_RST%     %L_LB_FW_IN%
echo     %C_NAME%ITToolBox-AllowAll-Out%C_RST%    %L_LB_FW_OUT%
echo.
echo   %C_DESC%%L_LB_FW_NOTE1%%C_RST%
echo   %C_DESC%%L_LB_FW_NOTE2%%C_RST%
echo.
set "OK="
set /p "OK=  %L_LB_YES%"
if /i not "!OK!"=="Y" goto :Main

set "IT_ELEV_CMD=netsh advfirewall firewall delete rule name=ITToolBox-AllowAll-In & netsh advfirewall firewall add rule name=ITToolBox-AllowAll-In dir=in action=allow protocol=any profile=any & netsh advfirewall firewall delete rule name=ITToolBox-AllowAll-Out & netsh advfirewall firewall add rule name=ITToolBox-AllowAll-Out dir=out action=allow protocol=any profile=any"
call "%IT_LIB%\elevate.bat" :RunElevated
if errorlevel 1 goto :ACT_3_Fail

call :FWCheck In
set "INOK=%errorlevel%"
call :FWCheck Out
set "OUTOK=%errorlevel%"

echo.
if "%INOK%%OUTOK%"=="00" goto :ACT_3_OK
echo   %C_WARN%%L_LB_FW_NOTALL%%C_RST%
goto :ACT_3_Show

:ACT_3_OK
echo   %C_OK%%L_LB_FW_OK%%C_RST%

:ACT_3_Show
echo.
echo   %C_DESC%%L_LB_FW_STATE%%C_RST%
call :FWShow advfirewall show allprofiles state
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_3_XP
echo   %C_WARN%%L_LB_FW_XP1%%C_RST%
echo   %C_DESC%%L_LB_FW_XP2%%C_RST%
echo   %C_DESC%%L_LB_FW_XP3%%C_RST%
echo.
set "OK="
set /p "OK=  %L_LB_FW_XPASK%"
if /i not "!OK!"=="Y" goto :Main
goto :ACT_5_Do

:ACT_3_Fail
echo.
echo   %C_WARN%%L_LB_FW_ADD_FAIL%%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

rem ================================================================
rem  4. Show the firewall state (read only, no admin needed)
rem ================================================================
:ACT_4
call "%IT_LIB%\ui.bat" :Header "%L_LB_TITLE% / %L_LB_4N%"
echo.
if "%IT_NT5%"=="1" goto :ACT_4_XP

echo   %C_NAME%%L_LB_FW_SHOW_T%%C_RST%
call :FWShow advfirewall show allprofiles state
echo.
echo   %C_NAME%%L_LB_FW_SHOW_RULE%%C_RST%
call :FWShow advfirewall firewall show rule name="ITToolBox-AllowAll-In"
call :FWShow advfirewall firewall show rule name="ITToolBox-AllowAll-Out"
echo.
echo   %C_DESC%%L_LB_FW_SHOW_NOTE%%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_4_XP
echo   %C_NAME%%L_LB_FW_SHOW_XP%%C_RST%
call :FWShow firewall show state
echo.
echo   %C_DESC%%L_LB_FW_SHOW_XP2%%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

rem ================================================================
rem  5. Turn the firewall off temporarily
rem ================================================================
:ACT_5
call "%IT_LIB%\ui.bat" :Header "%L_LB_TITLE% / %L_LB_5N%"
echo.
echo   %C_WARN%%L_LB_FW_OFF_W%%C_RST%
echo   %C_DESC%%L_LB_FW_OFF_N%%C_RST%
echo.
set "OK="
set /p "OK=  %L_LB_FW_OFF_ASK%"
if /i not "!OK!"=="Y" goto :Main

:ACT_5_Do
set "IT_ELEV_CMD=netsh advfirewall set allprofiles state off"
if "%IT_NT5%"=="1" set "IT_ELEV_CMD=netsh firewall set opmode mode=disable"
call "%IT_LIB%\elevate.bat" :RunElevated
if errorlevel 1 goto :ACT_5_Fail

echo.
echo   %C_OK%%L_LB_FW_OFF_OK%%C_RST%
if "%IT_NT5%"=="1" (
    call :FWShow firewall show state
) else (
    call :FWShow advfirewall show allprofiles state
)
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_5_Fail
echo.
echo   %C_WARN%%L_LB_FW_OFF_FAIL%%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

rem ================================================================
rem  6. Restore the firewall defaults
rem ================================================================
:ACT_6
call "%IT_LIB%\ui.bat" :Header "%L_LB_TITLE% / %L_LB_6N%"
echo.
if "%IT_NT5%"=="1" goto :ACT_6_XP

echo   %L_LB_FW_RST_T%
echo     1. %L_LB_FW_RST_STEP1%
echo     2. %L_LB_FW_RST_STEP2%
echo.
set "OK="
set /p "OK=  %L_LB_YES%"
if /i not "!OK!"=="Y" goto :Main

set "IT_ELEV_CMD=netsh advfirewall firewall delete rule name=ITToolBox-AllowAll-In & netsh advfirewall firewall delete rule name=ITToolBox-AllowAll-Out & netsh advfirewall set allprofiles state on"
call "%IT_LIB%\elevate.bat" :RunElevated
if errorlevel 1 goto :ACT_6_Fail

call :FWCheck In
set "INOK=%errorlevel%"
call :FWCheck Out
set "OUTOK=%errorlevel%"

echo.
if "%INOK%%OUTOK%"=="11" goto :ACT_6_OK
echo   %C_WARN%%L_LB_FW_RST_MAYBE%%C_RST%
goto :ACT_6_Show

:ACT_6_OK
echo   %C_OK%%L_LB_FW_RST_OK%%C_RST%

:ACT_6_Show
echo.
echo   %C_DESC%%L_LB_FW_STATE%%C_RST%
call :FWShow advfirewall show allprofiles state
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_6_XP
echo   %L_LB_FW_RST_XP%
echo.
set "OK="
set /p "OK=  %L_LB_YES%"
if /i not "!OK!"=="Y" goto :Main

set "IT_ELEV_CMD=netsh firewall set opmode mode=enable"
call "%IT_LIB%\elevate.bat" :RunElevated
if errorlevel 1 goto :ACT_6_Fail

echo.
echo   %C_OK%%L_LB_FW_RST_XPOK%%C_RST%
call :FWShow firewall show state
call "%IT_LIB%\core.bat" :Wait
goto :Main

:ACT_6_Fail
echo.
echo   %C_WARN%%L_LB_FW_RST_FAIL%%C_RST%
call "%IT_LIB%\core.bat" :Wait
goto :Main

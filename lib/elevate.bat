@echo off
rem ================================================================
rem  elevate.bat - the one and only permission entry point
rem  Job: keep everything that needs admin rights in one place. Modules no
rem       longer check permissions or raise UAC themselves, they just call
rem       this file right before acting.
rem
rem  Interface:
rem    call elevate.bat :Check
rem        Detect only, never prompts. Administrator -> errorlevel 0,
rem        standard user -> errorlevel 1. Also sets IT_ADMIN=1/0 and
rem        IT_ADMIN_TAG (localised label) for the interface.
rem
rem    call elevate.bat :Run
rem        Make sure the command in IT_ELEV_CMD has run as administrator.
rem          already elevated -> run in place, same window, menu intact
rem          standard user    -> one UAC prompt, run elevated, echo output
rem        Returns the command's own exit code; 1223 = user cancelled UAC.
rem
rem    call elevate.bat :Tag
rem        Refresh only the labels (IT_ADMIN_TAG, IT_MENU_NOTICE) from the
rem        active language, no probing. The main menu calls it on every
rem        pass so a language switch takes effect immediately.
rem
rem  Usage:
rem    set "IT_ELEV_CMD=taskkill /F /PID 1234"
rem    call "%IT_LIB%\elevate.bat" :Run
rem    if errorlevel 1 goto :failure
rem
rem  Three hard rules:
rem    1) The command travels in IT_ELEV_CMD, never as a call argument.
rem       call strips inner quotes while parsing arguments (measured:
rem       "Memory Compression" arrives as Compression""), an environment
rem       variable keeps quotes and ampersands exactly as given.
rem    2) The command must not contain "!". The caller runs with delayed
rem       expansion and "!" would be eaten as a variable boundary.
rem    3) One command string may join several commands with &. They all run
rem       inside a single elevation - merge them rather than asking the
rem       user to click UAC several times.
rem
rem  Compatibility: the real elevation is done by lib\elevate.vbs (WSH ships
rem       with Windows since 98). XP / 2003 have no UAC, so "member of
rem       Administrators" equals full rights there and :Check uses
rem       net localgroup instead of talking to UAC.
rem
rem  Test switches:
rem    IT_ELEVATE_DRYRUN=1      echo the command, run nothing, no UAC
rem    IT_ELEVATE_FAKE_ADMIN=1  pretend to be elevated, for the in-place path
rem
rem  Must stay pure ASCII: see the encoding note in ITToolBox.bat.
rem ================================================================

if /i "%~1"==":Check" goto :Check
if /i "%~1"==":Tag"   goto :Tag
if /i "%~1"==":Run"   goto :Run
exit /b 0

rem ------------------------------------------------------------ permission
:Check
if not defined IT_NT5 call "%~dp0os.bat" :Init

set "IT_ADMIN=0"
set "IT_ADMIN_TAG=%L_USER%"
if "%IT_ELEVATE_FAKE_ADMIN%"=="1" goto :CheckAdmin

if "%IT_NT5%"=="1" goto :CheckNT5

rem Vista and later: fltmc can only enumerate file system filter drivers
rem when elevated, so success means we are already administrator.
fltmc >nul 2>&1 && set "IT_ADMIN=1"
if "%IT_ADMIN%"=="1" goto :CheckAdmin

rem A few stripped builds drop fltmc or disable the Server service; try
rem net session as a second opinion.
net session >nul 2>&1 && set "IT_ADMIN=1"
if "%IT_ADMIN%"=="1" goto :CheckAdmin
exit /b 1

:CheckNT5
rem No UAC on XP / 2003: membership in Administrators is enough, there is
rem no such thing as "not elevated yet".
net localgroup administrators 2>nul | findstr /i /x /c:"%USERNAME%" >nul 2>&1 && set "IT_ADMIN=1"
if "%IT_ADMIN%"=="1" goto :CheckAdmin
exit /b 1

:CheckAdmin
set "IT_ADMIN=1"
set "IT_ADMIN_TAG=%L_ADMIN%"
exit /b 0

rem ------------------------------------------------------------ labels only
rem Republish the two labels that depend on the language. Called by the main
rem menu on every pass, so a language switch is reflected without probing
rem the permission again: IT_ADMIN is a fact about this process, only the
rem wording has to follow the pack.
:Tag
if "%IT_ADMIN%"=="1" (set "IT_ADMIN_TAG=%L_ADMIN%") else (set "IT_ADMIN_TAG=%L_USER%")
set "IT_MENU_NOTICE=%L_NOTICE%"
if "%IT_ADMIN%"=="1" set "IT_MENU_NOTICE="
exit /b 0

rem ------------------------------------------------------------ run elevated
:Run
if not defined IT_NT5 call "%~dp0os.bat" :Init
rem A second argument is accepted for convenience, IT_ELEV_CMD is preferred
if not "%~2"=="" set "IT_ELEV_CMD=%~2"
if not defined IT_ELEV_CMD goto :RunNoCmd

rem The caller may not have set up colours (called from an outside script)
if not defined C_DESC set "C_DESC="
if not defined C_ERR  set "C_ERR="
if not defined C_RST  set "C_RST="

rem Output goes to a public folder: if the user elevates with a different
rem administrator account, %TEMP% points into THAT profile and this window
rem cannot read it. C:\Users\Public is writable for both.
set "IT_ELEV_DIR=%PUBLIC%\ITToolBox"
if not exist "%IT_ELEV_DIR%" md "%IT_ELEV_DIR%" >nul 2>&1
if not exist "%IT_ELEV_DIR%" set "IT_ELEV_DIR=%TEMP%"
set "IT_ELEV_OUT=%IT_ELEV_DIR%\elev_out.txt"
if exist "%IT_ELEV_OUT%" del /f /q "%IT_ELEV_OUT%" >nul 2>&1
if exist "%IT_ELEV_OUT%.done" del /f /q "%IT_ELEV_OUT%.done" >nul 2>&1

rem Check once when the permission level is unknown, so an administrator is
rem not told to expect a prompt that never comes.
if not defined IT_ADMIN call "%~dp0elevate.bat" :Check
rem Test hook must match the one inside the engine, otherwise this script
rem announces a prompt while the engine actually runs in place.
if "%IT_ELEVATE_FAKE_ADMIN%"=="1" set "IT_ADMIN=1"

rem Explain what is about to happen before the UAC window shows up
if "%IT_ADMIN%"=="1" goto :RunExec
echo.
echo   %C_DESC%%L_EL_NEED%%C_RST%

:RunExec
if not exist "%SystemRoot%\System32\cscript.exe" goto :RunNoWsh

if "%IT_ELEVATE_DRYRUN%"=="1" set "IT_ELEV_DRYRUN=1"
cscript //nologo //B "%~dp0elevate.vbs"
set "IT_ELEV_RC=%errorlevel%"
set "IT_ELEV_DRYRUN="

rem Echo the output: the temporary batch switches to 936, the same code
rem page this window uses, so the file can be typed straight out.
if exist "%IT_ELEV_OUT%" type "%IT_ELEV_OUT%"

rem Clear it so a later call that forgets to set a command cannot re-run
rem the previous one.
set "IT_ELEV_CMD="
if "%IT_ELEV_RC%"=="0" goto :RunOk

echo.
if "%IT_ELEV_RC%"=="1223" echo   %C_DESC%%L_EL_CANCEL%%C_RST% & exit /b 1223
echo   %C_ERR%%L_EL_FAIL1% %IT_ELEV_RC%%L_EL_FAIL2%%C_RST%
echo   %C_DESC%%L_EL_FAILHINT%%C_RST%
exit /b %IT_ELEV_RC%

:RunOk
exit /b 0

:RunNoWsh
echo.
echo   %C_ERR%%L_EL_NOWSH%%C_RST%
echo   %C_DESC%%L_EL_RCLICK%%C_RST%
set "IT_ELEV_CMD="
exit /b 9009

:RunNoCmd
echo.
echo   %C_ERR%%L_EL_NOCMD%%C_RST%
exit /b 9009

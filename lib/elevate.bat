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
rem    call elevate.bat :AdminCmd    open an administrator console
rem    call elevate.bat :SystemCmd   open a SYSTEM console
rem    call elevate.bat :TICmd       open a TrustedInstaller console
rem        All three return 0 = opened, 1 = failed or cancelled,
rem        2 = not available on this machine (see lib\env.bat).
rem        They never guess: env.bat decided the method, these labels only
rem        carry it out. Admin prefers PowerShell and falls back to WSH;
rem        SYSTEM uses whatever host env.bat picked (schtasks on Vista and
rem        later, at on XP); TrustedInstaller has one route only - the
rem        token duplication in elevate.ps1 - because batch cannot express
rem        it and a half working fallback would be worse than a clean no.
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
rem    IT_ELEV_DRYRUN=1         console entries: print the chosen method only
rem
rem  Must stay pure ASCII: see the encoding note in ITToolBox.bat.
rem ================================================================

if /i "%~1"==":Check"     goto :Check
if /i "%~1"==":Tag"       goto :Tag
if /i "%~1"==":Run"       goto :Run
if /i "%~1"==":AdminCmd"  goto :AdminCmd
if /i "%~1"==":SystemCmd" goto :SystemCmd
if /i "%~1"==":TICmd"     goto :TICmd
if /i "%~1"==":Task"      goto :Task
rem Internal helper, exposed so the minute arithmetic can be checked on its
rem own: set _T=HH:MM:SS before calling it.
if /i "%~1"==":AtTime"    goto :AtTime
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

rem ================================================================ consoles
rem Three entries that open an interactive console under a higher identity.
rem They share one shape: ask lib\env.bat what this machine can do, then
rem either act here (already elevated) or hand the same job to :Run, so the
rem user sees a single UAC prompt and the console still lands on their
rem desktop. Nothing here decides policy; env.bat owns that.

:AdminCmd
call :Need
if "%IT_ELEV_DRYRUN%"=="1" goto :AdminDry
if "%IT_ADMIN%"=="1" goto :AdminHere
if "%IT_ENV_ADM%"=="ps" goto :AdminPS
goto :AdminVbs

rem Already elevated: the new window simply inherits the elevation.
:AdminHere
start "" cmd.exe /k cd /d "%CD%"
exit /b 0

:AdminPS
rem 2>nul: PowerShell prints its own errors, the language pack speaks for
rem the interface. 1223 means the user closed the UAC prompt, which is a
rem decision, not a failure to route around.
"%IT_ENV_PSX%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0elevate.ps1" -Target Admin -Cwd "%CD%" 2>nul
set "_RC=%errorlevel%"
if "%_RC%"=="0" exit /b 0
if "%_RC%"=="1223" exit /b 1
goto :AdminVbs

:AdminVbs
if not exist "%SystemRoot%\System32\cscript.exe" exit /b 1
set "IT_ELEV_WINDOW=1"
cscript //nologo //B "%~dp0elevate.vbs"
set "_RC=%errorlevel%"
set "IT_ELEV_WINDOW="
if "%_RC%"=="0" exit /b 0
exit /b 1

:AdminDry
echo   [dry-run] admin console, method=%IT_ENV_ADM%
exit /b 0

rem ---------------------------------------------------------------- system
:SystemCmd
set "IT_ADV_TGT=System"
goto :ConsoleDo

:TICmd
set "IT_ADV_TGT=TrustedInstaller"
goto :ConsoleDo

:ConsoleDo
call :Need
set "IT_ADV_CWD=%CD%"
if "%IT_ADV_TGT%"=="System" if "%IT_ENV_SYS%"=="none" exit /b 2
if "%IT_ADV_TGT%"=="TrustedInstaller" if "%IT_ENV_TIM%"=="none" exit /b 2
if "%IT_ELEV_DRYRUN%"=="1" goto :ConsoleDry
if "%IT_ADMIN%"=="1" goto :ConsoleHere

rem Not elevated: the scheduled task can only be registered as an
rem administrator, so borrow the ordinary UAC path and re-enter at :Task
rem in the elevated window. The target travels in the environment, which
rem ShellExecute passes along, so no quoting of the command is needed.
echo.
echo   %C_DESC%%L_EL_NEED%%C_RST%
set "IT_ELEV_CMD=call "%IT_LIB%\elevate.bat" :Task"
call "%~f0" :Run
exit /b %errorlevel%

:ConsoleHere
call :Task
exit /b %errorlevel%

:ConsoleDry
echo   [dry-run] %IT_ADV_TGT% console, method=%IT_ENV_SYS%/%IT_ENV_TIM%
echo   [dry-run] cwd=%IT_ADV_CWD%
exit /b 0

rem ---------------------------------------------------------------- worker
rem Runs in the elevated window. Builds a host that already runs as SYSTEM,
rem points it at a one line batch file, waits for the marker that file
rem writes, then removes the host again. The marker exists so the task is
rem never deleted before it has actually started.
:Task
call "%~dp0env.bat" :Init
call "%~dp0env.bat" :Probe
call "%~dp0env.bat" :Pick
if not defined IT_ADV_TGT set "IT_ADV_TGT=System"
if not defined IT_ADV_CWD set "IT_ADV_CWD=%CD%"

if "%IT_ADV_TGT%"=="System" goto :TaskSystem
if "%IT_ENV_TIM%"=="none" goto :TaskNoWay
goto :TaskSched

:TaskSystem
if "%IT_ENV_SYS%"=="none" goto :TaskNoWay
if "%IT_ENV_SYS%"=="at" goto :TaskAt
goto :TaskSched

:TaskNoWay
echo.
echo   %C_ERR%%L_AD_NOP%%C_RST%
exit /b 1

:TaskSched
set "IT_ELEV_DIR=%PUBLIC%\ITToolBox"
if not exist "%IT_ELEV_DIR%" md "%IT_ELEV_DIR%" >nul 2>&1
if not exist "%IT_ELEV_DIR%" set "IT_ELEV_DIR=%TEMP%"
set "MARK=%IT_ELEV_DIR%\itb_console_ok.txt"
set "RUNBAT=%IT_ELEV_DIR%\itb_console.bat"
if exist "%MARK%" del /f /q "%MARK%" >nul 2>&1

rem The host is a batch file rather than a long /tr string: the task
rem service stores the command line as one string, and quotes inside it
rem are the classic source of "the task runs but nothing happens".
>"%RUNBAT%" echo @echo off
>>"%RUNBAT%" echo chcp 936 ^>nul 2^>nul
>>"%RUNBAT%" echo echo ok^> "%MARK%"
>>"%RUNBAT%" echo "%IT_ENV_PSX%" -NoProfile -ExecutionPolicy Bypass -File "%IT_LIB%\elevate.ps1" -Target %IT_ADV_TGT% -Cwd "%IT_ADV_CWD%"

rem 8.3 name: never contains spaces, so /tr needs no quoting at all.
for %%I in ("%RUNBAT%") do set "RUNSHORT=%%~sI"
if not defined RUNSHORT set "RUNSHORT=%RUNBAT%"

set "TASK=ITToolBox%RANDOM%%RANDOM%"
schtasks /create /tn "%TASK%" /tr "%RUNSHORT%" /sc once /st 00:00 /ru SYSTEM /rl HIGHEST /f >nul 2>&1
if errorlevel 1 goto :TaskFail
schtasks /run /tn "%TASK%" >nul 2>&1

rem Poll for the marker: about one second per round, forty rounds.
set "_N=0"
:TaskWait
if exist "%MARK%" goto :TaskOk
set /a _N+=1
if %_N% geq 40 goto :TaskFail
ping -n 2 127.0.0.1 >nul 2>&1
goto :TaskWait

:TaskOk
del /f /q "%MARK%" >nul 2>&1
schtasks /delete /tn "%TASK%" /f >nul 2>&1
del /f /q "%RUNBAT%" >nul 2>&1
exit /b 0

:TaskFail
rem TASK is only set by the schtasks branch; the at branch can land here too.
if defined TASK schtasks /delete /tn "%TASK%" /f >nul 2>&1
del /f /q "%RUNBAT%" >nul 2>&1
echo.
echo   %C_ERR%%L_AD_TASKFAIL%%C_RST%
exit /b 1

rem XP only. "at" is served by the Task Scheduler, which runs as SYSTEM by
rem design, and /interactive puts the window on the logged on desktop. It
rem fires on a minute boundary, so the caller is told to expect a short
rem wait instead of an instant window.
:TaskAt
set "IT_ELEV_DIR=%PUBLIC%\ITToolBox"
if not exist "%IT_ELEV_DIR%" md "%IT_ELEV_DIR%" >nul 2>&1
if not exist "%IT_ELEV_DIR%" set "IT_ELEV_DIR=%TEMP%"
set "MARK=%IT_ELEV_DIR%\itb_console_ok.txt"
set "RUNBAT=%IT_ELEV_DIR%\itb_console.bat"

>"%RUNBAT%" echo @echo off
>>"%RUNBAT%" echo echo ok^> "%MARK%"
>>"%RUNBAT%" echo start "" cmd.exe /k cd /d "%IT_ADV_CWD%"

net start schedule >nul 2>&1
rem _T must be cleared here: entered twice in one session it would keep the
rem first call's clock reading. The :AtTime entry point still accepts an
rem injected _T when it is called directly.
set "_T="
call :AtTime
at %HHMM% /interactive "%RUNBAT%" >nul 2>&1
if errorlevel 1 goto :TaskFail
echo.
echo   %C_DESC%%L_AD_OPEN%%C_RST%
exit /b 0

rem One minute from now, formatted HH:MM for "at". %TIME% is localised but
rem its first space delimited field is always HH:MM:SS. The hours may be a
rem single digit, and a padded "09" is read as octal by set /a (which then
rem fails on the 9), so leading zeros are stripped first and put back only
rem for the final text. _T may be injected for testing.
:AtTime
if not defined _T for /f "tokens=1" %%t in ("%TIME%") do set "_T=%%t"
set "_H="
set "_M="
for /f "tokens=1,2 delims=:" %%h in ("%_T%") do (
    set "_H=%%h"
    set "_M=%%i"
)
if not defined _H set "_H=0"
if not defined _M set "_M=0"

:AtTrimH
if "%_H%"=="" goto :AtTrimHDone
if not "%_H:~0,1%"=="0" goto :AtTrimHDone
set "_H=%_H:~1%"
goto :AtTrimH
:AtTrimHDone
if "%_H%"=="" set "_H=0"

:AtTrimM
if "%_M%"=="" goto :AtTrimMDone
if not "%_M:~0,1%"=="0" goto :AtTrimMDone
set "_M=%_M:~1%"
goto :AtTrimM
:AtTrimMDone
if "%_M%"=="" set "_M=0"

set /a _M=_M+1
if %_M% geq 60 (
    set "_M=0"
    set /a _H=_H+1
)
if %_H% geq 24 set "_H=0"
if %_H% lss 10 set "_H=0%_H%"
if %_M% lss 10 set "_M=0%_M%"
set "HHMM=%_H%:%_M%"
exit /b 0

rem ---------------------------------------------------------------- helpers
rem Fill in whatever the caller did not set up. Cheap and idempotent: the
rem console entries can be reached from the main menu directly, without the
rem advanced module having run.
:Need
if not defined IT_NT5 call "%~dp0os.bat" :Init
if not defined IT_ADMIN call "%~dp0elevate.bat" :Check
if not defined IT_ENV_PS call "%~dp0env.bat" :Init
if not defined IT_ENV_ADM (
    call "%~dp0env.bat" :Probe
    call "%~dp0env.bat" :Pick
)
exit /b 0

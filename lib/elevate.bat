@echo off
rem ================================================================
rem  lib\elevate.bat - the one and only permission entry point
rem  Job: keep everything that needs higher rights in one place. Modules
rem       never check permissions and never raise UAC themselves, they
rem       call this file right before acting.
rem
rem  Interface - every entry is a verb, so a call site reads as an action:
rem
rem    call elevate.bat :CheckAdmin
rem        Detect only, never prompts. Administrator -> errorlevel 0,
rem        standard user -> errorlevel 1. Also sets IT_ADMIN=1/0 and
rem        IT_ADMIN_TAG (localised label) for the interface.
rem
rem    call elevate.bat :Relabel
rem        Refresh only the labels (IT_ADMIN_TAG, IT_MENU_NOTICE) from the
rem        active language, no probing. The main menu calls it on every
rem        pass so a language switch takes effect immediately.
rem
rem    call elevate.bat :RunElevated
rem        Run the command in IT_ELEV_CMD as administrator.
rem          already elevated -> run in place, same window, menu intact
rem          standard user    -> one UAC prompt, run elevated, echo output
rem        Returns the command's own exit code; 1223 = UAC cancelled.
rem
rem    call elevate.bat :RunAsAdmin     open an administrator console
rem    call elevate.bat :RunAsSystem    open a SYSTEM console
rem    call elevate.bat :RunAsTI        open a TrustedInstaller console
rem        All three return 0 = opened, 1 = failed or cancelled,
rem        2 = not available on this machine (see lib\env.bat).
rem
rem  No entry has a single method: each one walks a chain and only reports
rem  failure when every link is used up. lib\env.bat says which links are
rem  plausible, this file walks them in order.
rem
rem    entry          method 1            method 2           method 3
rem    ------------   -----------------   ----------------   --------------
rem    RunElevated    PS Start-Process    WSH ShellExecute   -
rem    RunAsAdmin     PS Start-Process    WSH ShellExecute   -
rem    RunAsSystem    ScheduledTasks      schtasks.exe       at (XP only)
rem    RunAsTI        ScheduledTasks      schtasks.exe       -
rem
rem  Why those links:
rem    Admin  - Start-Process -Verb RunAs is a single documented call and
rem             reports the real exit code; ShellExecute "runas" is the
rem             fallback because WSH has shipped since Windows 98 and still
rem             works when PowerShell is missing, blocked by policy or
rem             running in Constrained Language mode.
rem    SYSTEM - needs a host that already runs as SYSTEM. The ScheduledTasks
rem             cmdlets take program and arguments as separate parameters
rem             and quote them correctly, with the principal spelled out as
rem             LogonType ServiceAccount; schtasks.exe is the same idea with
rem             a single command line and no module requirement, so it is
rem             kept for Windows 7 and earlier; XP has neither and is served
rem             by "at", whose scheduler runs as SYSTEM by design.
rem    TI     - the same host chain, and then one step more. The jump from
rem             SYSTEM to TrustedInstaller is a token duplication, which
rem             batch cannot express, so there is no third link: a half
rem             working fallback would be worse than a clean no.
rem
rem  Usage:
rem    set "IT_ELEV_CMD=taskkill /F /PID 1234"
rem    call "%IT_LIB%\elevate.bat" :RunElevated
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
rem  Compatibility: Windows XP through 11. The WSH engine covers the whole
rem       range; PowerShell links are used when present and skipped when
rem       not. XP / 2003 have no UAC, so "member of Administrators" equals
rem       full rights there and :CheckAdmin uses net localgroup.
rem
rem  Test switches:
rem    IT_ELEVATE_DRYRUN=1      echo the command, run nothing, no UAC
rem    IT_ELEVATE_FAKE_ADMIN=1  pretend to be elevated, for the in-place path
rem    IT_ELEV_DRYRUN=1         console entries: print the chosen methods only
rem    IT_ELEV_TASK_DRYRUN=1    print the task action instead of registering
rem
rem  Must stay pure ASCII: see the encoding note in ITToolBox.bat.
rem ================================================================

if /i "%~1"==":CheckAdmin"  goto :CheckAdmin
if /i "%~1"==":Relabel"     goto :Relabel
if /i "%~1"==":RunElevated" goto :RunElevated
if /i "%~1"==":RunAsAdmin"  goto :RunAsAdmin
if /i "%~1"==":RunAsSystem" goto :RunAsSystem
if /i "%~1"==":RunAsTI"     goto :RunAsTI
if /i "%~1"==":HostWorker"  goto :HostWorker
rem Internal helper, exposed so the minute arithmetic can be checked on its
rem own: set _T=HH:MM:SS before calling it.
if /i "%~1"==":AtTime"      goto :AtTime
exit /b 0

rem ------------------------------------------------------------ permission
:CheckAdmin
if not defined IT_NT5 call "%~dp0os.bat" :Init

set "IT_ADMIN=0"
set "IT_ADMIN_TAG=%L_USER%"
if "%IT_ELEVATE_FAKE_ADMIN%"=="1" goto :CheckYes

if "%IT_NT5%"=="1" goto :CheckNT5

rem Vista and later: fltmc can only enumerate file system filter drivers
rem when elevated, so success means we are already administrator.
fltmc >nul 2>&1 && set "IT_ADMIN=1"
if "%IT_ADMIN%"=="1" goto :CheckYes

rem A few stripped builds drop fltmc or disable the Server service; try
rem net session as a second opinion.
net session >nul 2>&1 && set "IT_ADMIN=1"
if "%IT_ADMIN%"=="1" goto :CheckYes
exit /b 1

:CheckNT5
rem No UAC on XP / 2003: membership in Administrators is enough, there is
rem no such thing as "not elevated yet".
net localgroup administrators 2>nul | findstr /i /x /c:"%USERNAME%" >nul 2>&1 && set "IT_ADMIN=1"
if "%IT_ADMIN%"=="1" goto :CheckYes
exit /b 1

:CheckYes
set "IT_ADMIN=1"
set "IT_ADMIN_TAG=%L_ADMIN%"
exit /b 0

rem ------------------------------------------------------------ labels only
rem Republish the two labels that depend on the language. Called by the main
rem menu on every pass, so a language switch is reflected without probing
rem the permission again: IT_ADMIN is a fact about this process, only the
rem wording has to follow the pack.
:Relabel
if "%IT_ADMIN%"=="1" (set "IT_ADMIN_TAG=%L_ADMIN%") else (set "IT_ADMIN_TAG=%L_USER%")
set "IT_MENU_NOTICE=%L_NOTICE%"
if "%IT_ADMIN%"=="1" set "IT_MENU_NOTICE="
exit /b 0

rem ============================================================ elevated command
rem Used by the modules for single actions (a service start, a shutdown, a
rem firewall rule). Two links: PowerShell first because it reports the real
rem exit code, WSH second because it exists on every Windows since 98.

:RunElevated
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
call :ClearOut

rem Check once when the permission level is unknown, so an administrator is
rem not told to expect a prompt that never comes.
if not defined IT_ADMIN call "%~dp0elevate.bat" :CheckAdmin
rem Test hook must match the one inside the engine, otherwise this script
rem announces a prompt while the engine actually runs in place.
if "%IT_ELEVATE_FAKE_ADMIN%"=="1" set "IT_ADMIN=1"

rem Explain what is about to happen before the UAC window shows up
if "%IT_ADMIN%"=="1" goto :RunGo
echo.
echo   %C_DESC%%L_EL_NEED%%C_RST%

:RunGo
rem The dry-run flag must survive the whole chain: an engine that failed
rem has not "used it up", and clearing it here would let the next link run
rem the command for real.
if "%IT_ELEVATE_DRYRUN%"=="1" set "IT_ELEV_DRYRUN=1"
rem In place: no UAC, so there is no second method to try. The WSH engine
rem runs the temporary batch in this very window and hands back the code.
if "%IT_ADMIN%"=="1" goto :RunWsh

call :ProbeEnv
if not "%IT_ENV_ADM%"=="ps" goto :RunWsh

rem ---- method 1: PowerShell Start-Process -Verb RunAs
rem The command is NOT passed as an argument: call strips inner quotes while
rem parsing, so the engine reads it from the environment instead.
"%IT_ENV_PSX%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0elevate.ps1" -Target Admin -Out "%IT_ELEV_OUT%" 2>nul
set "IT_ELEV_RC=%errorlevel%"
call :EchoOut
if "%IT_ELEV_RC%"=="0" goto :RunOk
if "%IT_ELEV_RC%"=="1223" goto :RunCancel
rem Anything else means the link itself is unusable (policy, broken .NET,
rem antivirus). Fall through to WSH instead of giving up after one attempt.

rem ---- method 2: WSH ShellExecute "runas"
:RunWsh
if not exist "%SystemRoot%\System32\cscript.exe" goto :RunNoWsh
cscript //nologo //B "%~dp0elevate.vbs"
set "IT_ELEV_RC=%errorlevel%"
call :EchoOut
if "%IT_ELEV_RC%"=="0" goto :RunOk
if "%IT_ELEV_RC%"=="1223" goto :RunCancel
echo.
echo   %C_ERR%%L_EL_FAIL1% %IT_ELEV_RC%%L_EL_FAIL2%%C_RST%
echo   %C_DESC%%L_EL_FAILHINT%%C_RST%
set "IT_ELEV_CMD="
set "IT_ELEV_DRYRUN="
exit /b %IT_ELEV_RC%

:RunOk
rem Clear the command so a later call that forgets to set one cannot re-run
rem the previous one.
set "IT_ELEV_CMD="
set "IT_ELEV_DRYRUN="
exit /b 0

:RunCancel
echo.
echo   %C_DESC%%L_EL_CANCEL%%C_RST%
set "IT_ELEV_CMD="
set "IT_ELEV_DRYRUN="
exit /b 1223

:RunNoWsh
echo.
echo   %C_ERR%%L_EL_NOWSH%%C_RST%
echo   %C_DESC%%L_EL_RCLICK%%C_RST%
set "IT_ELEV_CMD="
set "IT_ELEV_DRYRUN="
exit /b 9009

:RunNoCmd
echo.
echo   %C_ERR%%L_EL_NOCMD%%C_RST%
exit /b 9009

rem ================================================================ consoles
rem Three entries that open an interactive console under a higher identity.
rem They share the chains above; only the last step differs (a console that
rem stays open instead of a command that runs once).

:RunAsAdmin
call :Need
if "%IT_ELEV_DRYRUN%"=="1" goto :AdminDry
if "%IT_ADMIN%"=="1" goto :AdminHere
if "%IT_ENV_ADM%"=="ps" goto :AdminPS
goto :AdminWsh

rem Already elevated: the new window simply inherits the elevation.
:AdminHere
start "" cmd.exe /k cd /d "%IT_ADV_CWD%"
exit /b 0

rem ---- method 1: a console through Start-Process -Verb RunAs
:AdminPS
rem 2>nul: PowerShell prints its own errors, the language pack speaks for
rem the interface. 1223 means the user closed the UAC prompt, which is a
rem decision, not a failure to route around.
"%IT_ENV_PSX%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0elevate.ps1" -Target Admin -Cwd "%IT_ADV_CWDARG%" 2>nul
set "_RC=%errorlevel%"
if "%_RC%"=="0" exit /b 0
if "%_RC%"=="1223" exit /b 1
rem the link is unusable, try WSH

rem ---- method 2: a console through ShellExecute "runas"
:AdminWsh
if not exist "%SystemRoot%\System32\cscript.exe" exit /b 1
set "IT_ELEV_WINDOW=1"
cscript //nologo //B "%~dp0elevate.vbs"
set "_RC=%errorlevel%"
set "IT_ELEV_WINDOW="
if "%_RC%"=="0" exit /b 0
exit /b 1

:AdminDry
echo   [dry-run] admin console
echo   [dry-run] chain: %IT_ENV_ADM% ^> vbs
echo   [dry-run] cwd=%IT_ADV_CWD%
exit /b 0

rem ---------------------------------------------------------------- system
:RunAsSystem
set "IT_ADV_TGT=System"
goto :ConsoleGo

:RunAsTI
set "IT_ADV_TGT=TrustedInstaller"
goto :ConsoleGo

:ConsoleGo
call :Need
if "%IT_ADV_TGT%"=="System" if "%IT_ENV_SYS%"=="none" exit /b 2
if "%IT_ADV_TGT%"=="TrustedInstaller" if "%IT_ENV_TIM%"=="none" exit /b 2
if "%IT_ELEV_DRYRUN%"=="1" goto :ConsoleDry
if "%IT_ADMIN%"=="1" goto :ConsoleHere

rem Not elevated: a task can only be registered by an administrator, so walk
rem the ordinary admin chain and re-enter at :HostWorker in the elevated
rem window. The target travels in the environment, which ShellExecute passes
rem along, so nothing has to be quoted into a command line.
echo.
echo   %C_DESC%%L_EL_NEED%%C_RST%
set "IT_ELEV_CMD=call "%IT_LIB%\elevate.bat" :HostWorker"
call "%~f0" :RunElevated
exit /b %errorlevel%

:ConsoleHere
call :HostWorker
exit /b %errorlevel%

:ConsoleDry
echo   [dry-run] %IT_ADV_TGT% console
echo   [dry-run] system chain: %IT_ENV_SYS%
echo   [dry-run] ti chain: %IT_ENV_TIM%
echo   [dry-run] cwd=%IT_ADV_CWD%
exit /b 0

rem ---------------------------------------------------------------- host worker
rem Runs in the elevated window. Builds a host that already runs as SYSTEM,
rem points it at this same script, waits for the verdict, removes the host.

:HostWorker
call "%~dp0env.bat" :Init
call "%~dp0env.bat" :Probe
call "%~dp0env.bat" :Pick
if not defined IT_ADV_TGT set "IT_ADV_TGT=System"
if not defined IT_ADV_CWD set "IT_ADV_CWD=%SystemRoot%"
if not exist "%IT_ADV_CWD%" set "IT_ADV_CWD=%SystemRoot%"
call :PathArg

rem XP: no schtasks /ru SYSTEM, but "at" is served by the task scheduler,
rem which runs as SYSTEM by design.
if "%IT_NT5%"=="1" if "%IT_ADV_TGT%"=="System" goto :HostAt

rem No ScheduledTasks module (Windows 7 and earlier): do not spend a
rem PowerShell start-up just to be told so.
if not "%IT_ENV_PSTASK%"=="1" goto :HostSched

rem ---- method 1: ScheduledTasks cmdlets
:HostTask
if not "%IT_ENV_PSOK%"=="1" goto :HostSched
set "IT_ELEV_DIR=%PUBLIC%\ITToolBox"
if not exist "%IT_ELEV_DIR%" md "%IT_ELEV_DIR%" >nul 2>&1
if not exist "%IT_ELEV_DIR%" set "IT_ELEV_DIR=%TEMP%"
set "RES=%IT_ELEV_DIR%\itb_console.txt"
if exist "%RES%" del /f /q "%RES%" >nul 2>&1

"%IT_ENV_PSX%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0elevate.ps1" -Register -Target %IT_ADV_TGT% -Cwd "%IT_ADV_CWDARG%" -Result "%RES%" 2>nul
set "_RC=%errorlevel%"
if "%_RC%"=="0" goto :HostOk
rem 2 = no ScheduledTasks module, 4 = the service refused the registration.
rem Both mean this link is unusable, not that the job is impossible.
if "%_RC%"=="2" goto :HostSched
if "%_RC%"=="4" goto :HostSched
goto :HostFail

rem ---- method 2: schtasks.exe (Windows 7 and earlier: no ScheduledTasks module)
:HostSched
set "IT_ELEV_DIR=%PUBLIC%\ITToolBox"
if not exist "%IT_ELEV_DIR%" md "%IT_ELEV_DIR%" >nul 2>&1
if not exist "%IT_ELEV_DIR%" set "IT_ELEV_DIR=%TEMP%"
set "RES=%IT_ELEV_DIR%\itb_console.txt"
if exist "%RES%" del /f /q "%RES%" >nul 2>&1

rem The action is a small batch file rather than a long quoted /tr: the task
rem service stores one string, and quotes inside it are the classic source
rem of "the task runs but nothing happens".
set "RUNBAT=%IT_ELEV_DIR%\itb_console.bat"
if exist "%RUNBAT%" del /f /q "%RUNBAT%" >nul 2>&1
>"%RUNBAT%" echo @echo off
>>"%RUNBAT%" echo chcp 936 ^>nul 2^>nul
>>"%RUNBAT%" echo "%IT_ENV_PSX%" -NoProfile -ExecutionPolicy Bypass -File "%IT_LIB%\elevate.ps1" -Target %IT_ADV_TGT% -Cwd "%IT_ADV_CWDARG%" -Result "%RES%"

rem 8.3 name: never contains spaces, so /tr needs no quoting at all.
for %%I in ("%RUNBAT%") do set "RUNSHORT=%%~sI"
if not defined RUNSHORT set "RUNSHORT=%RUNBAT%"

set "TASK=ITToolBox%RANDOM%%RANDOM%"
schtasks /create /tn "%TASK%" /tr "%RUNSHORT%" /sc once /st 00:00 /ru SYSTEM /rl HIGHEST /f >nul 2>&1
if errorlevel 1 goto :HostFail
schtasks /run /tn "%TASK%" >nul 2>&1

rem Poll for the verdict: about one second per round, forty rounds.
set "_N=0"
:HostWait
if exist "%RES%" goto :HostRead
set /a _N+=1
if %_N% geq 40 goto :HostFail
ping -n 2 127.0.0.1 >nul 2>&1
goto :HostWait

:HostRead
set "_RC="
set /p _RC=<"%RES%"
schtasks /delete /tn "%TASK%" /f >nul 2>&1
if exist "%RUNBAT%" del /f /q "%RUNBAT%" >nul 2>&1
if not defined _RC goto :HostFail
if "%_RC%"=="0" goto :HostOk
goto :HostFail

:HostOk
if defined RES if exist "%RES%" del /f /q "%RES%" >nul 2>&1
if defined RUNBAT if exist "%RUNBAT%" del /f /q "%RUNBAT%" >nul 2>&1
exit /b 0

:HostFail
if defined TASK if not "%TASK%"=="" schtasks /delete /tn "%TASK%" /f >nul 2>&1
if defined RUNBAT if exist "%RUNBAT%" del /f /q "%RUNBAT%" >nul 2>&1
if defined RES if exist "%RES%" del /f /q "%RES%" >nul 2>&1
echo.
echo   %C_ERR%%L_AD_TASKFAIL%%C_RST%
exit /b 1

rem ---- method 3: at /interactive, XP only
rem It fires on a minute boundary, so the module tells the user to expect a
rem short wait instead of an instant window.
:HostAt
set "IT_ELEV_DIR=%PUBLIC%\ITToolBox"
if not exist "%IT_ELEV_DIR%" md "%IT_ELEV_DIR%" >nul 2>&1
if not exist "%IT_ELEV_DIR%" set "IT_ELEV_DIR=%TEMP%"
set "RUNBAT=%IT_ELEV_DIR%\itb_console.bat"

>"%RUNBAT%" echo @echo off
>>"%RUNBAT%" echo start "" cmd.exe /k cd /d "%IT_ADV_CWD%"

net start schedule >nul 2>&1
rem _T must be cleared here: entered twice in one session it would keep the
rem first call's clock reading. The :AtTime entry point still accepts an
rem injected _T when it is called directly.
set "_T="
call :AtTime
at %HHMM% /interactive "%RUNBAT%" >nul 2>&1
if errorlevel 1 goto :HostFail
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
if not defined IT_ADMIN call "%~dp0elevate.bat" :CheckAdmin
if not defined IT_ADV_CWD set "IT_ADV_CWD=%CD%"
if not defined IT_ADV_CWD set "IT_ADV_CWD=%SystemRoot%"
if not exist "%IT_ADV_CWD%" set "IT_ADV_CWD=%SystemRoot%"
call :PathArg
call :ProbeEnv
exit /b 0

rem A directory that ends in a backslash would escape the closing quote of a
rem command line handed to powershell.exe ("D:\" reads as D: plus an escaped
rem quote), so the argument form drops the separator. The script puts it back
rem when what it receives is a bare drive letter. The backslash is compared
rem through a variable: if "%X:~-1%"=="\" would end the line with the quote
rem escaped by a backslash from the parser's point of view and misbehave.
:PathArg
set "IT_ADV_CWDARG=%IT_ADV_CWD%"
set "_BS=\"
if "%IT_ADV_CWDARG:~-1%"=="%_BS%" set "IT_ADV_CWDARG=%IT_ADV_CWDARG:~0,-1%"
exit /b 0

rem Environment facts. Skip the PowerShell probe once it has been done: it
rem costs one process start and the answer cannot change mid-session.
:ProbeEnv
if not defined IT_ENV_PS call "%~dp0env.bat" :Init
if not defined IT_ENV_ADM (
    call "%~dp0env.bat" :Probe
    call "%~dp0env.bat" :Pick
)
exit /b 0

rem Drop the output and the marker of the previous run, so an old exit code
rem is never mistaken for this run's result.
:ClearOut
if exist "%IT_ELEV_OUT%" del /f /q "%IT_ELEV_OUT%" >nul 2>&1
if exist "%IT_ELEV_OUT%.done" del /f /q "%IT_ELEV_OUT%.done" >nul 2>&1
exit /b 0

rem Echo what the elevated child wrote. The temporary batch switches to 936,
rem the same code page this window uses, so it can be typed straight out.
:EchoOut
if exist "%IT_ELEV_OUT%" type "%IT_ELEV_OUT%"
exit /b 0

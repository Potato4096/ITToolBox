@echo off
rem ================================================================
rem  elevate.bat - the elevation interface
rem
rem  Job: the ONE place the rest of the project talks to when it needs a
rem  higher identity. The interface below is a contract: modules call it
rem  and never care how the jump is actually made.
rem
rem  Interface (stable - keep these names and return codes):
rem    call elevate.bat :CheckAdmin     set IT_ADMIN / IT_ADMIN_TAG, no prompt
rem    call elevate.bat :Relabel        refresh the labels after a language switch
rem    call elevate.bat :RunElevated    run IT_ELEV_CMD as administrator
rem    call elevate.bat :RunAsAdmin     open an administrator console
rem    call elevate.bat :RunAsSystem    run IT_ELEV_CMD as SYSTEM
rem
rem  Return codes the callers already handle:
rem    0 done   1 failed   2 not available here   1223 UAC cancelled
rem
rem  State of the rebuild:
rem    :RunAsAdmin    done   - walks the chain below
rem    :RunElevated   to do  - returns 1, the body is the same chain
rem    :RunAsSystem   to do  - returns 1, needs a task, not a console
rem
rem  No entry trusts a single method. :RunAsAdmin walks:
rem
rem    method 1   elevate.ps1   Start-Process -Verb RunAs
rem    method 2   elevate.vbs   ShellExecute "runas"
rem
rem  Method 1 is tried first and never pre-checked. A missing or blocked
rem  PowerShell costs one failed start and then the chain moves on, which
rem  is cheaper and more honest than probing for a shell that may still
rem  refuse to do the work. Only two outcomes stop the chain:
rem    0     the console exists, done
rem    1223  the user closed the UAC prompt, and asking again through a
rem          second route would show a prompt they just dismissed
rem  Everything else - 9009 no shell, 1 refused, policy, antivirus -
rem  falls through to the next method.
rem
rem  The engines are separate files on purpose: batch cannot call the
rem  runas verb, and cannot read the Win32 code behind a failure, so the
rem  part that needs an interpreter lives in an interpreter.
rem
rem  Must stay pure ASCII: see the encoding note in ITToolBox.bat.
rem ================================================================

if /i "%~1"==":CheckAdmin"  goto :CheckAdmin
if /i "%~1"==":Relabel"     goto :Relabel
if /i "%~1"==":RunElevated" goto :NotBuilt
if /i "%~1"==":RunAsAdmin"  goto :RunAsAdmin
if /i "%~1"==":RunAsSystem" goto :NotBuilt
exit /b 0

rem ------------------------------------------------------------ permission
rem Not part of the elevation engine: this only reads a fact about the
rem current process (am I already elevated?) and never prompts.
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

rem ------------------------------------------------------------ admin console
rem Opens a console and returns: the caller gets the menu back at once and
rem the user works in the new window. Waiting for it would freeze the menu
rem until that console is closed, which is not what "open a console" means.
:RunAsAdmin
call :Need
if "%IT_ELEV_DRYRUN%"=="1" goto :AdminDry

rem Already elevated: there is no UAC to ask for, so open the same console
rem straight away instead of scoring a pointless success from a prompt
rem that will not appear.
if "%IT_ADMIN%"=="1" goto :AdminHere

rem ---- method 1: PowerShell (not probed, just tried)
"%IT_ENV_PSX%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0elevate.ps1" -Cwd "%IT_ADV_CWDARG%" 2>nul
set "RC=%errorlevel%"
if "%RC%"=="0" exit /b 0
if "%RC%"=="1223" exit /b 1223

rem ---- method 2: WSH, the route that has existed since Windows 98
set "IT_ELEV_CWD=%IT_ADV_CWD%"
cscript //nologo //B "%~dp0elevate.vbs"
set "RC=%errorlevel%"
set "IT_ELEV_CWD="
if "%RC%"=="0" exit /b 0
if "%RC%"=="1223" exit /b 1223
exit /b 1

:AdminHere
rem The title is quoted so start does not take the command as the title.
start "ITToolBox" "%ComSpec%" /k cd /d "%IT_ADV_CWD%"
if errorlevel 1 exit /b 1
exit /b 0

:AdminDry
echo   [dry-run] admin console
echo   [dry-run] chain: ps ^> vbs
echo   [dry-run] cwd=%IT_ADV_CWD%
rem The two values differ only by a trailing separator; printing both is
rem the cheapest way to see that :PathArg did its job on a drive root.
echo   [dry-run] arg=%IT_ADV_CWDARG%
exit /b 0

rem ------------------------------------------------------------ not built
rem One exit for the entries still waiting, so the day each one lands there
rem is exactly one place that stops returning here. The command itself is
rem left untouched in IT_ELEV_CMD: dropping it here would hide a caller bug
rem during the rebuild.
:NotBuilt
rem The caller may not have set up colours (called from an outside script).
if not defined C_DESC set "C_DESC="
if not defined C_ERR  set "C_ERR="
if not defined C_RST  set "C_RST="
echo.
echo   %C_ERR%%L_EL_TODO%%C_RST%
exit /b 1

rem ------------------------------------------------------------ helpers
rem Everything a command entry needs before it can pick a method. Cheap on
rem purpose: env.bat :Init only reads file existence, no child process.
:Need
if not defined IT_NT5 call "%~dp0os.bat" :Init
if not defined IT_ADMIN call "%~dp0elevate.bat" :CheckAdmin
call "%~dp0env.bat" :Init
if not defined IT_ADV_CWD set "IT_ADV_CWD=%CD%"
if not defined IT_ADV_CWD set "IT_ADV_CWD=%SystemRoot%"
if not exist "%IT_ADV_CWD%" set "IT_ADV_CWD=%SystemRoot%"
call :PathArg
exit /b 0

rem powershell.exe reads a backslash before the closing quote as an escape,
rem so -Cwd "D:\" arrives as a broken argument and the whole call fails for
rem the wrong reason. Hand over the path without its trailing separator and
rem let the shell put it back. A drive root keeps its backslash, because
rem "D:" alone means "wherever D: was last", not "the root of D:".
:PathArg
set "IT_ADV_CWDARG=%IT_ADV_CWD%"
setlocal EnableDelayedExpansion
set "_P=!IT_ADV_CWDARG!"
if "!_P:~-1!"=="\" if not "!_P:~3!"=="" set "_P=!_P:~0,-1!"
endlocal & set "IT_ADV_CWDARG=%_P%"
exit /b 0

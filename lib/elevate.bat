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
rem    call elevate.bat :RunAsTrustedInstaller
rem                                     open a TrustedInstaller console
rem
rem  Return codes the callers already handle:
rem    0 done   1 failed   2 not available here
rem    1223 cancelled - the UAC prompt was dismissed, or a warning was not
rem         confirmed. Both mean "nothing happened", which is how the pages
rem         already read it. A TrustedInstaller run can answer 1223 twice:
rem         once for its own notice, once for the SYSTEM one behind it.
rem
rem  There is no "go on in the other window" answer any more. :RunAsSystem
rem  used to send the user to an administrator console when it needed a
rem  token; now it borrows the token itself, runs what it needs to run, and
rem  finishes in the window it was called from. Nobody is asked to repeat a
rem  step, and no window appears that the user did not ask for.
rem
rem  Rebuild state - all four entries are built now:
rem    :RunElevated            built   elevated hidden cmd + result files
rem    :RunAsAdmin             built   elevate-admin.ps1  ->  elevate-admin.vbs
rem    :RunAsSystem            built   cmd schtasks  ->  elevate-system.vbs
rem    :RunAsTrustedInstaller  built   the same task, then a token copy
rem
rem  Three of the four make a jump of their own. The fourth - a SYSTEM
rem  console on the desktop - needed no jump, only a different command in
rem  IT_ELEV_CMD, so it lives where the command is chosen, modules\admin.bat,
rem  and not in the layer that owns the jump.
rem
rem  TrustedInstaller does get an entry here, even though it also ends in
rem  "a different command". Three things make it a jump rather than a
rem  command: it names a different account, so it needs a notice of its own;
rem  it does not exist on XP, so there is an availability answer of its own;
rem  and its failure mode is worse than SYSTEM's. A module that had to spell
rem  those three correctly would be owning the jump.
rem
rem  A TrustedInstaller run is two jumps in a row, and it warns twice: its
rem  own notice first (:TIConfirm), then the SYSTEM one from :RunAsSystem,
rem  because the token copy underneath needs SYSTEM borrowed first. The two
rem  pages are not one page split in two - they name different accounts, the
rem  acts they describe differ, and the damage each one warns about is not
rem  the same, so each asks and is answered on its own.
rem
rem  Why the administrator jump is two methods, in this order:
rem
rem    method 1   ps1    elevate-admin.ps1  Start-Process -Verb RunAs
rem    method 2   vbs    elevate-admin.vbs  ShellExecute "runas"
rem
rem  Both are the same jump - the shell's "runas" verb, which is what puts
rem  the UAC prompt on screen - reached through two different hosts. Batch
rem  itself cannot raise a prompt: the verb belongs to the shell, and
rem  getting at it needs a script host. PowerShell comes first because it
rem  is the host that is still there on the locked-down school images this
rem  tool is for; WSH is the one group policy most often switches off, so
rem  it is the fallback rather than the first attempt.
rem
rem  Neither route is pre-probed. A missing binary costs one failed start
rem  and the chain moves on, which is cheaper and more honest than probing
rem  for a host that may still refuse to do the work. Only one answer stops
rem  the chain: 1223, the user closed the prompt, and asking again through
rem  the other route would re-open what they have just dismissed.
rem
rem  Both routes also understand IT_ELEV_HIDDEN=1: /c instead of /k, and a
rem  window that never appears. That is not a third method, it is a shape -
rem  the SYSTEM entry sets it when it borrows a token for three scheduler
rem  calls and has no reason to put a console on screen at all.
rem
rem  XP and 2003 have no UAC, so the ps1 route answers 3 ("not usable
rem  here") instead of failing, and the chain falls through to vbs, whose
rem  verb is the old logon dialog on those systems.
rem
rem  Test hooks (read here, set by the caller):
rem    IT_ELEV_DRYRUN=1     print the plan and the chain, run nothing
rem    IT_ELEV_NOPS=1       skip method 1, so the vbs route can be exercised
rem    IT_ELEVATE_FAKE_ADMIN=1  answer "already elevated" without probing
rem    IT_ELEV_PSX=<path>   use that file instead of powershell.exe
rem    IT_ELEV_CS=<path>    use that file instead of cscript.exe
rem    IT_SYS_WAIT=<passes> how many seconds to wait for a SYSTEM result
rem    IT_ELEV_WAIT=<passes> how many seconds to wait for an elevated answer
rem    IT_SYS_YES=1         skip the SYSTEM warning and its countdown (tests)
rem    IT_ELEV_HIDDEN=1     start the elevated shell hidden, and with /c
rem  The path overrides exist so a chain can be driven end to end without a
rem  real prompt or a real scheduler: point them at stubs that record the
rem  call and choose an exit code.
rem
rem  TrustedInstaller has no batch route at all: the jump is a token
rem  duplication. It runs on the SYSTEM task, which gives the process the
rem  four privileges the copy needs, and then one script takes the service's
rem  token and puts a console on the desktop with it.
rem
rem  Must stay pure ASCII: see the encoding note in ITToolBox.bat.
rem ================================================================

if /i "%~1"==":CheckAdmin"  goto :CheckAdmin
if /i "%~1"==":Relabel"     goto :Relabel
if /i "%~1"==":RunElevated" goto :RunElevated
if /i "%~1"==":RunAsAdmin"  goto :RunAsAdmin
if /i "%~1"==":RunAsSystem" goto :RunAsSystem
if /i "%~1"==":RunAsTrustedInstaller" goto :RunAsTrustedInstaller
exit /b 0

rem ------------------------------------------------------------ permission
rem Not part of the elevation engine: this only reads a fact about the
rem current process (am I already elevated?) and never prompts, so it
rem survives the rewrite unchanged.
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
call :AdminJob
if "%IT_ELEV_DRYRUN%"=="1" goto :AdminDry

rem Already elevated: there is no prompt to raise, so open the same console
rem straight away instead of scoring a success from a prompt that will not
rem appear.
if "%IT_ADMIN%"=="1" goto :AdminHere

rem ---- method 1: PowerShell, Start-Process -Verb RunAs
rem The same verb the vbs route uses, reached through the host that is still
rem standing on the images this tool runs on. Its output is thrown away: a
rem rejected prompt prints a stack trace at the console, and the return code
rem already says everything the caller needs to know.
:AdminPs
if defined IT_ELEV_NOPS goto :AdminVbs
if not defined IT_ELEV_PSX set "IT_ELEV_PSX=%IT_ENV_PSX%"
if not defined IT_ELEV_PSX goto :AdminVbs
if not exist "%IT_ELEV_PSX%" goto :AdminVbs
if not exist "%~dp0elevate-admin.ps1" goto :AdminVbs
rem call, not a bare invocation: powershell.exe needs no call, but the test
rem hook points at a .cmd wrapper, and a bare .cmd would end this script
rem instead of returning a value to it.
call "%IT_ELEV_PSX%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0elevate-admin.ps1" >nul 2>&1
set "RC=%errorlevel%"
if "%RC%"=="0" exit /b 0
if "%RC%"=="1223" exit /b 1223

rem ---- method 2: the shell's runas verb, through WSH
:AdminVbs
call :AdminScript
if not defined IT_ELEV_CS exit /b 2
call "%IT_ELEV_CS%" //nologo //B "%~dp0elevate-admin.vbs"
set "RC=%errorlevel%"
if "%RC%"=="0" exit /b 0
if "%RC%"=="1223" exit /b 1223
exit /b 1

:AdminHere
rem The title is quoted so start does not take the command as the title.
if defined IT_ELEV_CONS (
    start "ITToolBox" "%ComSpec%" /k call "%IT_ELEV_CONS%"
) else (
    start "ITToolBox" "%ComSpec%" /k cd /d "%IT_ADV_CWD%"
)
if errorlevel 1 exit /b 1
exit /b 0

:AdminDry
echo   [dry-run] admin console
echo   [dry-run] chain: ps1 ^> vbs
if defined IT_ELEV_PSX echo   [dry-run] ps1=%IT_ELEV_PSX%
if not defined IT_ELEV_PSX echo   [dry-run] ps1=%IT_ENV_PSX%
echo   [dry-run] cwd=%IT_ADV_CWD%
if defined IT_ELEV_CONS echo   [dry-run] console=%IT_ELEV_CONS%
if defined IT_ELEV_CONS type "%IT_ELEV_CONS%"
exit /b 0

rem ------------------------------------------------------------ admin command
rem One command, one administrator token, answer back in this window. This is
rem the entry every module uses for "an action that needs administrator": it
rem looks like a plain call, so the menus never show that a jump happened.
rem
rem Two shapes, one plan:
rem
rem   already administrator   run the file right here. No prompt, no window,
rem                           the output lands where the user is used to it
rem   not administrator       borrow a token (the same pair of hosts the
rem                           console entry uses), run the file in a hidden
rem                           elevated shell, then read the files it left -
rem                           output and answer - and print them here
rem
rem Why a file and not the command line: the commands these modules send are
rem chains (netsh ... & netsh ...) and some carry quotes. A command line
rem would have to survive cmd's own parse twice - once here, once in the
rem elevated shell - and a file survives it zero times. Same reason the
rem SYSTEM entry writes one.
rem
rem Why the elevated shell is hidden: the point is the command, not a window.
rem The user still gets one UAC prompt (that is the prompt, there is no way
rem around it), but no console flashes on screen, and the output comes back
rem here instead of disappearing with it.
rem
rem 1223 means the prompt was dismissed, exactly as in the console entry: the
rem command did not run.
:RunElevated
call :Need
if not defined IT_ELEV_CMD exit /b 1
rem Cleared here, not only in :ElevClean: an earlier in-place run that ended
rem on one of the early exits below would otherwise leave the next call
rem thinking it should print into this console instead of capturing.
set "IT_ELEV_SHOW="
rem The probe inside :ElevPrep can be refused - that is one of its answers, not
rem an error to show - so its output is discarded here.
call :ElevPrep 2>nul
if "%IT_ELEV_DRYRUN%"=="1" goto :ElevDry
if "%IT_ADMIN%"=="1" goto :ElevHere

rem ---- borrow a token, run hidden, read the answer back
call :ElevScript
if not exist "%IT_ELEV_RUN%" exit /b 1
set "IT_ELEV_HIDDEN=1"
set "IT_ELEV_JOBFILE=%IT_ELEV_RUN%"
call :RunAsAdmin
set "RC=%errorlevel%"
set "IT_ELEV_HIDDEN="
set "IT_ELEV_JOBFILE="
set "IT_ELEV_CONS="
if "%RC%"=="1223" (set "IT_ELEV_SHOW=" & exit /b 1223)
if not "%RC%"=="0" (set "IT_ELEV_SHOW=" & exit /b 1)

rem Wait for the answer file, then show what the command printed. The
rem command may still be running: that is reported, not treated as a
rem failure - the work was started and nothing about it was refused.
call :ElevHear
if errorlevel 1 goto :ElevSlow
set "IT_ELEV_CODE="
set /p "IT_ELEV_CODE="<"%IT_ELEV_RC%"
set "IT_ELEV_CODE=%IT_ELEV_CODE: =%"
set "IT_ELEV_SIZE=0"
if exist "%IT_ELEV_OUT%" for %%A in ("%IT_ELEV_OUT%") do set "IT_ELEV_SIZE=%%~zA"
if not "%IT_ELEV_SIZE%"=="0" type "%IT_ELEV_OUT%"
call :ElevClean
if "%IT_ELEV_CODE%"=="0" exit /b 0
exit /b 1

:ElevSlow
echo.
echo   %C_WARN%%L_EL_SLOW%%C_RST%
exit /b 0

rem Already administrator: the file runs here, output and all, and its exit
rem code becomes ours. Nothing is hidden and nothing is captured, so this is
rem also the faster path on the machines where the toolbox was started from
rem an elevated console to begin with.
:ElevHere
set "IT_ELEV_SHOW=1"
call :ElevScript
if not exist "%IT_ELEV_RUN%" exit /b 1
call "%IT_ELEV_RUN%"
set "RC=%errorlevel%"
call :ElevClean
exit /b %RC%

:ElevDry
echo   [dry-run] admin command
echo   [dry-run] chain: ps1 ^> vbs (only when the token has to be borrowed)
echo   [dry-run] command=%IT_ELEV_CMD%
echo   [dry-run] cwd="%IT_ADV_CWD%"
echo   [dry-run] user-admin=%IT_ADMIN%
echo   [dry-run] file=%IT_ELEV_RUN%
exit /b 0

rem The three paths this entry owns. %SystemRoot%\Temp first for the same
rem reason the SYSTEM entry uses it, %TEMP% as the fallback - and the fallback
rem is honest here as well: a result in the wrong place still beats none.
rem They are removed before the run, never after only: a leftover answer would
rem be read as this run's answer, which is the one mistake this pattern can
rem make and not notice.
:ElevPrep
set "IT_ELEV_DIR=%SystemRoot%\Temp"
>"%IT_ELEV_DIR%\itb_elev_probe.tmp" echo x
if not exist "%IT_ELEV_DIR%\itb_elev_probe.tmp" set "IT_ELEV_DIR=%TEMP%"
if exist "%IT_ELEV_DIR%\itb_elev_probe.tmp" del /f /q "%IT_ELEV_DIR%\itb_elev_probe.tmp" >nul 2>&1
if not defined IT_ELEV_DIR set "IT_ELEV_DIR=%TEMP%"
set "IT_ELEV_RUN=%IT_ELEV_DIR%\itb_elev_run.cmd"
set "IT_ELEV_OUT=%IT_ELEV_DIR%\itb_elev_out.txt"
set "IT_ELEV_RC=%IT_ELEV_DIR%\itb_elev_rc.txt"
if not defined IT_ELEV_WAIT set "IT_ELEV_WAIT=60"
del /f /q "%IT_ELEV_RUN%" "%IT_ELEV_OUT%" "%IT_ELEV_RC%" >nul 2>&1
exit /b 0

rem The file: move to the caller's directory, run the command, and say how it
rem went - in the answer file, because a hidden process has no other voice.
rem The two shapes differ in one line: captured output when the command runs
rem behind a hidden window, no redirection when it runs in this console.
rem
rem The exit codes exist for the in-place shape; the files exist for the
rem hidden one. Both are written either way - one extra line in a generated
rem file is cheaper than two generators to keep in step.
rem
rem goto with a label rather than "if errorlevel 1 (...)": the parenthesis
rem form is fine in a written file, but the label reads the same as well and
rem cannot be broken by a command that ends in a bracket.
:ElevScript
setlocal EnableDelayedExpansion
>"!IT_ELEV_RUN!" echo @echo off
>>"!IT_ELEV_RUN!" echo cd /d "!IT_ADV_CWD!"
if "!IT_ELEV_SHOW!"=="1" (
    >>"!IT_ELEV_RUN!" echo !IT_ELEV_CMD!
) else (
    >>"!IT_ELEV_RUN!" echo ^(!IT_ELEV_CMD!^) ^>"!IT_ELEV_OUT!" 2^>^&1
)
>>"!IT_ELEV_RUN!" echo if errorlevel 1 goto itb_elev_fail
>>"!IT_ELEV_RUN!" echo ^>"!IT_ELEV_RC!" echo 0
>>"!IT_ELEV_RUN!" echo exit /b 0
>>"!IT_ELEV_RUN!" echo :itb_elev_fail
>>"!IT_ELEV_RUN!" echo ^>"!IT_ELEV_RC!" echo 1
>>"!IT_ELEV_RUN!" echo exit /b 1
endlocal
exit /b 0

rem One second per pass, IT_ELEV_WAIT passes: a hidden shell has to raise the
rem prompt, start, run and write. Anything slower than a minute is not a slow
rem command but a prompt nobody answered.
:ElevHear
set /a IT_ELEV_N=0
:ElevHearLoop
if exist "%IT_ELEV_RC%" exit /b 0
set /a IT_ELEV_N+=1
if %IT_ELEV_N% GEQ %IT_ELEV_WAIT% exit /b 1
ping -n 2 127.0.0.1 >nul 2>&1
goto :ElevHearLoop

rem Three files, all this entry's own. Gone before the next run even if this
rem one was interrupted: a stale answer is the failure mode that cannot be
rem noticed later.
:ElevClean
del /f /q "%IT_ELEV_RUN%" "%IT_ELEV_OUT%" "%IT_ELEV_RC%" >nul 2>&1
set "IT_ELEV_SHOW="
exit /b 0

rem ------------------------------------------------------------ SYSTEM command
rem Runs one command under SYSTEM and brings its output back. Same shape as
rem the console above - one method chain, one command, one return code - but
rem a different bridge: batch cannot create a SYSTEM process, elevation stops
rem at administrator, and the Task Scheduler is the only thing a plain .bat can
rem reach that hands out that token.
rem
rem   method 1   schtasks /create /ru SYSTEM   plain cmd, XP and later
rem   method 2   elevate-system.vbs            WSH retries the same call
rem
rem Two methods, not three: there used to be a third one built on the
rem scheduled-task cmdlets, and it went with the rest of the PowerShell
rem surface here. The one thing it bought - an action that never passes
rem through schtasks parsing - is now bought by the runner file below, for
rem every command and not just the long ones, so it is still not a route of
rem its own.
rem
rem The action handed to the scheduler is always a runner file, never the
rem command itself. One path, not two: /tr accepts 261 characters and refuses
rem the whole registration past that without saying anything useful, so a
rem command of any length has to travel the same way - the command goes into
rem a file next to the result files and /tr carries the file.
rem
rem It costs one small file per run, and it buys three things the direct
rem form could not have: the length limit stops being a case to think about,
rem the working directory can be quoted so a folder with a space in it works,
rem and the command is a line in a file instead of an argument that has to
rem survive the scheduler's parse. See :SysRunner.
rem
rem Nothing here is tied to a session. The task is registered to run whether
rem or not anybody is logged on, so the command runs wherever the scheduler
rem puts it - which is all a command needs. A SYSTEM console somebody has to
rem look at would need the interactive logon type instead; that is a
rem different entry, and it is not this one.
rem
rem The result comes back through files: a scheduled process sits in another
rem tree, so there is no handle to wait on, and the exit code has to be
rem written down by the command itself.
rem
rem An administrator token is required - registering a SYSTEM task is itself
rem an administrative act - and this entry borrows one on its own rather than
rem telling the user to go and open a console (see :SysBorrow).
rem
rem And because SYSTEM is the one identity that can wreck an installation
rem without leaving a way back, nothing here starts until the user has been
rem shown what that means and has said yes: see :SysConfirm. The gate sits on
rem this entry, not in the modules, so both callers inherit it and a third
rem one cannot forget it.
rem  Safe mode is the one environment where the bridge itself is gone: the
rem  Task Scheduler service does not run there, so no entry below can
rem  register a SYSTEM task. Answer 2 ("not available here") before the
rem  warning and before any files are written; the module that called has
rem  already shown the safe-mode page, so nothing is printed here.
rem
rem  The error schtasks would have produced in that state is 1707, which
rem  Windows renders as "the network address is invalid" - an RPC endpoint
rem  answer, not a demand for a network connection. Nothing in this layer
rem  opens a socket.
:RunAsSystem
call :Need
if "%IT_ENV_SAFE%"=="1" exit /b 2
call :SysPrep
if "%IT_ELEV_DRYRUN%"=="1" goto :SysDry

rem The gate before anything with a consequence: no task is registered, no
rem runner is written, no UAC prompt is raised and no files are touched until
rem the warning has been read and answered. A "no" here leaves the machine
rem exactly as it was, which is the point of asking first.
call :SysConfirm
if errorlevel 1 exit /b 1223

rem No scheduler, no SYSTEM: this machine cannot do it at all. Checked for
rem every route, including the borrowed one - its job file names the same
rem binary.
if not defined IT_SYS_SCHT set "IT_SYS_SCHT=%SystemRoot%\System32\schtasks.exe"
if not exist "%IT_SYS_SCHT%" exit /b 2

rem Start from nothing: a task left over from an earlier run still holds its
rem definition, and a result file left over would be read as this run's
rem answer - the one mistake this wait can make and never notice. This has to
rem run before the runner is written, not after: the runner is one of the
rem things this cleans.
call :SysClean

rem Always the same route, whatever the command is: write it down, hand the
rem scheduler the file. No length check to get wrong, no second shape to
rem keep working.
call :SysRunner
if not defined IT_SYS_TR exit /b 1

rem Past this point the scheduler is the only thing left to talk to, and it
rem wants an administrator token. Without one, borrow it and come back.
if not "%IT_ADMIN%"=="1" goto :SysBorrow

rem ---- method 1: schtasks, plain cmd
rem /sc once with /st 00:00 is a task that never fires on its own - /run
rem below is the only thing that starts it. /ru SYSTEM needs no password,
rem and leaving the logon type alone is what keeps the command independent
rem of whoever is sitting at the machine.
rem
rem /f first: it replaces a leftover definition, and only Vista and later
rem have it. XP answers "already exists" instead - the delete in :SysClean
rem has just made sure it does not, so the bare form is the fallback there.
rem
rem The scheduler keeps its complaint in a file instead of dropping it in the
rem bin: when both forms are refused the text it wrote is the only thing that
rem says why, and "SYSTEM stopped working" is not an answer anybody can act
rem on.
call "%IT_SYS_SCHT%" /create /tn "%IT_SYS_TASK%" /tr "%IT_SYS_TR%" /sc once /st 00:00 /ru SYSTEM /f >"%IT_SYS_ERR%" 2>&1
if not errorlevel 1 goto :SysStart
call "%IT_SYS_SCHT%" /create /tn "%IT_SYS_TASK%" /tr "%IT_SYS_TR%" /sc once /st 00:00 /ru SYSTEM >"%IT_SYS_ERR%" 2>&1
if not errorlevel 1 goto :SysStart

rem ---- method 2: WSH, the same call from another host
:SysVbs
call :AdminScript
if not defined IT_ELEV_CS goto :SysFail
call "%IT_ELEV_CS%" //nologo //B "%~dp0elevate-system.vbs" >nul 2>&1
if errorlevel 1 goto :SysFail

:SysStart
call "%IT_SYS_SCHT%" /run /tn "%IT_SYS_TASK%" >nul 2>&1
if errorlevel 1 goto :SysFail

rem One second per pass, sixty passes. Passing that does not cancel the
rem work: the command is still real, the caller only wanted it started.
set /a IT_SYS_N=0
:SysWait
if exist "%IT_SYS_RC%" goto :SysRead
set /a IT_SYS_N+=1
if %IT_SYS_N% GEQ %IT_SYS_WAIT% goto :SysSlow
ping -n 2 127.0.0.1 >nul 2>&1
goto :SysWait

:SysRead
set "IT_SYS_CODE="
set /p "IT_SYS_CODE="<"%IT_SYS_RC%"
rem The answer is one character, but a file written by a hand-edited task
rem could carry a space as well. Nothing else in it ever matters here.
set "IT_SYS_CODE=%IT_SYS_CODE: =%"
set "IT_SYS_SIZE=0"
if exist "%IT_SYS_OUT%" for %%A in ("%IT_SYS_OUT%") do set "IT_SYS_SIZE=%%~zA"
if "%IT_SYS_SIZE%"=="0" echo   %C_DESC%%L_AD_SYS_NONE%%C_RST%
if not "%IT_SYS_SIZE%"=="0" type "%IT_SYS_OUT%"
if defined IT_SYS_CODE if not "%IT_SYS_CODE%"=="0" echo   %C_WARN%%L_AD_SYS_CODE%%C_RST% %IT_SYS_CODE%
call :SysClean
exit /b 0

rem Still no result: the scheduled command outlived the wait. No cleanup on
rem purpose - the task may be writing its files right now.
:SysSlow
echo.
echo   %C_WARN%%L_AD_SYS_SLOW%%C_RST%
exit /b 0

rem -------------------------------------------------- TrustedInstaller
rem The one identity above SYSTEM. It is reached on the same task, and the
rem last step is not a scheduler call but a token copy: the service process
rem owns the token, and only a process holding SeDebugPrivilege can ask for
rem a duplicate of it. SYSTEM holds that privilege enabled, an administrator
rem holds it trimmed, which is why the task comes first and the copy second.
rem
rem The work is all :RunAsSystem's - task, wait, output, cleanup - but the
rem asking is not. This entry shows its own notice first (:TIConfirm), and
rem :RunAsSystem then shows the SYSTEM one, so a TrustedInstaller run is two
rem warnings and two answers before anything happens. That is the honest
rem shape: the user is consenting to two borrowed identities, not one, and
rem merging the pages would make one answer stand for both.
rem
rem 2 is answered here, before anything is written or asked: XP and 2003
rem have no TrustedInstaller (the account arrived with the Vista servicing
rem stack), a stripped image may have lost it, and without a script host
rem there is no engine for the copy at all.
:RunAsTrustedInstaller
call :Need
if "%IT_ENV_SAFE%"=="1" exit /b 2
if "%IT_NT5%"=="1" exit /b 2
if not "%IT_ENV_TI%"=="1" exit /b 2
if not "%IT_ENV_PS%"=="1" exit /b 2
set "IT_TI_FILE=%~dp0elevate-desktop.ps1"
if not exist "%IT_TI_FILE%" exit /b 2

rem The same entry script as the SYSTEM console, told which token to take.
rem The taking itself is lib\elevate-token.ps1's job; the entry only asks
rem for the other account and then moves the result onto the desktop.
rem Both paths are quoted: this travels as one line inside the runner file,
rem where a quote costs nothing.
set "IT_ELEV_CMD="%IT_ENV_PSX%" -NoProfile -ExecutionPolicy Bypass -File "%IT_TI_FILE%" -Account ti"

rem Two stops, in the order the work happens. This one is the account the
rem user asked for; :RunAsSystem asks about SYSTEM on its own a moment later,
rem because borrowing that token is a separate act with a separate risk and
rem deserves its own answer. Nothing is written and no task is registered
rem until both are through.
call :TIConfirm
if errorlevel 1 exit /b 1223

rem The SYSTEM page prints the command line it is about to run, verbatim -
rem the whole powershell call with its arguments. It is long enough to wrap
rem in an eighty column console, and that is fine: a notice that paraphrases
rem the command is asking the user to trust the summary instead of the line
rem that actually runs. What is shown and what is executed are the same
rem string, so there is nothing here to leave behind either.
call :RunAsSystem
exit /b %errorlevel%

rem Registering a SYSTEM task is an administrative act, so a standard user
rem cannot reach the scheduler at all. What is missing is not a console -
rem nobody is going to type in it - it is one command run with an
rem administrator token. So this entry borrows a token for exactly that,
rem and opens no window of its own.
rem
rem The three scheduler calls are written into a job file and the job is
rem started elevated with the window hidden (see :SysJob). The borrowing
rem process then waits for the answer in a file, because a hidden process
rem has no other way to say anything:
rem
rem   itb_sys_ready.txt   0 = task registered and started, 1 = it was not
rem   itb_sys_err.txt     whatever the scheduler said about it
rem
rem After that the wait for the result runs here, in the window the user is
rem already looking at. There is nothing to hand over and nothing to do
rem twice: one click, one prompt, one console at the end - the SYSTEM one.
rem
rem The elevation is the console entry's chain with IT_ELEV_HIDDEN=1, which
rem tells both hosts to stay out of sight. Only 1223 comes back from it as a
rem separate answer: the user dismissed the prompt, and no further route
rem should ask again.
rem
rem One thing can go wrong here that the visible route could not: the two
rem sides must agree on the directory. They do, because every path this job
rem carries is absolute - the elevated process never probes for one.
:SysBorrow
call :SysJob
if not exist "%IT_SYS_OPFILE%" exit /b 1
set "IT_ELEV_HIDDEN=1"
set "IT_ELEV_JOBFILE=%IT_SYS_OPFILE%"
call :RunAsAdmin
set "RC=%errorlevel%"
set "IT_ELEV_HIDDEN="
set "IT_ELEV_JOBFILE="
if "%RC%"=="1223" exit /b 1223
if not "%RC%"=="0" exit /b 1
call :SysHear
if errorlevel 1 exit /b 1
rem Registered and running: the rest of the work happens here, in this same
rem window. :SysStart is the step the borrowed job has just done, so the
rem wait below is where both routes meet.
goto :SysWait

rem Wait for the hidden process to say whether the task is running. Thirty
rem passes of one second: registering a task is a single scheduler call, and
rem anything slower than half a minute is not a slow scheduler but a prompt
rem nobody answered.
rem
rem The answer is one character, read the same way the result file is read:
rem a hand-edited task could leave a space in it, nothing else matters.
:SysHear
set /a IT_SYS_N=0
:SysHearLoop
if exist "%IT_SYS_READY%" goto :SysHearRead
set /a IT_SYS_N+=1
if %IT_SYS_N% GEQ 30 goto :SysFail
ping -n 2 127.0.0.1 >nul 2>&1
goto :SysHearLoop

:SysHearRead
set "IT_SYS_OK="
set /p "IT_SYS_OK="<"%IT_SYS_READY%"
set "IT_SYS_OK=%IT_SYS_OK: =%"
if not "%IT_SYS_OK%"=="0" goto :SysFail
exit /b 0

rem The job the hidden window runs: exactly the three calls this entry would
rem have made itself, in the same order, with the same two-attempt shape.
rem Everything in it is an absolute path - the process reading it never has
rem to work out where it is standing.
rem
rem Written with delayed expansion so the task line and the paths land as
rem text; the > in front of each redirect is escaped, because here it is a
rem character being written and not a redirect of this line. What the file
rem ends up holding is what :SysStart does below, one statement per line.
rem
rem A failure to write leaves no job file, which :SysBorrow reads as "nothing
rem to run" and reports as a failed attempt.
:SysJob
setlocal EnableDelayedExpansion
set "_OP=!IT_SYS_OPFILE!"
>"!_OP!" echo @echo off
>>"!_OP!" echo call "!IT_SYS_SCHT!" /create /tn "!IT_SYS_TASK!" /tr "!IT_SYS_TR!" /sc once /st 00:00 /ru SYSTEM /f ^>"!IT_SYS_ERR!" 2^>^&1
>>"!_OP!" echo if not errorlevel 1 goto :made
>>"!_OP!" echo call "!IT_SYS_SCHT!" /create /tn "!IT_SYS_TASK!" /tr "!IT_SYS_TR!" /sc once /st 00:00 /ru SYSTEM 2^>^>"!IT_SYS_ERR!"
>>"!_OP!" echo if errorlevel 1 goto :no
>>"!_OP!" echo :made
>>"!_OP!" echo call "!IT_SYS_SCHT!" /run /tn "!IT_SYS_TASK!" ^>"!IT_SYS_ERR!" 2^>^&1
>>"!_OP!" echo if errorlevel 1 goto :no
>>"!_OP!" echo ^>"!IT_SYS_READY!" echo 0
>>"!_OP!" echo exit /b 0
>>"!_OP!" echo :no
>>"!_OP!" echo ^>"!IT_SYS_READY!" echo 1
>>"!_OP!" echo exit /b 1
endlocal
exit /b 0

:SysFail
rem What the scheduler said, before the evidence is cleaned away. Empty or
rem missing is normal when the failure came from somewhere else.
if exist "%IT_SYS_ERR%" for %%A in ("%IT_SYS_ERR%") do if not "%%~zA"=="0" type "%IT_SYS_ERR%"
call :SysClean
exit /b 1

:SysDry
setlocal DisableDelayedExpansion
echo   [dry-run] system command
echo   [dry-run] chain: schtasks ^> vbs
echo   [dry-run] task=%IT_SYS_TASK%
echo   [dry-run] action=cmd /c (short name of) %IT_SYS_RUN%
echo   [dry-run] command=%IT_SYS_CMD%
echo   [dry-run] cwd="%IT_ADV_CWD%"
echo   [dry-run] job=%IT_SYS_OPFILE%
echo   [dry-run] confirm=%IT_SYS_YES% (empty means: warning + 5s wait, then ask)
echo   [dry-run] user-admin=%IT_ADMIN%
endlocal
exit /b 0

rem ------------------------------------------------------------ admin helpers
rem The inner console: a file, not a command line. It carries the caller's
rem working directory and, when the caller set one, the command to run
rem there. Both would have to survive start, cmd and a UAC launch at once,
rem and a file is the one place that costs nothing to get right.
rem
rem IT_ELEV_JOB is spent here on purpose. It belongs to the call that set
rem it, and a leftover value would silently send the next "open a console"
rem to the advanced section as well.
rem
rem A caller that wrote its own job file hands it over through
rem IT_ELEV_JOBFILE and skips the generation below: the SYSTEM route's job
rem is three scheduler calls, not a cd plus one command line.
:AdminJob
if defined IT_ELEV_JOBFILE if exist "%IT_ELEV_JOBFILE%" (
    set "IT_ELEV_CONS=%IT_ELEV_JOBFILE%"
    set "IT_ELEV_JOB="
    exit /b 0
)
set "IT_ELEV_CONS=%TEMP%\itb_admin_job.cmd"
if not defined TEMP set "IT_ELEV_CONS=%SystemRoot%\Temp\itb_admin_job.cmd"
if exist "%IT_ELEV_CONS%" del /f /q "%IT_ELEV_CONS%" >nul 2>&1
> "%IT_ELEV_CONS%" echo @echo off
>>"%IT_ELEV_CONS%" echo cd /d "%IT_ADV_CWD%"
if defined IT_ELEV_JOB >>"%IT_ELEV_CONS%" echo %IT_ELEV_JOB%
set "IT_ELEV_JOB="
if not exist "%IT_ELEV_CONS%" set "IT_ELEV_CONS="
exit /b 0

rem cscript is the console host: no window of its own, and //B keeps WSH from
rem showing its own error boxes. wscript is the same engine with the same
rem switches, so a machine that only has that one is still covered.
:AdminScript
if defined IT_ELEV_CS exit /b 0
set "IT_ELEV_CS=%SystemRoot%\System32\cscript.exe"
if exist "%IT_ELEV_CS%" exit /b 0
set "IT_ELEV_CS=%SystemRoot%\System32\wscript.exe"
if exist "%IT_ELEV_CS%" exit /b 0
set "IT_ELEV_CS="
exit /b 0

rem ------------------------------------------------------------ sys: consent
rem The only entry in this tool that can break a machine and cannot undo it
rem asks before it starts, and the question costs time on purpose. Five
rem seconds with the warning on screen is long enough to read the first
rem line and short enough that somebody who meant to do this is not punished
rem for it.
rem
rem The countdown is ping, not timeout: timeout.exe does not exist on XP, and
rem a missing command returns at once - a five second wait that is not one is
rem worse than no wait at all. One pass of ping -n 2 against loopback takes
rem about a second, so the loop is the delay.
rem
rem Nothing is skipped by answering yes: this is a question, not a lock.
rem Ctrl+C still stops everything, and an empty answer - including end of
rem input - counts as no, because the ambiguous key should land on the safe
rem side. Only IT_SYS_YES=1 passes without asking, and that is a test hook,
rem not a setting.
rem
rem 1223 is reused for "the user said no". The callers already print their
rem cancelled page for it, and it is the same answer a dismissed UAC prompt
rem gives: nothing happened, and nothing is wrong with the machine.
rem -------------------------------------------------------- ti: consent
rem TrustedInstaller gets a notice of its own rather than a paragraph bolted
rem onto SYSTEM's. The two pages name different accounts, describe different
rem acts and warn about different damage: this one copies the token of a
rem servicing process and opens a console with it; the SYSTEM page registers
rem a task and runs it. One answer could not be a yes to both, and a single
rem block of text would have to explain an account the user is not being
rem asked about yet.
rem
rem So a TrustedInstaller run shows both, in the order the work happens: this
rem page first (:RunAsTrustedInstaller calls it), the SYSTEM page second
rem (:RunAsSystem asks on its own, exactly as it does for a plain SYSTEM run).
rem Each keeps its own countdown and its own answer; a no at either stop
rem leaves the machine untouched, and the caller sees the same 1223.
rem
rem IT_SYS_YES=1 skips both, as it always did - a test hook, not a setting.
rem The dry-run branch reports the page and stops, so a dry run still walks
rem both notices instead of quietly testing only the second.
:TIConfirm
if "%IT_SYS_YES%"=="1" exit /b 0
if "%IT_ELEV_DRYRUN%"=="1" (
    echo   [dry-run] warning 1 of 2: TrustedInstaller
    echo   [dry-run] command=%IT_ELEV_CMD%
    exit /b 0
)
setlocal DisableDelayedExpansion
echo.
echo   %C_ERR%----------------------------------------------------------------%C_RST%
echo   %C_ERR% %L_EL_TI_T%%C_RST%
echo   %C_ERR%----------------------------------------------------------------%C_RST%
echo.
echo   %L_EL_TI_1%
echo   %L_EL_TI_2%
echo.
echo   %L_EL_TI_3%
echo   %L_EL_TI_4%
echo.
echo   %L_EL_TI_5%
echo.
echo   %L_EL_TI_6%
echo   %L_EL_TI_7%
echo.
echo   %L_EL_TI_8%
echo.
echo   %L_EL_TI_9%
rem The tail is the one part that is the same work on both pages - the target
rem line, the countdown and the question - so it is written once, below.
rem IT_SYS_CMD is set from IT_ELEV_CMD here because :SysPrep has not run yet.
rem The label names the account, because that is what the command does: it
rem runs as SYSTEM. Both pages say so, and rightly - both run the same
rem command. The console it goes on to open is that command's outcome, not
rem the command, so neither page claims to be opening one.
set "IT_SYS_LABEL=%L_EL_SYS_CMD%"
set "IT_SYS_CMD=%IT_ELEV_CMD%"
set "IT_SYS_ASKKEY=%L_EL_TI_ASK%"
goto :SysConfirmAsk

rem The SYSTEM notice: one account, one act, one answer.
:SysConfirm
if "%IT_SYS_YES%"=="1" exit /b 0
rem Delayed expansion is off for the duration so a language pack may use !
rem in the warning text; nothing here needs it.
setlocal DisableDelayedExpansion
echo.
echo   %C_ERR%----------------------------------------------------------------%C_RST%
echo   %C_ERR% %L_EL_SYS_T%%C_RST%
echo   %C_ERR%----------------------------------------------------------------%C_RST%
echo.
rem Each line is its own paragraph so nothing wraps at 80 columns: the text
rem is written to fit, not left for the console to break. Two blanks, one
rem after the account description and one before the prompt, separate what
rem is being done from what it costs from what is being asked.
echo   %L_EL_SYS_1%
echo   %L_EL_SYS_2%
echo   %L_EL_SYS_3%
echo.
echo   %L_EL_SYS_4%
echo.
echo   %L_EL_SYS_5%
echo   %L_EL_SYS_6%
echo.
echo   %L_EL_SYS_7%
echo.
echo   %L_EL_SYS_8%
set "IT_SYS_ASKKEY=%L_EL_SYS_ASK%"
goto :SysConfirmAsk

rem The tail both notices share. They differ in what they say, not in how an
rem answer is read, so the "only y means yes" rule is written here once: a
rem second copy of it is a second place for the two pages to drift apart.
rem
rem IT_SYS_LABEL and IT_SYS_ASKKEY are what the page above left behind. Both
rem are set inside its setlocal, so they are gone again once the answer is
rem in and cannot colour the notice that follows.
:SysConfirmAsk
echo.
call :ConfirmLine
echo.
<nul set /p "=%L_EL_SYS_WAIT% "
rem The trailing space is inside the quotes on purpose: set /p keeps it, so
rem the numbers come out separated instead of as one run-together "54321".
for /l %%N in (5,-1,1) do (
    <nul set /p "=%%N "
    ping -n 2 127.0.0.1 >nul
)
echo.
echo.
set "IT_SYS_OK="
set /p "IT_SYS_OK=%IT_SYS_ASKKEY% "
if /i "%IT_SYS_OK%"=="y" goto :SysConfirmYes
if /i "%IT_SYS_OK%"=="yes" goto :SysConfirmYes
rem No message here: every caller already has a page for 1223 and prints it
rem on its own blank line. Two sentences saying "nothing happened" in a row
rem read like a fault, and the second one is the more useful of the two.
endlocal
exit /b 1

:SysConfirmYes
endlocal
exit /b 0

rem The target line: a label, then the command exactly as it will run.
rem
rem Delayed expansion is opened just for these two echoes, and both values go
rem out as !name! rather than %name%. A command may carry & or > or | - the
rem README tells modules to join several administrator actions with & - and
rem expanding it the ordinary way would let cmd read those as syntax: the
rem page would cut the line in half, or run the rest of it right there. A
rem value expanded lazily is pasted in after the line has been parsed, so it
rem prints as text. The price is the one the README already states: a
rem command must not contain !, because that would be eaten instead.
rem
rem The line is printed whole even when it wraps in an eighty column console.
rem A summary would read better, but it would also be a second description of
rem the command that nobody verifies against the first - and the user would
rem be agreeing to the summary.
:ConfirmLine
setlocal EnableDelayedExpansion
echo   !C_NAME!!IT_SYS_LABEL!!C_RST!
echo     !IT_SYS_CMD!
endlocal
exit /b 0

rem ------------------------------------------------------------ sys helpers
rem The plan: one command, one task name, two result files. Decided once, so
rem every method reads the same plan and the wait looks in the same place.
:SysPrep
set "IT_SYS_CMD=%IT_ELEV_CMD%"
if not defined IT_SYS_CMD set "IT_SYS_CMD=whoami /user"
rem The label over the target line on the SYSTEM notice. Fixed now that the
rem TrustedInstaller page keeps its own label: this one always says "the
rem command", because on every other entry that is what the line holds.
set "IT_SYS_LABEL=%L_EL_SYS_CMD%"
set "IT_SYS_TASK=ITToolBox_System"
rem %SystemRoot%\Temp and not %TEMP%, though the reason has got smaller: the
rem paths no longer travel inside the task action, only the runner's short
rem name does. A folder without a space is still what makes that short name
rem clean, and this one has none on a normal install. SYSTEM can read it, and
rem writing there needs the administrator token this entry already requires.
call :SysDir 2>nul
if not defined IT_SYS_DIR set "IT_SYS_DIR=%TEMP%"
set "IT_SYS_OUT=%IT_SYS_DIR%\itb_sys_out.txt"
set "IT_SYS_RC=%IT_SYS_DIR%\itb_sys_rc.txt"
set "IT_SYS_ERR=%IT_SYS_DIR%\itb_sys_err.txt"
rem The action the scheduler is given: the command written down as a file.
rem Always, whatever the length - see :SysRunner.
set "IT_SYS_RUN=%IT_SYS_DIR%\itb_sys_run.cmd"
rem Two more, both only written when the run has to borrow an administrator
rem token - see :SysBorrow. The first is the job the elevated process runs
rem (three scheduler calls), the second is its answer, because a hidden one has
rem no other way to say anything.
set "IT_SYS_OPFILE=%IT_SYS_DIR%\itb_sys_op.cmd"
set "IT_SYS_READY=%IT_SYS_DIR%\itb_sys_ready.txt"
if not defined IT_SYS_WAIT set "IT_SYS_WAIT=60"
exit /b 0

rem Where the two files go. The probe is one byte: it answers "can I write
rem here" for the same account that is about to write them, which beats
rem guessing from the path. %TEMP% is the second choice even though it
rem usually has a space in it - a result in the wrong place still beats no
rem result, and a space only costs the unquoted parse below, not the run.
rem
rem The caller redirects this routine's errors: a denied write is expected on
rem a machine where this process is not really elevated, and cmd prints the
rem message before any redirect inside the routine could catch it.
:SysDir
set "IT_SYS_DIR=%SystemRoot%\Temp"
>"%IT_SYS_DIR%\itb_sys_probe.tmp" echo x
if not exist "%IT_SYS_DIR%\itb_sys_probe.tmp" set "IT_SYS_DIR=%TEMP%"
if exist "%IT_SYS_DIR%\itb_sys_probe.tmp" del /f /q "%IT_SYS_DIR%\itb_sys_probe.tmp" >nul 2>&1
exit /b 0

rem The action: one file, always. It is the whole plan written down line by
rem line - move to the caller's directory, run the command keeping what it
rem printed, then write down whether it worked. Nobody can wait on a
rem scheduled process, so that file appearing is the only signal that the
rem work is done, and the exit code has to be written by the command itself.
rem
rem Why a file rather than the command line: /tr takes one string, capped at
rem 261 characters, with no quoting of its own. A long command - a script
rem launcher with its arguments - never fits, and one carrying a quote cannot
rem be spelled at all. A file has neither problem, so it is the only shape
rem this entry builds. There is no short form and no length to measure: one
rem route, so there is nothing that can be in step with nothing.
rem
rem The directory is quoted here, so a folder with a space in it works. The
rem command keeps its & < > as text because the value is pasted in after the
rem line has been parsed - delayed expansion is what makes that a command
rem line and not syntax.
rem
rem /tr carries the file's short name, which is what keeps the line short
rem whatever the command is. If even the short name carries a space there is
rem no spelling /tr can take, so the attempt is abandoned rather than sent:
rem IT_SYS_TR stays empty and :RunAsSystem reports a failed attempt.
:SysRunner
setlocal EnableDelayedExpansion
>"!IT_SYS_RUN!" echo @echo off
>>"!IT_SYS_RUN!" echo cd /d "!IT_ADV_CWD!"
>>"!IT_SYS_RUN!" echo !IT_SYS_CMD! ^>"!IT_SYS_OUT!" 2^>^&1
>>"!IT_SYS_RUN!" echo if errorlevel 1 ^(^>"!IT_SYS_RC!" echo 1^) else ^(^>"!IT_SYS_RC!" echo 0^)
endlocal
if not exist "%IT_SYS_RUN%" (set "IT_SYS_TR=" & exit /b 0)
set "IT_SYS_RUNARG="
for %%A in ("%IT_SYS_RUN%") do set "IT_SYS_RUNARG=%%~sA"
if not defined IT_SYS_RUNARG set "IT_SYS_RUNARG=%IT_SYS_RUN%"
if not "%IT_SYS_RUNARG%"=="%IT_SYS_RUNARG: =%" (set "IT_SYS_TR=" & exit /b 0)
set "IT_SYS_TR=%ComSpec% /c %IT_SYS_RUNARG%"
exit /b 0

rem Deleting the task is also the cheapest way to be sure the next run starts
rem from nothing. The files go with it: every run writes new ones, and a
rem stale one would be read as this run's answer. The job file and its ready
rem flag belong to :SysBorrow, and they are the two a leftover really would
rem break: the next run would read a decision that was not about it.
:SysClean
if defined IT_SYS_SCHT call "%IT_SYS_SCHT%" /delete /tn "%IT_SYS_TASK%" /f >nul 2>&1
del /f /q "%IT_SYS_OUT%" "%IT_SYS_RC%" "%IT_SYS_ERR%" "%IT_SYS_RUN%" "%IT_SYS_OPFILE%" "%IT_SYS_READY%" >nul 2>&1
exit /b 0

rem ------------------------------------------------------------ helpers
rem Everything a command entry needs before it can pick a method. Cheap on
rem purpose: no child process, only defaults.
:Need
if not defined C_DESC set "C_DESC="
if not defined C_NAME set "C_NAME="
if not defined C_OK   set "C_OK="
if not defined C_ERR  set "C_ERR="
if not defined C_WARN set "C_WARN="
if not defined C_RST  set "C_RST="
if not defined ComSpec set "ComSpec=%SystemRoot%\System32\cmd.exe"
if not defined IT_NT5 call "%~dp0os.bat" :Init
if not defined IT_ADMIN call :CheckAdmin
call "%~dp0env.bat" :Init
if not defined IT_ADV_CWD set "IT_ADV_CWD=%CD%"
if not defined IT_ADV_CWD set "IT_ADV_CWD=%SystemRoot%"
if not exist "%IT_ADV_CWD%" set "IT_ADV_CWD=%SystemRoot%"
exit /b 0

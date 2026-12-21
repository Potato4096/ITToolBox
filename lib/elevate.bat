@echo off
rem ================================================================
rem  elevate.bat - the elevation interface
rem
rem  Job: the ONE place the rest of the project talks to when it needs a
rem  higher identity. The interface below is a contract: modules call it
rem  and never care how the jump is actually made.
rem
rem  Interface (two basic methods, both run a command passed in):
rem    call elevate.bat :CheckAdmin     set IT_ADMIN / IT_ADMIN_TAG, no prompt
rem    call elevate.bat :Relabel        refresh labels after a language switch
rem    call elevate.bat :RunAsAdmin     run IT_ELEV_CMD as administrator
rem    call elevate.bat :RunAsSystem    run IT_ELEV_CMD as SYSTEM
rem    call elevate.bat :RunElevated    alias of :RunAsAdmin (old callers)
rem    call elevate.bat :TIConfirm      TrustedInstaller warning page only
rem
rem  IT_ELEV_UI=1 asks for an interface; it is optional on both methods:
rem    :RunAsAdmin   the command runs in a visible administrator console.
rem                  cmd / cmd.exe means that console itself, anything else
rem                  is typed into the console that stays open. Without the
rem                  flag the command runs hidden and its output is printed
rem                  back in this window.
rem    :RunAsSystem  the command is started as SYSTEM in the current user's
rem                  interactive session: it runs first, and its window is
rem                  pulled onto the desktop the user is looking at. Without
rem                  the flag it runs inside the SYSTEM task and its output
rem                  comes back to this window.
rem
rem  Return codes the callers already handle:
rem    0 done   1 failed   2 not available here
rem    1223 cancelled - the UAC prompt was dismissed, or a warning was not
rem         confirmed. Both mean "nothing happened". A TrustedInstaller run
rem         can answer 1223 twice: once for its own notice, once for the
rem         SYSTEM one behind it.
rem
rem  TrustedInstaller is not an entry here any more. The TI command prompt
rem  in modules\admin.bat goes through the SYSTEM custom-program path and
rem  passes lib\elevate-ti.ps1 as the script to start, with IT_ELEV_UI=1.
rem  What stays here is :TIConfirm, the first of the two warning pages that
rem  path shows (the SYSTEM one comes from :RunAsSystem right after it).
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
rem  and the chain moves on. Only one answer stops the chain: 1223, the
rem  user closed the prompt.
rem
rem  Both routes also understand IT_ELEV_HIDDEN=1: /c instead of /k, and a
rem  window that never appears. That is not a third method, it is a shape -
rem  the hidden command route and the SYSTEM borrow use it when no console
rem  should appear at all.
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
rem  Must stay pure ASCII: see the encoding note in ITToolBox.bat.
rem ================================================================

if /i "%~1"==":CheckAdmin"  goto :CheckAdmin
if /i "%~1"==":Relabel"     goto :Relabel
if /i "%~1"==":RunElevated" goto :RunElevated
if /i "%~1"==":RunAsAdmin"  goto :RunAsAdmin
if /i "%~1"==":RunAsSystem" goto :RunAsSystem
if /i "%~1"==":TIConfirm"   goto :TIConfirm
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

rem ------------------------------------------------------------ old alias
rem Modules used to call the hidden administrator command :RunElevated. The
rem two basic methods replaced it, so old spellings land on the same code.
:RunElevated
goto :RunAsAdmin

rem ------------------------------------------------------------ admin method
rem One method, one command in IT_ELEV_CMD, two shapes chosen by IT_ELEV_UI:
rem
rem   no UI      run hidden, capture output and answer files, print them
rem              here, return the command's 0/1 - the module action path
rem   UI=1       open an administrator console for the command; the console
rem              stays open (cmd / cmd.exe means the bare prompt)
rem
rem Why a file and not the command line for the hidden shape: the commands
rem these modules send are chains (netsh ... & netsh ...) and some carry
rem quotes. A command line would have to survive cmd's own parse twice -
rem once here, once in the elevated shell - and a file survives it zero
rem times. Same reason the SYSTEM entry writes one.
:RunAsAdmin
call :Need
set "IT_ELEV_CONS="
set "IT_ELEV_HIDDEN="
if not defined IT_ELEV_CMD exit /b 1
if "%IT_ELEV_UI%"=="1" goto :AdminUi

rem ---- hidden shape: borrow a token, run hidden, read the answer back
set "IT_ELEV_SHOW="
rem The probe inside :ElevPrep can be refused - that is one of its answers,
rem not an error to show - so its output is discarded here.
call :ElevPrep 2>nul
if "%IT_ELEV_DRYRUN%"=="1" goto :ElevDry
if "%IT_ADMIN%"=="1" goto :ElevHere

call :ElevScript
if not exist "%IT_ELEV_RUN%" exit /b 1
set "IT_ELEV_HIDDEN=1"
set "IT_ELEV_CONS=%IT_ELEV_RUN%"
call :AdminRaise
set "RC=%errorlevel%"
set "IT_ELEV_HIDDEN="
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

rem ---- visible shape: a job file and a console the user can type in
:AdminUi
if "%IT_ELEV_DRYRUN%"=="1" goto :AdminUiDry
call :AdminJob
if not defined IT_ELEV_CONS exit /b 1
if "%IT_ADMIN%"=="1" goto :AdminHere
call :AdminRaise
set "RC=%errorlevel%"
if "%RC%"=="1223" exit /b 1223
if "%RC%"=="0" exit /b 0
exit /b %RC%

:AdminHere
rem The title is quoted so start does not take the command as the title.
start "ITToolBox" "%ComSpec%" /k call "%IT_ELEV_CONS%"
if errorlevel 1 exit /b 1
exit /b 0

:AdminUiDry
echo   [dry-run] admin command (visible console)
echo   [dry-run] chain: ps1 ^> vbs
if defined IT_ELEV_PSX echo   [dry-run] ps1=%IT_ELEV_PSX%
if not defined IT_ELEV_PSX echo   [dry-run] ps1=%IT_ENV_PSX%
echo   [dry-run] command=%IT_ELEV_CMD%
echo   [dry-run] cwd="%IT_ADV_CWD%"
echo   [dry-run] user-admin=%IT_ADMIN%
exit /b 0

rem Already administrator: the file runs here, output and all, and its exit
rem code becomes ours.
:ElevHere
set "IT_ELEV_SHOW=1"
call :ElevScript
if not exist "%IT_ELEV_RUN%" exit /b 1
call "%IT_ELEV_RUN%"
set "RC=%errorlevel%"
call :ElevClean
exit /b %RC%

:ElevSlow
echo.
echo   %C_WARN%%L_EL_SLOW%%C_RST%
exit /b 0

:ElevDry
echo   [dry-run] admin command
echo   [dry-run] chain: ps1 ^> vbs (only when the token has to be borrowed)
echo   [dry-run] command=%IT_ELEV_CMD%
echo   [dry-run] cwd="%IT_ADV_CWD%"
echo   [dry-run] user-admin=%IT_ADMIN%
echo   [dry-run] file=%IT_ELEV_RUN%
exit /b 0

rem The three paths this entry owns. %SystemRoot%\Temp first for the same
rem reason the SYSTEM entry uses it, %TEMP% as the fallback. They are
rem removed before the run, never after only: a leftover answer would be
rem read as this run's answer.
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

rem The file: move to the caller's directory, run the command, and say how
rem it went - in the answer file, because a hidden process has no other
rem voice. The two shapes differ in one line: captured output when the
rem command runs behind a hidden window, no redirection when it runs in
rem this console.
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

rem One second per pass, IT_ELEV_WAIT passes: a hidden shell has to raise
rem the prompt, start, run and write. Anything slower than a minute is not
rem a slow command but a prompt nobody answered.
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

rem ------------------------------------------------------------ SYSTEM method
rem Runs one command under SYSTEM. Same shape as the admin method - one
rem command in IT_ELEV_CMD, one return code - but a different bridge: batch
rem cannot create a SYSTEM process, elevation stops at administrator, and
rem the Task Scheduler is the only thing a plain .bat can reach that hands
rem out that token.
rem
rem   method 1   schtasks /create /ru SYSTEM   plain cmd, XP and later
rem   method 2   elevate-system.vbs            WSH retries the same call
rem
rem The action handed to the scheduler is always a runner file, never the
rem command itself: /tr accepts 261 characters and refuses the whole
rem registration past that without saying anything useful. The command
rem goes into a file next to the result files and /tr carries the file.
rem
rem IT_ELEV_UI=1 changes what the runner starts: instead of running the
rem command in the SYSTEM task, the task starts lib\elevate-ui.ps1 with
rem the command written to a file. That script takes the SYSTEM token, moves
rem it onto the active user session and creates the process there first -
rem the custom command runs, and its interface ends up on the desktop the
rem user is looking at. The task still captures the helper's one-line
rem answer and returns it to this window like any other SYSTEM run.
rem
rem Nothing in the plain shape is tied to a session: the task runs whether
rem or not anybody is logged on. The result comes back through files: a
rem scheduled process sits in another tree, there is no handle to wait on.
rem
rem An administrator token is required - registering a SYSTEM task is itself
rem an administrative act - and this entry borrows one on its own rather
rem than telling the user to go and open a console (see :SysBorrow).
rem
rem And because SYSTEM is the one identity that can wreck an installation
rem without leaving a way back, nothing here starts until the user has been
rem shown what that means and has said yes: see :SysConfirm.
rem
rem Safe mode is the one environment where the bridge itself is gone: the
rem Task Scheduler service does not run there, so no entry below can
rem register a SYSTEM task. Answer 2 ("not available here") before the
rem warning and before any files are written.
rem
rem The error schtasks would have produced in that state is 1707, which
rem Windows renders as "the network address is invalid" - an RPC endpoint
rem answer, not a demand for a network connection. Nothing in this layer
rem opens a socket.
:RunAsSystem
call :Need
if "%IT_ENV_SAFE%"=="1" exit /b 2
if "%IT_ELEV_UI%"=="1" if not "%IT_ENV_PS%"=="1" exit /b 2
if "%IT_ELEV_UI%"=="1" if not exist "%~dp0elevate-ui.ps1" exit /b 2
call :SysPrep
if "%IT_ELEV_DRYRUN%"=="1" goto :SysDry

rem The gate before anything with a consequence: no task is registered, no
rem runner is written, no UAC prompt is raised and no files are touched
rem until the warning has been read and answered.
call :SysConfirm
if errorlevel 1 exit /b 1223

rem No scheduler, no SYSTEM: this machine cannot do it at all.
if not defined IT_SYS_SCHT set "IT_SYS_SCHT=%SystemRoot%\System32\schtasks.exe"
if not exist "%IT_SYS_SCHT%" exit /b 2

rem Start from nothing: a task left over from an earlier run still holds its
rem definition, and a result file left over would be read as this run's
rem answer. This has to run before the runner is written.
call :SysClean

rem Always the same route, whatever the command is: write it down, hand the
rem scheduler the file.
call :SysRunner
if not defined IT_SYS_TR exit /b 1

rem Past this point the scheduler is the only thing left to talk to, and it
rem wants an administrator token. Without one, borrow it and come back.
if not "%IT_ADMIN%"=="1" goto :SysBorrow

rem ---- method 1: schtasks, plain cmd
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

rem Registering a SYSTEM task is an administrative act, so a standard user
rem cannot reach the scheduler at all. This entry borrows a token for
rem exactly that and opens no window of its own. The three scheduler calls
rem go into a job file run elevated with the window hidden (:SysJob).
rem :SysBorrow waits for the hidden process to leave an answer in a file:
rem
rem   itb_sys_ready.txt   0 = task registered and started, 1 = it was not
rem   itb_sys_err.txt     whatever the scheduler said about it
:SysBorrow
call :SysJob
if not exist "%IT_SYS_OPFILE%" exit /b 1
set "IT_ELEV_HIDDEN=1"
set "IT_ELEV_CONS=%IT_SYS_OPFILE%"
call :AdminRaise
set "RC=%errorlevel%"
set "IT_ELEV_HIDDEN="
set "IT_ELEV_CONS="
if "%RC%"=="1223" exit /b 1223
if not "%RC%"=="0" exit /b 1
call :SysHear
if errorlevel 1 exit /b 1
rem Registered and running: the rest of the work happens here, in this same
rem window. :SysStart is the step the borrowed job has just done, so the
rem wait below is where both routes meet.
goto :SysWait

rem Wait for the hidden process to say whether the task is running. Thirty
rem passes of one second: registering a task is a single scheduler call.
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
rem Everything in it is an absolute path.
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
echo   [dry-run] ui=%IT_SYS_UI%
echo   [dry-run] cwd="%IT_ADV_CWD%"
echo   [dry-run] job=%IT_SYS_OPFILE%
echo   [dry-run] confirm=%IT_SYS_YES% (empty means: warning + 5s wait, then ask)
echo   [dry-run] user-admin=%IT_ADMIN%
endlocal
exit /b 0

rem ------------------------------------------------------------ admin helpers
rem The visible console's job file: move to the caller's directory and, when
rem the command is not the shell itself, run it. A bare cmd.exe needs no
rem extra line - /k already opens that shell, and typing cmd inside it would
rem only stack a second prompt behind the first one.
:AdminJob
set "IT_ELEV_CONS=%TEMP%\itb_admin_job.cmd"
if not defined TEMP set "IT_ELEV_CONS=%SystemRoot%\Temp\itb_admin_job.cmd"
if exist "%IT_ELEV_CONS%" del /f /q "%IT_ELEV_CONS%" >nul 2>&1
setlocal EnableDelayedExpansion
>"!IT_ELEV_CONS!" echo @echo off
>>"!IT_ELEV_CONS!" echo cd /d "!IT_ADV_CWD!"
if /i not "!IT_ELEV_CMD!"=="cmd" if /i not "!IT_ELEV_CMD!"=="cmd.exe" >>"!IT_ELEV_CONS!" echo !IT_ELEV_CMD!
endlocal
if not exist "%IT_ELEV_CONS%" set "IT_ELEV_CONS="
exit /b 0

rem The UAC jump itself: method 1 PowerShell, method 2 WSH. The plan is in
rem the environment (IT_ADV_CWD, IT_ELEV_CONS, IT_ELEV_HIDDEN, ComSpec).
:AdminRaise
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
:AdminVbs
call :AdminScript
if not defined IT_ELEV_CS exit /b 2
call "%IT_ELEV_CS%" //nologo //B "%~dp0elevate-admin.vbs"
set "RC=%errorlevel%"
if "%RC%"=="0" exit /b 0
if "%RC%"=="1223" exit /b 1223
exit /b 1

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
rem line. The countdown is ping, not timeout: timeout.exe does not exist on
rem XP, and a missing command returns at once.
rem
rem Nothing is skipped by answering yes: this is a question, not a lock.
rem Ctrl+C still stops everything, and an empty answer - including end of
rem input - counts as no. Only IT_SYS_YES=1 passes without asking, and that
rem is a test hook, not a setting.
rem -------------------------------------------------------- ti: consent
rem TrustedInstaller gets a notice of its own rather than a paragraph bolted
rem onto SYSTEM's. The two pages name different accounts, describe different
rem acts and warn about different damage. A TrustedInstaller run shows both,
rem in the order the work happens: this page first (admin.bat calls it), the
rem SYSTEM page second (:RunAsSystem asks on its own). Each keeps its own
rem countdown and its own answer; a no at either stop leaves the machine
rem untouched, and the caller sees the same 1223.
rem
rem Only the pages live here now: TrustedInstaller is not an elevation entry,
rem it is a custom script passed through the SYSTEM custom-program path.
rem IT_SYS_YES=1 skips both, as it always did - a test hook, not a setting.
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

rem The tail both notices share: only y/yes means yes; empty, end of input
rem and anything else land on the safe side.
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
rem on its own blank line.
endlocal
exit /b 1

:SysConfirmYes
endlocal
exit /b 0

rem The target line: a label, then the command exactly as it will run.
rem Delayed expansion is opened just for these two echoes so & > | stay
rem text; the price is the documented rule that a command cannot contain !.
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
set "IT_SYS_UI="
if "%IT_ELEV_UI%"=="1" set "IT_SYS_UI=1"
set "IT_SYS_CMD=%IT_ELEV_CMD%"
if not defined IT_SYS_CMD if defined IT_SYS_UI set "IT_SYS_CMD=cmd.exe"
if not defined IT_SYS_CMD set "IT_SYS_CMD=whoami /user"
set "IT_SYS_LABEL=%L_EL_SYS_CMD%"
set "IT_SYS_TASK=ITToolBox_System"
call :SysDir 2>nul
if not defined IT_SYS_DIR set "IT_SYS_DIR=%TEMP%"
set "IT_SYS_OUT=%IT_SYS_DIR%\itb_sys_out.txt"
set "IT_SYS_RC=%IT_SYS_DIR%\itb_sys_rc.txt"
set "IT_SYS_ERR=%IT_SYS_DIR%\itb_sys_err.txt"
set "IT_SYS_RUN=%IT_SYS_DIR%\itb_sys_run.cmd"
rem The command text for the interface launcher: written to its own file so
rem the runner line stays short and quote-free whatever the user typed.
set "IT_SYS_CMDF=%IT_SYS_DIR%\itb_sys_cmd.txt"
set "IT_SYS_OPFILE=%IT_SYS_DIR%\itb_sys_op.cmd"
set "IT_SYS_READY=%IT_SYS_DIR%\itb_sys_ready.txt"
if not defined IT_SYS_WAIT set "IT_SYS_WAIT=60"
exit /b 0

rem Where the files go. The probe is one byte: it answers "can I write
rem here" for the same account that is about to write them.
:SysDir
set "IT_SYS_DIR=%SystemRoot%\Temp"
>"%IT_SYS_DIR%\itb_sys_probe.tmp" echo x
if not exist "%IT_SYS_DIR%\itb_sys_probe.tmp" set "IT_SYS_DIR=%TEMP%"
if exist "%IT_SYS_DIR%\itb_sys_probe.tmp" del /f /q "%IT_SYS_DIR%\itb_sys_probe.tmp" >nul 2>&1
exit /b 0

rem The action: one file, always. Plain shape runs the command keeping what
rem it printed; UI shape hands the command to elevate-ui.ps1, which pulls the
rem interface into the current user session. Both write the exit answer to
rem the same result file, so the wait and the readback never change.
rem
rem /tr carries the file's short name, which is what keeps the line short
rem whatever the command is. If even the short name carries a space there is
rem no spelling /tr can take, so the attempt is abandoned rather than sent.
:SysRunner
if defined IT_SYS_UI goto :SysRunnerUi
setlocal EnableDelayedExpansion
>"!IT_SYS_RUN!" echo @echo off
>>"!IT_SYS_RUN!" echo cd /d "!IT_ADV_CWD!"
rem Parentheses wrap the chain: "a & b > file" would only redirect b, and
rem the first command's output would disappear with the hidden process.
>>"!IT_SYS_RUN!" echo ^(!IT_SYS_CMD!^) ^>"!IT_SYS_OUT!" 2^>^&1
>>"!IT_SYS_RUN!" echo if errorlevel 1 ^(^>"!IT_SYS_RC!" echo 1^) else ^(^>"!IT_SYS_RC!" echo 0^)
endlocal
goto :SysRunnerTr

:SysRunnerUi
setlocal EnableDelayedExpansion
rem Written with set /p inside quotes: the command is data for the launcher,
rem never parsed by cmd here. A newline is not added, so the file is one
rem command string.
<nul set /p "=!IT_SYS_CMD!" > "!IT_SYS_CMDF!"
if not exist "!IT_SYS_CMDF!" (endlocal & set "IT_SYS_TR=" & exit /b 0)
>"!IT_SYS_RUN!" echo @echo off
>>"!IT_SYS_RUN!" echo cd /d "!IT_ADV_CWD!"
>>"!IT_SYS_RUN!" echo "!IT_ENV_PSX!" -NoProfile -ExecutionPolicy Bypass -File "%~dp0elevate-ui.ps1" -CmdFile "!IT_SYS_CMDF!" ^>"!IT_SYS_OUT!" 2^>^&1
>>"!IT_SYS_RUN!" echo if errorlevel 1 ^(^>"!IT_SYS_RC!" echo 1^) else ^(^>"!IT_SYS_RC!" echo 0^)
endlocal

:SysRunnerTr
if not exist "%IT_SYS_RUN%" (set "IT_SYS_TR=" & exit /b 0)
set "IT_SYS_RUNARG="
for %%A in ("%IT_SYS_RUN%") do set "IT_SYS_RUNARG=%%~sA"
if not defined IT_SYS_RUNARG set "IT_SYS_RUNARG=%IT_SYS_RUN%"
if not "%IT_SYS_RUNARG%"=="%IT_SYS_RUNARG: =%" (set "IT_SYS_TR=" & exit /b 0)
set "IT_SYS_TR=%ComSpec% /c %IT_SYS_RUNARG%"
exit /b 0

rem Deleting the task is also the cheapest way to be sure the next run starts
rem from nothing. The files go with it: every run writes new ones, and a
rem stale one would be read as this run's answer.
:SysClean
if defined IT_SYS_SCHT call "%IT_SYS_SCHT%" /delete /tn "%IT_SYS_TASK%" /f >nul 2>&1
del /f /q "%IT_SYS_OUT%" "%IT_SYS_RC%" "%IT_SYS_ERR%" "%IT_SYS_RUN%" "%IT_SYS_CMDF%" "%IT_SYS_OPFILE%" "%IT_SYS_READY%" >nul 2>&1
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

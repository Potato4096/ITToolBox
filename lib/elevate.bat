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
rem    4 going on in the administrator window - not a failure, and only
rem      :RunAsSystem answers it, when it had to ask for a token itself
rem
rem  Rebuild state - filled in one entry at a time, modules never change:
rem    :RunAsAdmin        built   cmd runas  ->  elevate-admin.vbs
rem    :RunAsSystem       built   cmd schtasks  ->  elevate-system.vbs
rem    :RunElevated       not built yet
rem
rem  Three entries, not four. There is no "SYSTEM console on the desktop"
rem  entry here any more: that one needed no jump of its own, it only had to
rem  put a different command into IT_ELEV_CMD and call :RunAsSystem, so it
rem  belongs where the command is chosen - modules\admin.bat - and not in the
rem  layer that owns the jump.
rem
rem  Why the administrator jump is two methods, in this order:
rem
rem    method 1   cmd    runas.exe          since Windows 2000
rem    method 2   vbs    elevate-admin.vbs  ShellExecute "runas", the UAC
rem                                        prompt
rem
rem  Batch itself cannot raise a UAC prompt: the runas verb belongs to the
rem  shell, and reaching it needs a script host. That is why the command
rem  engine comes first - runas.exe is a plain system binary with no script
rem  host behind it, so it is the one route that keeps working on a machine
rem  where WSH has been switched off by policy, which is what the locked
rem  down school images behind this tool look like.
rem
rem  The price is a password: runas performs its own logon, UAC never gets
rem  involved, and the account has to be one that can be logged on as. That
rem  is what :AdminUser is for. The vbs route is the mirror image - no
rem  password, but a prompt and a working WSH.
rem
rem  Neither route is pre-probed. A missing binary costs one failed start
rem  and the chain moves on, which is cheaper and more honest than probing
rem  for a host that may still refuse to do the work. Only one answer stops
rem  the chain: 1223, the user closed the prompt, and asking again through
rem  the other route would re-open what they have just dismissed.
rem
rem  Test hooks (read here, set by the caller):
rem    IT_ELEV_DRYRUN=1     print the plan and the chain, run nothing
rem    IT_ELEV_NORUNAS=1    skip method 1, so the vbs route can be exercised
rem    IT_ELEVATE_FAKE_ADMIN=1  answer "already elevated" without probing
rem    IT_ELEV_USER=<name>  account runas should log on as
rem    IT_ELEV_RUNAS=<path> use that file instead of runas.exe
rem    IT_ELEV_CS=<path>    use that file instead of cscript.exe
rem    IT_SYS_WAIT=<passes> how many seconds to wait for a SYSTEM result
rem  The path overrides exist so a chain can be driven end to end without a
rem  real logon or a real scheduler: point them at stubs that record the call
rem  and choose an exit code.
rem
rem  TrustedInstaller is not in the list any more: it never had a batch
rem  route (the jump is a token duplication), so it lived entirely inside
rem  the removed engines.
rem
rem  Must stay pure ASCII: see the encoding note in ITToolBox.bat.
rem ================================================================

if /i "%~1"==":CheckAdmin"  goto :CheckAdmin
if /i "%~1"==":Relabel"     goto :Relabel
if /i "%~1"==":RunElevated" goto :NotBuilt
if /i "%~1"==":RunAsAdmin"  goto :RunAsAdmin
if /i "%~1"==":RunAsSystem" goto :RunAsSystem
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
call :AdminUser
call :AdminRunPath
call :AdminJob
if "%IT_ELEV_DRYRUN%"=="1" goto :AdminDry

rem Already elevated: there is no prompt to raise, so open the same console
rem straight away instead of scoring a success from a prompt that will not
rem appear.
if "%IT_ADMIN%"=="1" goto :AdminHere

if defined IT_ELEV_NORUNAS goto :AdminVbs
if not defined IT_ELEV_RUNAS goto :AdminVbs

rem ---- method 1: runas, a plain system binary
rem The console is started by the runner rather than by runas itself, so
rem this line returns in a flash either way: runas keeps its child in the
rem foreground on some builds and not on others, and a menu that waits for
rem a console to be closed is not a menu.
rem
rem Nothing is redirected on this line on purpose. runas asks for the
rem password on the console the user is already looking at, and sending
rem stdout elsewhere would hide the prompt that the whole route depends on.
call :AdminWrite
if not defined IT_ELEV_RUNX goto :AdminVbs
rem call, not a bare invocation: runas.exe needs no call, but IT_ELEV_RUNAS
rem may point at a .cmd wrapper (tests do exactly that, and an admin who
rem moved the binary may too), and a bare .cmd would end this script instead
rem of returning a value to it.
call "%IT_ELEV_RUNAS%" /user:%IT_ADMIN_USER% "%IT_ELEV_RUNX%"
if not errorlevel 1 exit /b 0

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
start "ITToolBox" "%ComSpec%" /k cd /d "%IT_ADV_CWD%"
if errorlevel 1 exit /b 1
exit /b 0

:AdminDry
echo   [dry-run] admin console
echo   [dry-run] chain: runas ^> vbs
echo   [dry-run] user=%IT_ADMIN_USER%
echo   [dry-run] runner=%IT_ELEV_RUNX%
echo   [dry-run] cwd=%IT_ADV_CWD%
if defined IT_ELEV_CONS echo   [dry-run] console=%IT_ELEV_CONS%
if defined IT_ELEV_CONS type "%IT_ELEV_CONS%"
exit /b 0

rem ------------------------------------------------------------ SYSTEM command
rem Runs one command under SYSTEM and brings its output back. Same shape as
rem the console above - one method chain, one command, one return code - but
rem a different bridge: batch cannot create a SYSTEM process, runas stops at
rem administrator, and the Task Scheduler is the only thing a plain .bat can
rem reach that hands out that token.
rem
rem   method 1   schtasks /create /ru SYSTEM   plain cmd, XP and later
rem   method 2   elevate-system.vbs            WSH retries the same call
rem
rem Two methods, not three: there used to be a third one built on the
rem scheduled-task cmdlets, and it went with the rest of the PowerShell
rem surface here. The one thing it bought - an action that never passes
rem through schtasks parsing - is not worth a route of its own; the entry
rem that cares (a console on the desktop) shortens its own command instead.
rem
rem The action handed to the scheduler is the command itself, not a runner
rem written next to it first. /tr takes one command line, so this entry
rem builds exactly that and passes it: nothing is generated on the way, so
rem nothing can be left behind, and the task list shows what was asked for.
rem
rem One thing follows from /tr taking a single string with no quoting of its
rem own: the line must not contain a double quote. That is why the working
rem directory goes in unquoted and why the two files the result comes back
rem through sit somewhere without a space - see :SysLine. A command with a
rem space in its directory still runs, just from the directory the scheduler
rem picks, which for a maintenance command is the same folder anyway.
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
rem an administrative act - and this entry asks for one on its own rather
rem than telling the user to go and open a console (see :SysElevate).
:RunAsSystem
call :Need
call :SysPrep
if "%IT_ELEV_DRYRUN%"=="1" goto :SysDry
if not "%IT_ADMIN%"=="1" goto :SysElevate

rem No scheduler, no SYSTEM: this machine cannot do it at all.
if not defined IT_SYS_SCHT set "IT_SYS_SCHT=%SystemRoot%\System32\schtasks.exe"
if not exist "%IT_SYS_SCHT%" exit /b 2
if not defined IT_SYS_TR exit /b 1

rem Start from nothing: a task left over from an earlier run still holds its
rem definition, and a result file left over would be read as this run's
rem answer - the one mistake this wait can make and never notice.
call :SysClean

rem ---- method 1: schtasks, plain cmd
rem /sc once with /st 00:00 is a task that never fires on its own - /run
rem below is the only thing that starts it. /ru SYSTEM needs no password,
rem and leaving the logon type alone is what keeps the command independent
rem of whoever is sitting at the machine.
rem
rem /f first: it replaces a leftover definition, and only Vista and later
rem have it. XP answers "already exists" instead - the delete in :SysClean
rem has just made sure it does not, so the bare form is the fallback there.
call "%IT_SYS_SCHT%" /create /tn "%IT_SYS_TASK%" /tr "%IT_SYS_TR%" /sc once /st 00:00 /ru SYSTEM /f >nul 2>&1
if not errorlevel 1 goto :SysStart
call "%IT_SYS_SCHT%" /create /tn "%IT_SYS_TASK%" /tr "%IT_SYS_TR%" /sc once /st 00:00 /ru SYSTEM >nul 2>&1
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

rem Registering a SYSTEM task is an administrative act, so a standard user
rem cannot get any further here. Getting an administrator token is the
rem console entry's job, and there is no reason to make the user walk back
rem to the menu and open it by hand: this entry asks for it itself, and the
rem new window comes up on the advanced section, where the action is.
rem
rem The command does not travel with it. Carrying it across would mean
rem writing it into a file the new shell then re-parses, and every % in it
rem would be expanded a second time - a command that says %errorlevel% or
rem %TEMP% on purpose would arrive meaning something else. Running it again
rem in the window that has the rights is the honest trade, and the page
rem says so.
rem
rem 4 is the answer for "go on in the other window". It is not a failure,
rem so the page that handles it is not the failure page; the caller has to
rem test it before 2, because "if errorlevel" means "or more".
:SysElevate
for %%A in ("%~dp0..\ITToolBox.bat") do set "IT_ELEV_SELF=%%~fA"
rem No entry script, no window worth opening: the console would come up on a
rem command that does not exist, which looks like a broken toolbox.
if not defined IT_ELEV_SELF exit /b 1
set "IT_ELEV_JOB="%IT_ELEV_SELF%" --admin"
call :RunAsAdmin
set "RC=%errorlevel%"
if "%RC%"=="1223" exit /b 1223
if not "%RC%"=="0" exit /b 1
exit /b 4

:SysFail
call :SysClean
exit /b 1

:SysDry
setlocal DisableDelayedExpansion
echo   [dry-run] system command
echo   [dry-run] chain: schtasks ^> vbs
echo   [dry-run] task=%IT_SYS_TASK%
echo   [dry-run] action="%IT_SYS_TR%"
echo   [dry-run] cwd="%IT_ADV_CWD%"
echo   [dry-run] user-admin=%IT_ADMIN%
endlocal
exit /b 0

rem ------------------------------------------------------------ admin helpers
rem Which account runas should log on as. runas does a real logon, so the
rem name has to be one that actually exists and has a password: the current
rem user when they are already an administrator (the Vista+ case - this
rem process was started from a filtered token), the built-in Administrator
rem otherwise, which is the XP-era way in.
rem
rem The membership test uses the SID, not the group name: the display name is
rem translated, S-1-5-32-544 is not, and whoami lists the group even on the
rem filtered token an administrator carries before elevation.
rem
rem Two tests, because neither is available everywhere: whoami does not exist
rem on XP and can be refused by policy, and net localgroup writes the group
rem name in the system language on some builds. One "yes" is enough, and
rem "no" from both means this account itself is not an administrator.
:AdminUser
if not defined IT_ELEV_RUNAS set "IT_ELEV_RUNAS=%SystemRoot%\System32\runas.exe"
if not exist "%IT_ELEV_RUNAS%" set "IT_ELEV_RUNAS="

set "IT_ADMIN_USER=%IT_ELEV_USER%"
if defined IT_ADMIN_USER exit /b 0

whoami /groups 2>nul | findstr /i /c:"S-1-5-32-544" >nul 2>&1
if not errorlevel 1 goto :AdminUserSelf
net localgroup administrators 2>nul | findstr /i /x /c:"%USERNAME%" >nul 2>&1
if not errorlevel 1 goto :AdminUserSelf

set "IT_ADMIN_USER=Administrator"
exit /b 0

:AdminUserSelf
set "IT_ADMIN_USER=%USERNAME%"
exit /b 0

rem The runner lives in the temp directory: writable by the caller and
rem readable by the account runas logs on as, which may not be the same one.
:AdminRunPath
set "IT_ELEV_RUNX=%TEMP%\itb_admin_console.cmd"
if not defined TEMP set "IT_ELEV_RUNX=%SystemRoot%\Temp\itb_admin_console.cmd"
exit /b 0

rem The inner console: a file, not a command line. It carries the caller's
rem working directory and, when the caller set one, the command to run
rem there. Both would have to survive start, cmd and runas quoting at once,
rem and a file is the one place that costs nothing to get right.
rem
rem IT_ELEV_JOB is spent here on purpose. It belongs to the call that set
rem it, and a leftover value would silently send the next "open a console"
rem to the advanced section as well.
:AdminJob
set "IT_ELEV_CONS=%TEMP%\itb_admin_job.cmd"
if not defined TEMP set "IT_ELEV_CONS=%SystemRoot%\Temp\itb_admin_job.cmd"
if exist "%IT_ELEV_CONS%" del /f /q "%IT_ELEV_CONS%" >nul 2>&1
> "%IT_ELEV_CONS%" echo @echo off
>>"%IT_ELEV_CONS%" echo cd /d "%IT_ADV_CWD%"
if defined IT_ELEV_JOB >>"%IT_ELEV_CONS%" echo %IT_ELEV_JOB%
set "IT_ELEV_JOB="
if not exist "%IT_ELEV_CONS%" set "IT_ELEV_CONS="
exit /b 0

rem runas takes one command string, not a program plus arguments, so a
rem working directory with a space in it would have to survive that quoting
rem twice. Written into a file, the command keeps every character, and the
rem runner ends by starting the real console detached - which is also what
rem lets runas return at once.
rem
rem The file is left behind after a successful run: runas may still be
rem reading it, and the next run overwrites it anyway.
:AdminWrite
if exist "%IT_ELEV_RUNX%" del /f /q "%IT_ELEV_RUNX%" >nul 2>&1
> "%IT_ELEV_RUNX%" echo @echo off
if defined IT_ELEV_CONS (
    >>"%IT_ELEV_RUNX%" echo start "ITToolBox" "%ComSpec%" /k call "%IT_ELEV_CONS%"
) else (
    >>"%IT_ELEV_RUNX%" echo start "ITToolBox" "%ComSpec%" /k cd /d "%IT_ADV_CWD%"
)
if not exist "%IT_ELEV_RUNX%" set "IT_ELEV_RUNX="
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

rem ------------------------------------------------------------ sys helpers
rem The plan: one command, one task name, two result files. Decided once, so
rem every method reads the same plan and the wait looks in the same place.
:SysPrep
set "IT_SYS_CMD=%IT_ELEV_CMD%"
if not defined IT_SYS_CMD set "IT_SYS_CMD=whoami /user"
set "IT_SYS_TASK=ITToolBox_System"
rem %SystemRoot%\Temp and not %TEMP%: these two paths end up inside the task
rem action, where a space is the thing that breaks the parse, and this one
rem has none on a normal install. SYSTEM can read it, and writing there needs
rem the administrator token this entry already requires.
call :SysDir 2>nul
if not defined IT_SYS_DIR set "IT_SYS_DIR=%TEMP%"
set "IT_SYS_OUT=%IT_SYS_DIR%\itb_sys_out.txt"
set "IT_SYS_RC=%IT_SYS_DIR%\itb_sys_rc.txt"
if not defined IT_SYS_WAIT set "IT_SYS_WAIT=60"
call :SysLine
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

rem The action itself. One line, handed to the scheduler as it stands: move to
rem the caller's directory, run the command, keep everything it printed, and
rem write down whether it worked - nobody can wait on a scheduled process, so
rem the file appearing is the only signal that the work is done.
rem
rem Three things hold the line together:
rem   no quotes  /tr takes one string with nothing to quote with, so neither
rem              the directory nor the two paths are quoted. Both live
rem              without a space, which is why :SysPrep chose them
rem   no !       the exit code would be the natural thing to write, but this
rem              project runs with delayed expansion on and ! is answered
rem              before the line is ever handed over - there is no way to
rem              keep it as text without a setlocal, and a setlocal cannot
rem              hand a value like this back out either (cmd re-parses the
rem              line after endlocal, so & in the value escapes). && / ||
rem              are read when the line runs, so they survive
rem
rem The two echoes are bracketed: "echo 0" followed by || would take the
rem space before it as part of the text, and the file would hold "0 " - an
rem answer the reader would not recognise. The brackets stay around the echo
rem only, never around the command, so a command carrying one of its own
rem cannot end the group early.
rem
rem The redirect in front of each echo, not behind it, for the same reason.
rem
rem What comes back is 0 or 1, not the command's own code. That is the price
rem of the line above, and the window still says which of the two it was.
:SysLine
set "IT_SYS_ARGS=/c cd /d %IT_ADV_CWD% & %IT_SYS_CMD% > %IT_SYS_OUT% 2>&1 && (> %IT_SYS_RC% echo 0) || (> %IT_SYS_RC% echo 1)"
set "IT_SYS_TR=%ComSpec% %IT_SYS_ARGS%"
exit /b 0

rem Deleting the task is also the cheapest way to be sure the next run starts
rem from nothing. The two files go with it: every run writes new ones, and a
rem stale one would be read as this run's answer. The runner and the command
rem file are from the older shape of this entry - deleted if a machine still
rem has them, harmless if not.
:SysClean
if defined IT_SYS_SCHT call "%IT_SYS_SCHT%" /delete /tn "%IT_SYS_TASK%" /f >nul 2>&1
del /f /q "%IT_SYS_OUT%" "%IT_SYS_RC%" "%IT_SYS_DIR%\itb_sys_run.cmd" "%IT_SYS_DIR%\itb_sys_cmd.cmd" >nul 2>&1
exit /b 0

rem ------------------------------------------------------------ helpers
rem Everything a command entry needs before it can pick a method. Cheap on
rem purpose: no child process, only defaults.
:Need
if not defined C_DESC set "C_DESC="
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

rem ------------------------------------------------------------ not built
rem One exit for every entry still waiting for its engine, so the day it
rem lands there is exactly one place that stops returning here. The command
rem itself is deliberately left untouched in IT_ELEV_CMD: the rewrite reads
rem it from the environment, and dropping it here would hide a caller bug.
:NotBuilt
call :Need
echo.
echo   %C_ERR%%L_EL_TODO%%C_RST%
exit /b 1

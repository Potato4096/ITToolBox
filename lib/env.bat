@echo off
rem ================================================================
rem  env.bat - environment probe (the only capability source)
rem  Job: find out WHAT this machine can do, before anything tries to do
rem       it. lib\elevate.bat asks this file which method to use instead
rem       of guessing; the advanced module shows the result as a page.
rem
rem  Interface:
rem    call env.bat :Init    cheap facts only, no child process
rem    call env.bat :Probe   start PowerShell once, fill PSVER / PSLANG
rem    call env.bat :Pick    decide the method for each elevation target
rem
rem  Output:
rem    IT_ENV_PS=1/0         powershell.exe present
rem    IT_ENV_PSX            full path to it
rem    IT_ENV_PSOK=1/0       it really answers (Probe)
rem    IT_ENV_PSVER          2 / 3 / 4 / 5 (Probe)
rem    IT_ENV_PSLANG         FullLanguage / ConstrainedLanguage (Probe)
rem    IT_ENV_PSTASK         1 = ScheduledTasks module present (Probe)
rem    IT_ENV_TI=1/0         TrustedInstaller service exists (Vista+)
rem    IT_ENV_ADM            admin method: ps / vbs
rem    IT_ENV_SYS            SYSTEM host: ps / schtasks / at / none
rem    IT_ENV_TIM            TrustedInstaller method: ps / none
rem
rem  Test switches (never set in normal use):
rem    IT_ENV_FORCE_ADM / IT_ENV_FORCE_SYS / IT_ENV_FORCE_TI force one
rem    method, so the "not available" pages can be checked on a machine
rem    that happens to have everything.
rem
rem  Why the methods differ:
rem    admin  - PowerShell Start-Process -Verb RunAs is the tidy route,
rem             WSH ShellExecute "runas" is the fallback and works on
rem             every Windows since 98.
rem    SYSTEM - needs a host that already runs as SYSTEM. Vista and later
rem             have scheduled tasks with a SYSTEM principal, registered
rem             through the ScheduledTasks cmdlets and falling back to
rem             schtasks /ru SYSTEM where that module is missing; XP has
rem             neither and is served by "at", whose scheduler runs as
rem             SYSTEM by design. PowerShell is also what moves the new
rem             console into the user session - without it the console
rem             lands in session 0 where nobody can see it, so on a machine
rem             without a usable PowerShell the entry is disabled.
rem    TI     - PowerShell only, no fallback: the jump from SYSTEM to
rem             TrustedInstaller is a token duplication, which plain batch
rem             cannot express. XP has no TrustedInstaller at all.
rem
rem  Must stay pure ASCII: see the encoding note in ITToolBox.bat.
rem ================================================================

if /i "%~1"==":Init"  goto :Init
if /i "%~1"==":Probe" goto :Probe
if /i "%~1"==":Pick"  goto :Pick
exit /b 0

rem ------------------------------------------------------------ cheap facts
:Init
if not defined IT_OS_MAJOR call "%~dp0os.bat" :Init

set "IT_ENV_PSX=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
set "IT_ENV_PS=0"
if exist "%IT_ENV_PSX%" set "IT_ENV_PS=1"

rem The service appeared with Vista; its presence is a better test than the
rem version number, because a stripped image can lack it on a new build.
set "IT_ENV_TI=0"
if exist "%SystemRoot%\servicing\TrustedInstaller.exe" set "IT_ENV_TI=1"
set "IT_ENV_TIX=%SystemRoot%\servicing\TrustedInstaller.exe"

if not defined IT_ENV_PSOK set "IT_ENV_PSOK=0"
exit /b 0

rem ------------------------------------------------------------ PowerShell
:Probe
set "IT_ENV_PSVER="
set "IT_ENV_PSLANG="
set "IT_ENV_PSTASK=0"
set "IT_ENV_PSOK=0"
if not "%IT_ENV_PS%"=="1" exit /b 1

rem One start-up, three answers. Execution policy does not gate -Command, so
rem this also tells us whether the shell is usable at all even when scripts
rem are locked down later. Output goes through a file instead of a for /f
rem command string: the command carries quotes and single quotes, which are
rem painful to nest inside for /f.
set "_PF=%TEMP%\itb_env_probe.txt"
if not defined TEMP set "_PF=%SystemRoot%\Temp\itb_env_probe.txt"
if exist "%_PF%" del /f /q "%_PF%" >nul 2>&1

"%IT_ENV_PSX%" -NoProfile -ExecutionPolicy Bypass -Command "$v=$PSVersionTable.PSVersion.Major; $m=0; if($v -ge 3){$m=$ExecutionContext.SessionState.LanguageMode}; $t=0; if(Get-Command Register-ScheduledTask -ErrorAction SilentlyContinue){$t=1}; Write-Output ('ITPS ' + $v + ' ' + $m + ' ' + $t)" > "%_PF%" 2>nul

if not exist "%_PF%" exit /b 1
for /f "tokens=2,3,4" %%a in ('type "%_PF%" ^| findstr /b /c:"ITPS"') do (
    set "IT_ENV_PSVER=%%a"
    set "IT_ENV_PSLANG=%%b"
    set "IT_ENV_PSTASK=%%c"
)
del /f /q "%_PF%" >nul 2>&1

rem No answer means the shell is there but unusable (broken .NET, policy
rem denying -Command, antivirus blocking the process).
if not defined IT_ENV_PSVER exit /b 1
set "IT_ENV_PSOK=1"
exit /b 0

rem ------------------------------------------------------------ decisions
:Pick
set "IT_ENV_ADM=vbs"
set "IT_ENV_SYS=none"
set "IT_ENV_TIM=none"

rem Constrained Language blocks Add-Type, which both the session move and
rem the token duplication need; in that state only the plain routes remain.
set "_PSUSABLE=0"
if "%IT_ENV_PSOK%"=="1" set "_PSUSABLE=1"
if /i "%IT_ENV_PSLANG%"=="ConstrainedLanguage" set "_PSUSABLE=0"

if "%_PSUSABLE%"=="1" set "IT_ENV_ADM=ps"

rem XP: at /interactive is the only way to a visible SYSTEM console, and it
rem does not need PowerShell at all.
if "%IT_NT5%"=="1" set "IT_ENV_SYS=at"
rem Vista and later: a scheduled task is the SYSTEM host; PowerShell then
rem moves the console into the active session so it can be seen. Which of
rem the two task APIs to try first depends on whether the ScheduledTasks
rem module is there - schtasks.exe is the same job for Windows 7 and older,
rem and the runtime falls back to it if the module refuses to cooperate.
if not "%IT_NT5%"=="1" if "%_PSUSABLE%"=="1" set "IT_ENV_SYS=ps"
if not "%IT_NT5%"=="1" if "%_PSUSABLE%"=="1" if not "%IT_ENV_PSTASK%"=="1" set "IT_ENV_SYS=schtasks"

if "%IT_ENV_TI%"=="1" if "%_PSUSABLE%"=="1" set "IT_ENV_TIM=ps"

rem Test hooks, never set in normal use: force a method so the "not
rem available" pages can be rendered on a machine that does have the tools.
if defined IT_ENV_FORCE_ADM set "IT_ENV_ADM=%IT_ENV_FORCE_ADM%"
if defined IT_ENV_FORCE_SYS set "IT_ENV_SYS=%IT_ENV_FORCE_SYS%"
if defined IT_ENV_FORCE_TI  set "IT_ENV_TIM=%IT_ENV_FORCE_TI%"

set "_PSUSABLE="
exit /b 0

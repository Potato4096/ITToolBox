@echo off
rem ================================================================
rem  env.bat - environment probe (facts only, no policy)
rem  Job: answer WHAT this machine has, and nothing more. Which method to
rem       use for an elevation target used to be decided here as well; that
rem       decision belongs to the elevation layer, which reads these facts
rem       and makes its own choice.
rem
rem  Interface:
rem    call env.bat :Init    cheap facts only, no child process
rem    call env.bat :Probe   start PowerShell once, fill PSVER / PSLANG
rem
rem  Output:
rem    IT_ENV_PS=1/0         powershell.exe present
rem    IT_ENV_PSX            full path to it
rem    IT_ENV_PSOK=1/0       it really answers (Probe)
rem    IT_ENV_PSVER          2 / 3 / 4 / 5 (Probe)
rem    IT_ENV_PSLANG         FullLanguage / ConstrainedLanguage (Probe)
rem    IT_ENV_TI=1/0         TrustedInstaller service exists (Vista+)
rem    IT_ENV_TIX            full path to it
rem    IT_ENV_SAFE=1/0       booted in safe mode (Task Scheduler is off)
rem
rem  Must stay pure ASCII: see the encoding note in ITToolBox.bat.
rem ================================================================

if /i "%~1"==":Init"  goto :Init
if /i "%~1"==":Probe" goto :Probe
exit /b 0

rem ------------------------------------------------------------ cheap facts
:Init
if not defined IT_OS_MAJOR call "%~dp0os.bat" :Init

set "IT_ENV_PSX=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
set "IT_ENV_PS=0"
if exist "%IT_ENV_PSX%" set "IT_ENV_PS=1"

rem Safe mode. The Task Scheduler service does not run there, and a SYSTEM
rem task is the only bridge a batch file has to SYSTEM - so no SYSTEM or
rem TrustedInstaller entry can work for the whole session. Two markers: the
rem loader sets SAFEBOOT_OPTION, and writes OptionValue under this key.
rem Neither is about a network adapter: when schtasks complains about an
rem invalid network address in this state, that is RPC error 1707 from a
rem scheduler endpoint that is not there, not a request to get online.
set "IT_ENV_SAFE=0"
if defined SAFEBOOT_OPTION set "IT_ENV_SAFE=1"
if not "%IT_ENV_SAFE%"=="1" (
    reg query "HKLM\SYSTEM\CurrentControlSet\Control\SafeBoot\Option" /v OptionValue >nul 2>&1 && set "IT_ENV_SAFE=1"
)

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
set "IT_ENV_PSOK=0"
if not "%IT_ENV_PS%"=="1" exit /b 1

rem One start-up, two answers: version and language mode. Execution policy
rem does not gate -Command, so this also tells us whether the shell is usable
rem at all even when scripts are locked down later. Output goes through a
rem file instead of a for /f command string: the command carries quotes and
rem single quotes, which are painful to nest inside for /f.
set "_PF=%TEMP%\itb_env_probe.txt"
if not defined TEMP set "_PF=%SystemRoot%\Temp\itb_env_probe.txt"
if exist "%_PF%" del /f /q "%_PF%" >nul 2>&1

"%IT_ENV_PSX%" -NoProfile -ExecutionPolicy Bypass -Command "$v=$PSVersionTable.PSVersion.Major; $m=0; if($v -ge 3){$m=$ExecutionContext.SessionState.LanguageMode}; Write-Output ('ITPS ' + $v + ' ' + $m)" > "%_PF%" 2>nul

if not exist "%_PF%" exit /b 1
for /f "tokens=2,3" %%a in ('type "%_PF%" ^| findstr /b /c:"ITPS"') do (
    set "IT_ENV_PSVER=%%a"
    set "IT_ENV_PSLANG=%%b"
)
del /f /q "%_PF%" >nul 2>&1

rem No answer means the shell is there but unusable (broken .NET, policy
rem denying -Command, antivirus blocking the process).
if not defined IT_ENV_PSVER exit /b 1
set "IT_ENV_PSOK=1"
exit /b 0

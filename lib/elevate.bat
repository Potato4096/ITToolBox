@echo off
rem ================================================================
rem  elevate.bat - the elevation interface
rem
rem  Job: the ONE place the rest of the project talks to when it needs a
rem  higher identity. The interface below is a contract: modules call it
rem  and never care how the jump is actually made.
rem
rem  Current state: the engines were removed on purpose. lib\elevate.ps1
rem  and lib\elevate.vbs are gone so the elevation layer can be rebuilt
rem  from scratch. Every command entry below therefore reports "not built
rem  yet" and returns 1 instead of pretending to work. Callers keep their
rem  existing calls, so the rewrite only has to fill these bodies in and
rem  no module has to be touched.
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
rem  TrustedInstaller is not in the list any more: it never had a batch
rem  route (the jump is a token duplication), so it lived entirely inside
rem  the removed engines. Keeping the entry would leave a menu item that
rem  could never work again.
rem
rem  Must stay pure ASCII: see the encoding note in ITToolBox.bat.
rem ================================================================

if /i "%~1"==":CheckAdmin"  goto :CheckAdmin
if /i "%~1"==":Relabel"     goto :Relabel
if /i "%~1"==":RunElevated" goto :NotBuilt
if /i "%~1"==":RunAsAdmin"  goto :NotBuilt
if /i "%~1"==":RunAsSystem" goto :NotBuilt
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

rem ------------------------------------------------------------ not built
rem One exit for every command entry, so the day the new engine lands there
rem is exactly one place that stops returning here. The command itself is
rem deliberately left untouched in IT_ELEV_CMD: a future implementation
rem reads it from the environment, and dropping it here would hide a
rem caller bug during the rewrite.
:NotBuilt
rem The caller may not have set up colours (called from an outside script).
if not defined C_DESC set "C_DESC="
if not defined C_ERR  set "C_ERR="
if not defined C_RST  set "C_RST="
echo.
echo   %C_ERR%%L_EL_TODO%%C_RST%
exit /b 1

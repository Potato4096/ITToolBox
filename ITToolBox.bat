@echo off
rem ================================================================
rem  ITToolBox - entry script
rem  Flow: code page -> permission check -> environment -> language -> menu
rem
rem  ENCODING RULE (important, do not break it):
rem    Everything runs at code page 936 (GBK). Every .bat and .vbs here is
rem    pure ASCII on purpose: cmd re-reads a running batch file by byte
rem    offset with the active code page, so a multi-byte character would
rem    drift those offsets and split comments into fake commands.
rem    All user visible text lives in i18n\*.txt, stored as GBK.
rem
rem    Why not 65001 / UTF-8: Windows 8.1 and older use a raster console
rem    font that cannot render UTF-8, and every non-ASCII write then fails
rem    with "The system cannot write to the specified device". GBK renders
rem    on XP through 11 with no console change, and it still stores
rem    Simplified, Traditional and ASCII, which is all the packs need.
rem
rem  Permission policy:
rem    Startup only CHECKS the permission, never asks for elevation and
rem    never raises UAC. Modules call lib\elevate.bat right before an
rem    action that needs admin rights, so the jump happens at the moment
rem    it is needed and not one second earlier.
rem    That file is an interface being rebuilt one entry at a time: the
rem    console and SYSTEM entries are in, :RunElevated is not, and the
rem    command actions that use it still report "not built yet". The call
rem    sites stay as they are, so the rewrite does not touch a module.
rem
rem  Compatibility: Windows XP through 11. The arrow key engine is the
rem  only optional part that needs PowerShell; everything else uses
rem  built-in tools. See README.md.
rem ================================================================

rem Remember the original code page and restore it on exit, so the
rem caller's console is left untouched.
for /f "tokens=2 delims=:" %%a in ('chcp') do set "_CP=%%a"
set "_CP=%_CP: =%"

rem Switch to GBK (936): the text packs are stored in it, see the encoding
rem rule at the top. Note: chcp flushes the console input buffer, so feeding
rem answers with "script < file" stops working after this point. Interactive
rem use is unaffected.
if not "%_CP%"=="936" chcp 936 >nul 2>&1
setlocal enabledelayedexpansion

rem Path convention: every child script locates resources through these
rem variables instead of relying on the current directory.
set "IT_ROOT=%~dp0"
if "%IT_ROOT:~-1%"=="\" set "IT_ROOT=%IT_ROOT:~0,-1%"
set "IT_LIB=%IT_ROOT%\lib"
set "IT_MOD=%IT_ROOT%\modules"
set "IT_DATA=%IT_ROOT%\data"
set "IT_VERSION=0.9.12"

rem ---------------- OS version ----------------
rem Must run before core.bat: colour support depends on the OS version.
call "%IT_LIB%\os.bat" :Init
call "%IT_LIB%\core.bat" :Init

rem ---------------- language ----------------
rem The language pack has to be in place before the registry loads,
rem otherwise every menu label would be empty.
call "%IT_LIB%\i18n.bat" :Init

rem ---------------- input engine ----------------
rem keys     : arrow keys plus Enter, needs PowerShell (Vista+; XP has none)
rem choice   : single key, uses the built-in choice.exe, present since XP
rem Picked automatically from system capabilities; IT_KEYMODE_FORCE wins.
set "IT_KEYMODE=choice"
if exist "%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" set "IT_KEYMODE=keys"
if defined IT_KEYMODE_FORCE set "IT_KEYMODE=%IT_KEYMODE_FORCE%"

rem ---------------- permission check (no prompts) ----------------
rem Only the fact is probed here; the visible labels are refreshed in the
rem menu loop, so they always match the language pack in force.
call "%IT_LIB%\elevate.bat" :CheckAdmin

rem ---------------- optional start-up switch ----------------
rem --admin is set by lib\elevate.bat when it had to open a new window to
rem get an administrator token: the point of that window is the advanced
rem section, so the menu is skipped once and the section opens directly.
rem Exactly one switch is understood. Anything else is ignored, and a real
rem argument parser is not worth building for one caller.
set "IT_BOOT_ADMIN=0"
if /i "%~1"=="--admin" set "IT_BOOT_ADMIN=1"

rem ---------------- main menu loop ----------------
:MainMenu
call "%IT_LIB%\registry.bat" :Load
call "%IT_LIB%\elevate.bat" :Relabel
set "IT_MENU_TITLE=%L_MENU_TITLE%"
set "IT_MENU_HINT=%L_MENU_HINT%"
set "IT_MENU_G2_TITLE=%L_MENU_G2%"
set "IT_MENU_MAIN=1"

rem Straight into the advanced section, once. It returns here like any
rem other module, and the flag is spent so the menu behaves normally after.
if "%IT_BOOT_ADMIN%"=="1" goto :BootAdmin

:MenuLoop
call "%IT_LIB%\menu.bat" :Run
if /i "%IT_MENU_RESULT%"=="BACK" goto :Quit

rem Two-step indirection: %TN% expands to IT_TARGET_n, !..! reads its value.
set "SEL=%IT_MENU_SEL%"
set "TN=IT_TARGET_%SEL%"
set "TARGET=!%TN%!"
if not defined TARGET goto :MainMenu
if /i "!TARGET!"==":Quit" goto :Quit

set "SPATH=%IT_ROOT%\!TARGET!"
set "IT_MENU_MAIN="
rem A module menu is usually shorter than the main menu, and the leftover
rem key / group of a main menu item would show up on it (an eighth module
rem item would inherit "L", the language key of the main menu). Clear the
rem whole set before handing over; every module entry sets its own NAME /
rem DESC / KEY, and ui.bat falls back to the index when KEY is missing.
for /l %%i in (1,1,12) do (
    set "IT_MENU_%%i_NAME="
    set "IT_MENU_%%i_DESC="
    set "IT_MENU_%%i_KEY="
    set "IT_MENU_%%i_GROUP="
)
set "IT_MENU_G2_TITLE="
if exist "!SPATH!" call "!SPATH!"
goto :MainMenu

rem One pass through the advanced section on behalf of the elevation that
rem opened this window. The main menu's leftovers are cleared first: the
rem section draws its own labels, and a stale key or group from the main
rem menu would show up next to them.
:BootAdmin
set "IT_BOOT_ADMIN="
set "IT_MENU_MAIN="
for /l %%i in (1,1,12) do (
    set "IT_MENU_%%i_NAME="
    set "IT_MENU_%%i_DESC="
    set "IT_MENU_%%i_KEY="
    set "IT_MENU_%%i_GROUP="
)
set "IT_MENU_G2_TITLE="
if exist "%IT_MOD%\admin.bat" call "%IT_MOD%\admin.bat"
goto :MainMenu

:Quit
call "%IT_LIB%\core.bat" :Cleanup
rem Only restore when this run actually changed the code page.
if not "%_CP%"=="936" if defined _CP chcp %_CP% >nul 2>&1
endlocal
exit /b 0

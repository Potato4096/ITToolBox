@echo off
rem ================================================================
rem  ITToolBox - entry script
rem  Flow: code page -> permission check -> environment -> language -> menu
rem
rem  ENCODING RULE (important, do not break it):
rem    This file is pure ASCII on purpose. It is the only script that is
rem    read by cmd BEFORE the code page is switched to 65001, and cmd
rem    re-reads a running batch file by byte offset while decoding with
rem    the current code page. Any multi-byte character here would make
rem    those offsets drift and split comments into fake commands.
rem    Every other script is opened after the switch, so it may contain
rem    UTF-8 text; all user visible text still lives in i18n\*.txt.
rem
rem  Permission policy:
rem    Startup only CHECKS the permission, never asks for elevation and
rem    never raises UAC. Modules call lib\elevate.bat right before an
rem    action that needs admin rights: already elevated runs in place
rem    (same window, menu position kept), otherwise one UAC prompt.
rem
rem  Compatibility: Windows XP through 11. Only the optional arrow key
rem  engine needs PowerShell; everything else uses built-in tools.
rem  See README.md.
rem ================================================================

rem Remember the original code page and restore it on exit, so the
rem caller's console is left untouched.
for /f "tokens=2 delims=:" %%a in ('chcp') do set "_CP=%%a"
set "_CP=%_CP: =%"

rem Switch to UTF-8 (65001) to match how the scripts are stored.
rem Note: chcp flushes the console input buffer, so feeding answers with
rem "script < file" stops working after this point. Interactive use is
rem unaffected.
if not "%_CP%"=="65001" chcp 65001 >nul 2>&1
setlocal enabledelayedexpansion

rem Path convention: every child script locates resources through these
rem variables instead of relying on the current directory.
set "IT_ROOT=%~dp0"
if "%IT_ROOT:~-1%"=="\" set "IT_ROOT=%IT_ROOT:~0,-1%"
set "IT_LIB=%IT_ROOT%\lib"
set "IT_MOD=%IT_ROOT%\modules"
set "IT_DATA=%IT_ROOT%\data"
set "IT_VERSION=0.6.0"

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
call "%IT_LIB%\elevate.bat" :Check

rem ---------------- main menu loop ----------------
:MainMenu
call "%IT_LIB%\registry.bat" :Load
call "%IT_LIB%\elevate.bat" :Tag
set "IT_MENU_TITLE=%L_MENU_TITLE%"
set "IT_MENU_HINT=%L_MENU_HINT%"
set "IT_MENU_G2_TITLE=%L_MENU_G2%"
set "IT_MENU_MAIN=1"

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
if exist "!SPATH!" call "!SPATH!"
goto :MainMenu

:Quit
call "%IT_LIB%\core.bat" :Cleanup
rem Only restore when this run actually changed the code page.
if not "%_CP%"=="65001" if defined _CP chcp %_CP% >nul 2>&1
endlocal
exit /b 0

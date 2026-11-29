@echo off
rem ================================================================
rem  input.bat - input layer
rem  Job: read one key and normalise it, hiding the implementation
rem  Interface: call input.bat :Read
rem  Output: IT_KEY = UP / DOWN / LEFT / RIGHT / ENTER / ESC / HOME / END
rem                 / D1-D11 / QUIT / OTHER / FALLBACK
rem
rem  Three engines, chosen by the entry script (IT_KEYMODE, or forced with
rem  IT_KEYMODE_FORCE):
rem    keys      arrow keys. Spawns readkey.ps1 per key press, so Up/Down
rem              work. Needs PowerShell (Vista or later; XP usually none).
rem    choice    single key. Uses the built-in choice.exe (present since XP),
rem              a digit or letter selects at once, 0 goes back. No external
rem              dependency, works from XP to 11.
rem    fallback  last resort when choice is unusable (stdin redirected, no
rem              console): degrade to "type the index and press Enter", the
rem              parsing lives in menu.bat.
rem
rem  Degrading is one way: once choice is found unusable the run never
rem  retries it, otherwise every key press would print another error.
rem
rem  Key to index mapping: choice returns the POSITION of the key inside
rem  the /c string, and that string is built in menu item order, so the
rem  return value is already the item index - regardless of whether the
rem  key is a digit or a letter. The main menu therefore runs 1-8 and
rem  L/H/Q through exactly the same path, and menu.bat only sees indexes.
rem
rem  Testing: IT_INPUT_SCRIPT injects a key sequence
rem  (u=up d=down e=enter b=back 0=back, anything else is looked up as an
rem  item key), without touching the real keyboard.
rem
rem  Must stay pure ASCII: see the encoding note in ITToolBox.bat.
rem ================================================================

if /i not "%~1"==":Read" exit /b 0

setlocal enabledelayedexpansion
set "K="
set "_CN=%IT_MENU_COUNT%"
if not defined _CN set "_CN=9"

if defined IT_INPUT_SCRIPT goto :Injected
if /i "%IT_KEYMODE%"=="keys" goto :Keys
if /i "%IT_KEYMODE%"=="fallback" goto :Fallback
goto :Choice

rem ------------------------------------------------------------ arrow keys
:Keys
for /f "usebackq delims=" %%K in (`powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0readkey.ps1" 2^>nul`) do (
    if not defined K set "K=%%K"
)
if not defined K goto :KeysDead

rem A printable character arrives as KEY:x. Turn it into an item index by
rem looking it up in the key table, exactly like the fallback engine does:
rem the menu engine only ever sees D<index>, so digits and letters behave
rem the same and no key is special cased here.
if /i "!K:~0,4!"=="KEY:" goto :KeysChar
endlocal & set "IT_KEY=%K%" & exit /b 0

:KeysChar
set "C=!K:~4,1!"
set "K=OTHER"
for /l %%i in (1,1,%_CN%) do (
    set "KY=!IT_MENU_%%i_KEY!"
    if not defined KY set "KY=%%i"
    if /i "!C!"=="!KY!" set "K=D%%i"
)
endlocal & set "IT_KEY=%K%" & exit /b 0

:KeysDead
rem No key came back: PowerShell blocked, script missing, or no console.
rem Switch to single key mode for the rest of this run and keep going.
endlocal & set "IT_KEYMODE=choice" & set "IT_KEY=OTHER" & exit /b 0

rem ------------------------------------------------------------ single key
:Choice
rem Build the choice set from the item keys, in item order; append a 0 for
rem "back". The 0 sits last so it never disturbs the index mapping.
set "_SET="
for /l %%i in (1,1,%_CN%) do (
    set "KY=!IT_MENU_%%i_KEY!"
    if not defined KY set "KY=%%i"
    set "_SET=!_SET!!KY!"
)
set "_SET=!_SET!0"

rem ASCII only prompt, so language packs cannot interfere with parsing
choice /c !_SET! /n /m "  > "
set "RC=!errorlevel!"

rem 255 = choice itself failed (usually stdin redirected): use the fallback
if !RC! geq 255 goto :Fallback
rem 0 = the user pressed Ctrl+C
if !RC! equ 0 goto :ChoiceBack

if !RC! leq %_CN% (
    set "K=D!RC!"
    goto :Emit
)
:ChoiceBack
set "K=ESC"
:Emit
endlocal & set "IT_KEY=%K%" & exit /b 0

rem ------------------------------------------------------------ fallback
:Fallback
endlocal & set "IT_KEYMODE=fallback" & set "IT_KEY=FALLBACK" & exit /b 0

rem ------------------------------------------------------------ injected
:Injected
set "S=!IT_INPUT_SCRIPT!"
set "C=!S:~0,1!"
set "R=!S:~1!"
set "K=OTHER"
if "!C!"=="u" set "K=UP"
if "!C!"=="d" set "K=DOWN"
if "!C!"=="e" set "K=ENTER"
if "!C!"=="b" set "K=ESC"
if "!C!"=="0" set "K=ESC"
rem Anything else is looked up as an item key, digits and letters alike
for /l %%i in (1,1,%_CN%) do (
    set "KY=!IT_MENU_%%i_KEY!"
    if not defined KY set "KY=%%i"
    if /i "!C!"=="!KY!" set "K=D%%i"
)
endlocal & set "IT_INPUT_SCRIPT=%R%" & set "IT_KEY=%K%" & exit /b 0

@echo off
rem ================================================================
rem  menu.bat - menu engine
rem  Job: draw -> read one key -> update the selection -> report the result
rem  Input : IT_MENU_COUNT / IT_MENU_n_NAME / _DESC / _KEY / _GROUP
rem          IT_MENU_TITLE / IT_MENU_HINT
rem  Output: IT_MENU_SEL    selected index (1 based)
rem          IT_MENU_RESULT = OK (confirmed) / BACK (leave this level)
rem  This file runs no business logic, it only decides WHICH item is picked.
rem
rem  The key source is decided by input.bat (arrow keys / single key /
rem  typed value); all three normalise to the same key codes, so this file
rem  does not branch on the engine. The only difference is that "moving a
rem  selection" exists solely for arrow keys, so drawing passes 0 there.
rem
rem  Deliberately NOT wrapped in setlocal: it calls input.bat, and a
rem  setlocal here would roll back what the child wrote (endlocal restores
rem  the environment captured at setlocal time), losing key state. All
rem  exported variables carry the IT_ prefix; delayed expansion is enabled
rem  by the entry script and inherited.
rem
rem  Must stay pure ASCII: see the encoding note in ITToolBox.bat.
rem ================================================================

if /i not "%~1"==":Run" exit /b 0

set "IT_CNT=%IT_MENU_COUNT%"
if not defined IT_CNT set "IT_CNT=0"
if %IT_CNT%==0 (set "IT_MENU_RESULT=BACK" & exit /b 0)

set "IT_SEL=1"
set "IT_RESULT="
set "IT_EMPTY=0"

:Loop
rem Only the arrow key engine highlights; single key mode jumps straight
rem in, so a highlight would just mislead.
set "IT_DRAWSEL=%IT_SEL%"
if /i not "%IT_KEYMODE%"=="keys" set "IT_DRAWSEL=0"
call "%~dp0ui.bat" :Draw %IT_DRAWSEL%

rem The read is a label of its own so a key that is deliberately ignored can
rem go straight back to it. Redrawing for such a key would flash the screen
rem and change nothing, which reads as "the tool did something".
:Read
call "%~dp0input.bat" :Read
set "K=!IT_KEY!"

if /i "!K!"=="UP" (
    set /a IT_SEL-=1
    if !IT_SEL! lss 1 set "IT_SEL=%IT_CNT%"
    goto :Loop
)
if /i "!K!"=="DOWN" (
    set /a IT_SEL+=1
    if !IT_SEL! gtr %IT_CNT% set "IT_SEL=1"
    goto :Loop
)
if /i "!K!"=="HOME" (set "IT_SEL=1" & goto :Loop)
if /i "!K!"=="END"  (set "IT_SEL=%IT_CNT%" & goto :Loop)
if /i "!K!"=="PGUP" (set "IT_SEL=1" & goto :Loop)
if /i "!K!"=="PGDN" (set "IT_SEL=%IT_CNT%" & goto :Loop)

if /i "!K!"=="ENTER" (set "IT_RESULT=OK"   & goto :Done)
if /i "!K!"=="ESC"   (set "IT_RESULT=BACK" & goto :Done)
rem Left means "one level up", and on the main menu there is no level above
rem it: quitting the whole tool because a hand brushed the arrow key is not
rem something the user asked for. IT_MENU_MAIN is set by the entry script
rem for the top level only, so this stays a back key on every submenu.
if /i "!K!"=="LEFT" (
    if defined IT_MENU_MAIN goto :Read
    set "IT_RESULT=BACK" & goto :Done
)
if /i "!K!"=="QUIT"  (set "IT_RESULT=BACK" & goto :Done)

rem Direct pick: D1-D11, the number is the menu index, not the key glyph
if /i "!K:~0,1!"=="D" (
    set "IT_N=!K:~1!"
    if !IT_N! geq 1 if !IT_N! leq %IT_CNT% (
        set "IT_SEL=!IT_N!"
        set "IT_RESULT=OK"
        goto :Done
    )
)

rem No raw key available (stdin redirected, or choice missing): fall back
rem to "type the index and press Enter" so scripts still run headless.
if /i "!K!"=="FALLBACK" goto :Fallback
goto :Loop

:Fallback
echo.
echo   %L_FB_PROMPT%
set "IT_N="
set /p "IT_N=> "
if defined IT_N goto :FallbackParse
rem Three empty reads in a row means the input is exhausted (redirection
rem hit EOF). Return, and do not redraw: that would only scroll the screen.
set /a IT_EMPTY+=1
if !IT_EMPTY! geq 3 (
    echo.
    echo   %L_FB_END%
    set "IT_RESULT=BACK"
    goto :Done
)
goto :Fallback

:FallbackParse
set "IT_EMPTY=0"
set "IT_N=!IT_N: =!"
rem 0 always means "back"
if "!IT_N!"=="0" (set "IT_RESULT=BACK" & goto :Done)
rem Look the input up against each item key, so digits and the letter keys
rem of the tools group behave the same way.
for /l %%i in (1,1,%IT_CNT%) do (
    set "KY=!IT_MENU_%%i_KEY!"
    if not defined KY set "KY=%%i"
    if /i "!IT_N!"=="!KY!" (set "IT_SEL=%%i" & set "IT_RESULT=OK")
)
if defined IT_RESULT goto :Done
goto :Loop

:Done
cls
set "IT_MENU_SEL=%IT_SEL%"
set "IT_MENU_RESULT=%IT_RESULT%"
exit /b 0

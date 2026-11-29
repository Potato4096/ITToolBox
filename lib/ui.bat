@echo off
rem ================================================================
rem  ui.bat - interface library
rem  Job: one place for all layout work - menu rendering, headings, rules
rem  Interface:
rem    call ui.bat :Draw sel   render the current menu (reads IT_MENU_*)
rem                            sel = 0 highlights nothing (single key engine)
rem    call ui.bat :Header T   render a module page heading
rem    call ui.bat :Bar        print one separator line
rem
rem  Menu items come from IT_MENU_n_NAME / _DESC / _KEY / _GROUP, so this
rem  file knows nothing about any particular section: adding one needs no
rem  change here. IT_MENU_NOTICE, when set, adds a warning line under the
rem  title (used in restricted mode).
rem  All wording comes from the language pack (L_*).
rem  Delayed expansion is on: never put a bare "!" in echoed text.
rem
rem  Must stay pure ASCII: see the encoding note in ITToolBox.bat.
rem ================================================================

if /i "%~1"==":Draw"   goto :Draw
if /i "%~1"==":Header" goto :Header
if /i "%~1"==":Bar"    goto :Bar
exit /b 0

:Draw
setlocal enabledelayedexpansion
set "S=%~2"
cls
echo.
echo   %C_TITLE%ITToolBox%C_RST%  %C_DESC%!L_APP!  v%IT_VERSION%%C_RST%
echo   %C_DESC%============================================================%C_RST%
echo.
if defined IT_MENU_TITLE echo   %C_TITLE%[ !IT_MENU_TITLE! ]%C_RST%
if defined IT_MENU_HINT  echo   %C_DESC%!IT_MENU_HINT!%C_RST%
if defined IT_MENU_MAIN if defined IT_MENU_NOTICE echo   %C_WARN%- !IT_MENU_NOTICE!%C_RST%
echo.

rem Render item by item. When the group number changes, insert a blank
rem line and the group heading: that is what splits the main menu into
rem "sections" and "language / help / exit". Menus without _GROUP are
rem treated as group 1.
set "LG=1"
for /l %%i in (1,1,%IT_MENU_COUNT%) do (
    set "GP=!IT_MENU_%%i_GROUP!"
    if not defined GP set "GP=1"
    if not "!GP!"=="!LG!" (
        echo.
        if defined IT_MENU_G2_TITLE echo   %C_NAME%!IT_MENU_G2_TITLE!%C_RST%
        echo.
        set "LG=!GP!"
    )
    set "NM=!IT_MENU_%%i_NAME!"
    set "DS=!IT_MENU_%%i_DESC!"
    set "KY=!IT_MENU_%%i_KEY!"
    if not defined KY set "KY=%%i"
    if "%%i"=="!S!" (
        echo(  %C_MARK%^>%C_RST% %C_SELN%!KY!. !NM!%C_RST%   %C_DESC%!DS!%C_RST%
    ) else (
        echo(    !KY!. !NM!   %C_DESC%!DS!%C_RST%
    )
)
echo.
echo   %C_DESC%------------------------------------------------------------%C_RST%
if /i "!IT_KEYMODE!"=="keys" (
    echo   %C_DESC%!L_FOOT_KEYS!    !L_PERM!!IT_ADMIN_TAG!%C_RST%
) else (
    echo   %C_DESC%!L_FOOT_CHOICE!    !L_PERM!!IT_ADMIN_TAG!%C_RST%
)
endlocal
exit /b 0

:Header
setlocal enabledelayedexpansion
cls
echo.
echo   %C_TITLE%ITToolBox%C_RST%  %C_DESC%%~2%C_RST%
echo   %C_DESC%============================================================%C_RST%
endlocal
exit /b 0

:Bar
echo   %C_DESC%------------------------------------------------------------%C_RST%
exit /b 0
